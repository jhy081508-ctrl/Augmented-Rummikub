// Original, deterministic scenic backdrops. Painted into a single packed sheet.
// Foreground portraits are existing separate sprites composed at runtime.
const { createCanvas } = require("@napi-rs/canvas");
const { PNG } = require("pngjs");
const fs = require("node:fs"), path = require("node:path");
const { writeSheet } = require("./texture-bank.cjs");
const { pack } = require("./motion-pages.cjs");
const w = 336, h = 192, pitch = 340, row = 196;
const size = [pitch * 3, row * 3];
const names = ["gojo", "sukuna", "jinwoo", "guy", "nightguy", "saitama", "naruto", "luffy", "tanjiro"];

function draw(ctx, style) {
  let seed = 21971 + style * 5371;
  const rand = () => ((seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296);
  const r = (a,b) => a + rand()*(b-a);
  const pi = Math.PI;
  function stops(g, c) { c.forEach((color,i) => g.addColorStop(i/(c.length-1),color)); return g; }
  function sky(...c) { ctx.fillStyle = stops(ctx.createLinearGradient(0,0,0,288),c); ctx.fillRect(0,0,512,288); }
  function wash(x,y,rad,...c) {
    ctx.fillStyle = stops(ctx.createRadialGradient(x,y,0,x,y,rad),c);
    ctx.fillRect(x-rad,y-rad,rad*2,rad*2);
  }
  function oval(x,y,a,b,col,tilt=0,line=0) {
    ctx.beginPath();ctx.ellipse(x,y,a,b,tilt,0,2*pi);
    if(line){ctx.lineWidth=line;ctx.strokeStyle=col;ctx.stroke();}
    else{ctx.fillStyle=col;ctx.fill();}
  }
  const dot=(x,y,d,c)=>oval(x,y,d,d,c);
  function pathOf(points,color,l=0) {
    ctx.beginPath();ctx.moveTo(...points[0]);
    for(const pt of points.slice(1)){
      if(pt.length===2) ctx.lineTo(...pt);
      else if(pt.length===4)ctx.quadraticCurveTo(...pt);
      else ctx.bezierCurveTo(...pt);
    }
    if(l){ctx.lineWidth=l;ctx.strokeStyle=color;ctx.stroke();}
    else{ctx.closePath();ctx.fillStyle=color;ctx.fill();}
  }
  function beam(x,y,angle,length,width,color){
    ctx.save();ctx.translate(x,y);ctx.rotate(angle);
    pathOf([[-length,0],[0,-width],[length,0],[0,width]],color);ctx.restore();
  }
  function stars(n,col="white",max=200){
    for(let i=0;i<n;i++){
      const x=r(0,512),y=r(0,max),d=r(.28,1.4);
      ctx.globalAlpha=r(.28,.95);
      if(i%20===0){beam(x,y,0,6,.63,col);beam(x,y,pi/2,4,.68,col);}
      else dot(x,y,d,col);
    }ctx.globalAlpha=1;
  }
  function hills(y,amplitude,ink,step=8) {
    const points=[[-5,300]];
    for(let x=-5;x<525;x+=step)points.push([x,y+amplitude*(Math.sin(x/69+y/16)+.4*Math.sin(x/22)+.14*Math.sin(x/7)+r(-.19,.19))]);
    pathOf([...points,[522,300]],ink);
  }
  function torii(x,y,height,color) {
    ctx.save();ctx.translate(x,y);ctx.scale(height/120,height/120);ctx.fillStyle=color;
    for(const k of [-1,1]){
      ctx.save();ctx.scale(k,1);pathOf([[28,-103],[37,-103],[43,3],[32,3]],color);
      ctx.fillRect(27,-100,14,5);ctx.fillRect(30,-35,13,4);ctx.fillRect(30,-24,15,22);ctx.restore();
    }
    ctx.fillRect(-54,-79,108,6);ctx.fillRect(-6,-105,12,29);
    pathOf([[-68,-120],[-36,-112,36,-112,68,-120],[61,-110],[18,-102,-21,-102,-61,-110]],color);
    pathOf([[-51,-108],[0,-101,51,-108],[49,-100],[-49,-100]],color);
    pathOf([[-34,-71],[0,-51,34,-71]],color,2);
    for(let i=-2;i<=2;i++){
      const a=i*11,b=-61-i*i;
      pathOf([[a,b],[a+4,b+4],[a+2,b+6],[a+5,b+9],[a+3,b+12],[a-2,b+6],[a,b+4]],color);
    }
    ctx.restore();
  }
  function pagoda(x,y,h,ink) {
    ctx.save();ctx.translate(x,y);ctx.scale(h/100,h/100);
    ctx.fillStyle=ink;ctx.fillRect(-1.25,-100,2.5,34);dot(0,-90,3,ink);
    for(let j=0;j<4;j++){
      const yy=-80+19*j,ww=21+6*j;
      ctx.fillRect(-ww*.59,yy+11,ww*1.18,15);
      pathOf([[0,yy],[-ww*.44,yy+9,-ww*.7,yy+14,-ww,yy+9],[-ww*.7,yy+21,ww*.7,yy+21,ww,yy+9],[ww*.7,yy+14,ww*.55,yy+8,0,yy]],ink);
      for(let k=-2;k<=2;k++){ctx.fillStyle="#ffc289";ctx.fillRect(k*ww*.18,yy+18,2.4,4);}
      ctx.fillStyle=ink;
    }ctx.restore();
  }
  function wind(x,y,scale,ink){
    ctx.save();ctx.translate(x,y);ctx.scale(scale,scale);
    for(let j=0;j<9;j++){
      const a=r(-8,26),b=r(-12,18);
      pathOf([[-42,25+a],[57,30+a,166,-64+b,315,-53+b],[127,-42+b,119,31+a,-42,25+a]],ink);
    }ctx.restore();
  }
  function groundFlame(x,y,dy,ink){
    ctx.save();ctx.translate(x,y);ctx.scale(dy/76,dy/76);
    pathOf([[-16,0],[-33,-21,3,-28,-7,-53],[-2,-52,3,-48,3,-44],[10,-57,-4,-56,16,-79],[4,-54,32,-34,16,-23],[23,-29,25,-32,26,-34],[27,-10,22,-2,15,0]],ink);
    ctx.restore();
  }
  if(style===0){
    sky("#060b27","#251453","#5e47a1","#080d27");
    wash(128,127,193,"#f4faff","#9067ff","#4237a090","#19164300");
    stars(215,"#d5dfff",286);
    for(let i=0;i<6;i++){
      const a=65+i*9;
      oval(131,129,a,a,"#88c3ff75",0,i===1?3:1);
    }
    for(let i=0;i<3;i++){
      oval(133,129,236-i*12,39+i*6,i===2?"#d3edff":"#838bff",-.36+i*.024,i===2?1.9:1);
    }
    dot(131,129,65,"#e0faff");dot(131,129,62,"#151535");
    wash(131,129,63,"#03041c","#10102b","#583fac");
    oval(131,129,58,58,"#878aff",0,1.3);
    for(let i=0;i<4;i++){
      const q=33+i*2;
      pathOf([[131,129],[131-q,129-62,131-q*2.1,129+58,131,129],[131+q,129-62,131+q*2.1,129+58,131,129]],i<3?"#a9aaff91":"#f2f7ff",1.35);
    }
    beam(73,153,-.35,147,2,"#c0e7ff");beam(192,105,-.35,102,1.6,"#fff3ff");
    wash(74,151,23,"white","#5ce2ff00");
    for(let i=0;i<24;i++){
      const a=r(0,2*pi),s=r(109,226);
      beam(130+s*Math.cos(a),128+s*Math.sin(a),a,r(6,51),r(.2,1.1),"#b1d1ff99");
    }
    hills(278,19,"#090824");
  } else if(style===1){
    sky("#17081b","#691028","#e9482b","#180915");
    wash(131,132,167,"#f9a247","#c7281988","#c3131000");
    dot(128,125,78,"#ff7650");dot(128,125,74,"#e43d32");
    for(let j=0;j<13;j++)oval(r(7,233),r(69,189),r(30,105),r(.4,3),"#4d092944");
    hills(196,22,"#701125");hills(219,15,"#360d20");
    for(const [x,y,sz] of [[28,223,72],[225,217,61],[178,209,52],[113,219,140]])torii(x,y,sz,"#1c0919");
    pathOf([[80,209],[159,209],[240,288],[10,288]],"#761025");
    for(let y=214;y<291;y+=8)pathOf([[70-(y-210),y],[176+(y-210),y],[184+(y-210),y+4],[61-(y-210),y+4]],"#221021");
    hills(264,16,"#130817");
    for(const [x,y,a] of [[96,139,-.33],[153,173,-.34],[166,121,.83],[25,83,.86]]){
      beam(x,y,a,230,2.8,"#c92237");beam(x,y,a,168,.95,"#ffe1bd");
    }
    stars(105,"#ffd38b",285);
  } else if(style===2){
    sky("#070c27","#301866","#8360b3","#100e27");
    wash(112,103,159,"#cdd6ff","#6f48df","#5829be00");
    stars(116,"#bab4ff");
    dot(114,112,59,"#e3deff");dot(124,104,56,"#9674f8");
    for(let layer=0;layer<2;layer++){
      const color=layer?"#141231":"#34246c";
      hills(209+layer*21,16,color);
      for(let j=0;j<18;j++){
        const x=j*19+r(-8,8),d=r(8,21),top=171+layer*26-Math.exp(-Math.pow((x-114)/52,2))*72-r(0,42);
        ctx.fillStyle=color;ctx.fillRect(x,top,d,255-top);
        pathOf([[x-3,top],[x+d*.4,top-19],[x+d*.48,top-46],[x+d*.66,top-19],[x+d+3,top]],color);
        if(layer) for(let q=0;q<3;q++)if(rand()>.3){ctx.fillStyle="#9d96ff";ctx.fillRect(x+d*.39,top+10+q*11,2.5,6);}
      }
    }
    wind(0,177,1.45,"#9368ff51");
    for(let j=0;j<10;j++){
      const x=j*32+r(-6,6),y=r(203,240);
      pathOf([[x-31,288],[x-16,y+23],[x-10,y+17],[x-12,y-15],[x,y],[x+13,y-16],[x+9,y+16],[x+15,y+22],[x+28,288]],"#0b0820");
      for(const k of [-1,1])beam(x+k*5,y+9,-k*.34,4.4,1.35,"#97baff");
    }
    stars(47,"#cf99ff",282);
  } else if(style===3){
    sky("#09212c","#1f7060","#83bd75","#0b2725");
    wash(158,86,174,"#fff6b9","#8fd88a75","#d7fea000");dot(155,109,42,"#fff8bd");
    for(let i=0;i<3;i++)hills(163+34*i,24,["#306e60","#21534a","#123733"][i]);
    for(let i=0;i<14;i++){
      const x=i<6?r(-12,68):r(228,542),stem=r(2,12);
      ctx.save();ctx.translate(x,288);ctx.rotate(r(-.24,.25));ctx.fillStyle=i%3?"#082c2d":"#15443c";
      for(let j=0;j<7;j++){
        const y=-52*j;
        ctx.fillRect(0,y,stem,50);ctx.fillRect(-1,y-2,stem+2,2.4);
        if(rand()>.52){
          for(const k of [-1,1])pathOf([[0,y],[k*19,y-24,k*47,y-25],[k*14,y-16,0,y]],"#082e29");
        }
      }ctx.restore();
    }
    wind(-28,175,1.4,"#b5ec9f63");
    for(let j=0;j<23;j++)oval(r(12,428),r(15,273),r(4,13),r(.8,2.7),"#a3ec92",r(-1.4,.9));
  } else if(style===4){
    sky("#180e20","#5b1020","#e83b19","#220812");
    wash(135,144,163,"#ffe998","#ff5721","#b5121000");
    for(let j=0;j<100;j++){
      const t=r(-pi,pi),d=r(53,209);
      beam(138+d*Math.cos(t),136+d*Math.sin(t),t,d*r(.35,.6),r(.5,2),j%2?"#2a071ac4":"#ffca786e");
    }
    for(let j=0;j<3;j++){
      ctx.save();ctx.translate(0,-j*4);
      pathOf([[-18,244],[58,261,42,101,124,92],[71,87,78,126,53,120],[82,68,144,58,188,83],[181,63,152,46,135,8],[182,50,214,47,228,84],[212,81,228,65,232,43],[246,65,245,94,265,106],[253,103],[265,127],[241,148],[222,140],[240,137],[203,116],[123,113,117,198,67,227],[98,210,94,202,114,195],[82,274,44,288,-8,292]],["#ffe39b","#f75430","#711022"][j]);
      ctx.restore();
    }
    pathOf([[204,87],[238,100],[220,101]],"#ffeea5");
    for(let i=0;i<21;i++)groundFlame(r(-6,520),298,r(21,89),i%2?"#400d1a":"#9f1618");
    for(let i=0;i<56;i++)beam(r(0,512),r(15,278),-.97,r(1,10),r(.35,1.4),"#ffea95");
  } else if(style===5){
    sky("#61263c","#eb7042","#f8c45d","#35324a");
    wash(150,143,154,"#fffbe3","#fbd64e9e","#ffc84600");
    dot(147,145,86,"#ffe288");
    for(let i=0;i<75;i++){
      const t=r(-pi,pi),d=r(97,218);
      beam(147+Math.cos(t)*d,145+Math.sin(t)*d,t,d*r(.26,.66),r(.4,2.7),i%2?"#77354390":"#ffe888be");
    }
    for(let x=0;x<205;x+=6)for(let y=0;y<156-x*.85;y+=6)dot(x,y,.1+1.75*(1-(y+x*.85)/156),"#631d434d");
    for(const k of [1,2,3]){
      let x=-8;
      while(x<525){
        const y=154+32*k+r(-48,32),span=r(13,44);
        ctx.fillStyle=["","#8f393f","#4d263a","#171b30"][k];
        ctx.fillRect(x,y,span,292-y);ctx.fillRect(x+span*.19,y-6,span*.47,7);
        if(rand()>.64)ctx.fillRect(x+7,y-28,1.5,24);
        ctx.fillStyle="#ffcb7966";
        for(let a=x+4;a<x+span-3;a+=7)for(let b=y+6;b<264;b+=9)if(rand()>.46)ctx.fillRect(a,b,3,5);
        x+=span+rand()*6;
      }
    }
    for(const [k,offset] of [[74,0],[72,0],[51,0]])oval(147,145,k,k,"#fff5de8f",offset,2.1);
    beam(147,145,-.08,132,4,"#fffadd");beam(147,145,-1.52,48,3,"#fffadd");
  } else if(style===6){
    sky("#281936","#c33e22","#ffaf3c","#432033");
    dot(160,122,65,"#ffd979");wash(160,122,97,"#ffdc5f87","#ff7d0f00");
    for(let i=0;i<3;i++)hills(156+i*32,24,["#b84923","#773025","#461f27"][i]);
    for(let i=0;i<4;i++)pagoda(90+i*73,238+r(-16,11),i?65:122,"#321421");
    hills(262,17,"#190f23");
    for(let i=0;i<37;i++){
      const x=r(-15,402),t=r(13,52),y=242+Math.sin(x/32)*11;
      pathOf([[x-t*.28,y],[x-t*.12,y-t*.6],[x-t*.2,y-t*.6],[x,y-t],[x+t*.2,y-t*.6],[x+t*.12,y-t*.6],[x+t*.33,y]],"#281024");
    }
    const spiral=[];
    for(let t=.5;t<15;t+=.09)spiral.push([158+Math.cos(t)*t*t*.52,117+Math.sin(t)*t*t*.27]);
    pathOf(spiral,"#ffefae8b",2.3);wind(-50,167,1.35,"#ffa83094");
    for(let j=0;j<34;j++)oval(r(0,425),r(15,265),r(3,10),r(1,3),j%3?"#ffb334":"#ffe598",r(-1.5,.9));
  } else if(style===7){
    sky("#092754","#226995","#ffb672","#351f41");
    dot(120,137,56,"#ffe2af");
    for(let j=0;j<7;j++){
      const x=r(-10,470),y=r(19,144);
      for(let q=0;q<13;q++){
        const rr=r(5,21);
        dot(x+q*8,y-rr*.65,rr,q%2?"#f9d5c9da":"#ffe0c1b3");
      }
      oval(x+62,y,92,6,"#ffe5c9");
    }
    ctx.fillStyle=stops(ctx.createLinearGradient(0,168,0,288),["#2997ac","#165d82","#0c2642"]);ctx.fillRect(0,168,530,130);
    for(let j=0;j<114;j++)beam(r(0,512),r(169,289),0,r(3,41),r(.4,1.1),"#9cf5f67f");
    for(let j=0;j<47;j++)beam(120+r(-77,63),r(169,257),0,r(3,22),r(.7,1.8),"#fce1a7b0");
    const boat="#16233d";
    pathOf([[61,163],[177,163],[156,180],[87,180]],boat);
    for(let k=0;k<2;k++){
      const x=100+48*k,y=57+31*k;
      ctx.fillStyle=boat;ctx.fillRect(x,y,3,170-y);
      pathOf([[x,y+8],[x-7,y+19,x-24,y+2,x-36,y+12],[x-26,y+4,x-21,y+27,x,y+16]],boat);
      for(let i=0;i<2;i++){
        const a=y+23+i*(37-14*k),b=32-11*k,span=20+8*i-4*k;
        pathOf([[x-span,a],[x+span,a],[x+span-15,a+b*.6,x+span,a+b],[x-span,a+b],[x-span-9,a+b*.54,x-span,a]],"#f9ddb5");
        pathOf([[x-span-2,a],[x+span+2,a]],boat,2);
      }
    }
    for(let j=0;j<8;j++){
      const x=r(10,228),y=r(25,63);
      pathOf([[x-8,y],[x-2,y-2,x,y+3],[x+3,y-3,x+10,y-2]],boat,1.9);
    }
    for(let j=0;j<3;j++){
      pathOf([[-8,209+j*28],[74,254+j*28,108,184+j*28,247,208+j*28],[356,248+j*21,418,188+j*15,520,202+j*29],[526,302],[-8,302]],["#0d4365","#123653","#0a2037"][j]);
      wind(-60,207+j*33,1.32,"#73e4db4e");
    }
  } else {
    sky("#07162d","#115070","#1f887e","#0a2448");
    wash(148,102,164,"#b5fdf8","#57e7e759","#3975ed00");
    dot(145,101,51,"#ecfffc");dot(160,91,47,"#448aa5");
    stars(95,"#c3f7ff",169);hills(171,16,"#1d5870");hills(197,23,"#123f5a");
    function breaker(x,y,k,shade){
      ctx.save();ctx.translate(x,y);ctx.scale(k,k);
      pathOf([[-204,58],[-151,42,-103,23,-68,-60],[-33,-144,83,-104,62,-47],[49,-73,4,-74,-6,-36],[-20,17,93,62,180,-2],[230,141],[-210,158]],shade);
      for(let i=0;i<6;i++){
        const d=i*6;
        pathOf([[-203+d,57+d],[-149+d,53+d,-113+d,22+d,-72+d,-53+d],[-29+d,-145+d,85-d,-110+d,62-d*.7,-48+d*.28]],i?"#6bddf5a1":"#f3ffff",i?2:6);
      }
      for(let index=0;index<33;index++){
        const a=r(0,pi),x1=7+Math.cos(a)*r(54,86),y1=-50-Math.sin(a)*r(43,73);
        dot(x1,y1,r(.95,4.7),"#d6f8fe");dot(x1*1.13,y1*1.12,r(.5,2.1),"#92d6f9");
      }
      ctx.restore();
    }
    breaker(262,218,.65,"#1c6998");breaker(89,224,1.05,"#0a4c80");breaker(182,292,.78,"#113261");breaker(10,262,.48,"#102942");
  }
  const shade=stops(ctx.createLinearGradient(0,0,0,288),["#04061842","#0b0e1600","#080c2035"]);
  ctx.fillStyle=shade;ctx.fillRect(0,0,512,288);
}

function render(){
  const canvas=createCanvas(...size),ctx=canvas.getContext("2d");
  ctx.imageSmoothingQuality="high";
  for(let i=0;i<9;i++){
    const plate=createCanvas(1024,576),paint=plate.getContext("2d");
    paint.scale(2,2);draw(paint,i);
    const x=i%3*pitch+2,y=Math.floor(i/3)*row+2;
    ctx.drawImage(plate,x,y,w,h);
  }
  return ctx.getImageData(0,0,...size).data;
}

function install(root) {
  const data=Buffer.from(render()), dir=path.join(root,"wardrobe");
  const bytes=pack(data,18);
  writeSheet(path.join(root,"assets/packed"),"charboards",...size,bytes);
  fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,"charboards.png"),PNG.sync.write({width:size[0],height:size[1],data}));
  console.error("Scenic boards",names.length,...size,bytes.length);
}
module.exports={ install, names, size };

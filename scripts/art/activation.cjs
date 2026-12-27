// Original, vector-drawn motion cels. NODE_PATH must contain @napi-rs/canvas.
// 8x8 slots of 128 pixels. Each cut has two transparent pixels of bleed.
// The game reads the same sheet through scripts/atlas.cjs as its other UI art.
const { createCanvas, Path2D } = require("@napi-rs/canvas");
const fs = require("node:fs");
const sheet = createCanvas(2048, 2048), c = sheet.getContext("2d");
const tau = Math.PI*2, {cos, sin, PI} = Math;
const white = "#ffffff", ice = "#d2ffff", gold = "#ffde91", coal = "#100f23";
let seed = 1429;
function rand() { seed = (Math.imul(1664525, seed) + 1013904223) >>> 0; return seed / 4294967296; }
function saved(fn) { c.save(); fn(); c.restore(); }
function slot(i, draw, count=1) {
  saved(() => {
    c.translate(i%8 * 256 + 6, Math.floor(i/8)*256 + 6);
    c.scale((128*count-6)/(64*count),122/64);
    c.beginPath(); c.rect(0,0,128*count,128); c.clip();
    c.lineJoin="round"; c.lineCap="round";
    draw();
  });
}
function place(x,y,r,sx,sy,fn) {
  saved(() => { c.translate(x,y); c.rotate(r); c.scale(sx,sy); fn(); });
}
function color(g, stops) {
  stops.forEach((s,i) => Array.isArray(s) ? g.addColorStop(...s) : g.addColorStop(i/(stops.length-1),s));
  return g;
}
const grad=(x,y,u,v,...s)=>color(c.createLinearGradient(x,y,u,v),s);
const vgrad=(y,b,...s)=>grad(0,y,0,b,...s);
function path(d,fill,ink,weight=1) {
  const p = new Path2D(d);
  if (fill) { c.fillStyle=fill; c.fill(p); }
  if (ink) { c.strokeStyle=ink; c.lineWidth=weight; c.stroke(p); }
}
function line(d,ink,w) { path(d,null,ink,w); }
function shape(points,...a) { path("M"+points.map(p=>p.join(" ")).join(" L")+"Z",...a); }
function dot(x,y,rx,ry,fill,ink,weight=1) {
  c.beginPath(); c.ellipse(x,y,rx,ry,0,0,tau);
  if(fill){ c.fillStyle=fill; c.fill(); }
  if(ink){ c.strokeStyle=ink; c.lineWidth=weight; c.stroke(); }
}
function glare(x,y,r,...s) {
  const g=color(c.createRadialGradient(x,y,0,x,y,r),s);
  dot(x,y,r,r,g);
}
function bloom(col,blur,fn) {
  saved(()=>{c.shadowColor=col; c.shadowBlur=blur*2; fn();});
}
function spark(x,y,size,ink=white,aspect=1) {
  place(x,y,0,size/60,size/60*aspect,() =>
    path("M0 -59 Q2 -4 10 -3 L59 0 L10 3 Q2 4 0 59 Q-2 4 -10 3 L-59 0 L-10 -3 Q-2 -4 0 -59",ink));
}
function radial(n,fn,offset=0) {
  for (let i=0;i<n;i++) place(64,64,i*tau/n+offset,1,1,()=>fn(i));
}
function poly(n,r,s=1,a=0) {
  return Array.from({length:n},(_,i)=>[64+cos(a+i*tau/n)*r*s,64+sin(a+i*tau/n)*r]);
}

// Utility light, directional trail, glint, compression wave, splinter, impact,
// transparent tile corner and particle spray. Pure white takes tint in ImageLabel.
slot(0,()=>glare(64,64,64,white,[.18,"#ffffffc2"],[.45,"#ffffff59"],[.75,"#ffffff15"],"#ffffff00"));
slot(1,()=>{
  const tail=grad(4,0,115,0,"#ffffff00","#ffffff4c",white);
  bloom(white,9,()=>path("M2 64 L112 48 Q132 64 112 80Z",tail));
  path("M3 64 L117 61 L126 64 L117 67Z",white);
  line("M28 53 L100 54 M9 72 L84 71",tail,2);
});
slot(2,()=>{
  glare(64,64,64,white,"#ffffff40","#ffffff00");
  spark(64,64,64);
  radial(4,()=>path("M-1 -6 L0 -29 L1 -6 Z","#ffffffd9"),.7854);
});
slot(3,()=>{
  dot(64,64,54,54,null,"#ffffff8c",1.3);
  radial(3,i=>{
    const k=i===0?5:0;
    path("M-40 -35 Q-8 -78 47 -24 Q8 -60 -40 -35 Z",vgrad(-56,-27,white,"#ffffff22"));
    line("M-39 -28 Q-13 -57 24 -42",white,1+k/4);
  });
  dot(64,64,59,59,null,"#ffffff6b",.7);
});
slot(4,()=>{
  path("M64 2 L86 47 L62 126 L44 59Z","#ffffff86",white,2);
  path("M64 2 L68 50 L44 59Z M68 50 L86 47 L62 126Z",white);
});
function breaks(n,spread) {
  radial(n,i=>{
    const y=16+rand()*44;
    const w=(.8+rand()*spread)*y/45;
    shape([[-w,-8],[0,-y],[w,-17],[.2,1]],vgrad(-y,0,"#ffffffa0",white));
  });
}
slot(5,()=>{
  breaks(28,3.5);
  glare(64,64,42,white,"#ffffffda","#ffffff00");
  spark(64,64,63,white,.64);
});
slot(6,()=>{
  path("M4 87 L6 21 L21 6 L116 4 L35 14 L13 36Z",white);
  path("M18 50 L20 36 L38 18 L55 17 L36 26Z",white);
  shape([[8,8],[14,8],[8,14]],white);
});
slot(7,()=>{
  for (let i=0;i<34;i++){
    let a=rand()*tau,r=12+rand()*44,x=64+cos(a)*r,y=64+sin(a)*r;
    if (i%6===0) spark(x,y,5);
    else dot(x,y,.5+rand(),.6+rand(),white);
  }
});

// 8–11. A cloaked sentry cast from jet with a live pennant and a carved pike.
// Empty visors, violet edge lighting, no borrowed character faces or insignia.
function sentinel(k) {
  const phase=k*tau/4, y=sin(phase)*4;
  const violet=grad(21,32,95,83,"#a990ff","#3c2d74","#090826","#786bcc","#20194f");
  const bevel=grad(43,20,83,58,"#f1dfff","#7657ae","#100c27","#322758","#a88bea");
  const edge="#bcb5ff", rim="#907ae9";
  glare(64,70,55,"#673ef1c9","#4625d38f","#20104400");
  path("M37 76 Q"+(31-y)+" 101 7 102 L25 100 L12 119 L44 111 L33 125 L66 113 L101 122 L91 106 L121 114 Q"+(98+y)+" 99 88 65Z",
    vgrad(80,123,"#100928","#141132","#5c2bbe10"),"#7749bc",1);
  path("M47 52 L24 71 L37 86 L30 113 L55 108 L66 123 L88 106 L97 83 L101 64 L79 53Z",
    vgrad(67,120,"#181338","#060516","#1c0a3900"));
  for(const s of [-1,1]) place(64,0,0,s,1,()=>{
    path("M8 55 L26 47 L39 49 L50 68 L40 65 L46 79 L28 74 L12 67Z",violet,rim,1.4);
    path("M10 55 L26 47 L39 49 L47 63 L31 54Z","#b197fe");
    path("M8 65 L27 59 L41 66 L27 74 L14 80Z","#100c24","#7964c4",1.2);
    path("M0 73 L25 61 L21 80 L0 98Z",coal,"#7564b2",1.4);
    path("M0 72 L24 62 L15 72 L0 85Z","#574089");
    line("M3 97 L18 86 L13 96 M22 77 L24 86",rim,1.1);
  });
  // Pennant and plume. The moving tip is a separate shape from the armour.
  path("M60 25 Q48 12 38 "+(16+y)+" Q24 "+(17-y)+" 16 6 Q20 "+(21-y)+" 35 "+(23+y)+" L28 30 Q44 "+(20+y)+" 54 35Z",
    grad(16,0,53,0,"#7430e22a","#9b76ff","#4637a5"),"#9f83ff",1.2);
  path("M42 28 L64 12 L86 28 L79 51 L64 64 L49 51Z",bevel,edge,1.5);
  path("M39 26 L64 38 L89 26 L80 45 L64 58 L48 45Z","#050313",rim,1.3);
  for (const s of [-1,1]) place(64,0,0,s,1,()=>{
    path("M4 33 L18 24 L28 7 L25 31 L10 37Z",violet,edge,1);
    bloom("#69aaff",6,()=>path("M3 42 L19 35 L14 41 L5 44Z",ice));
    path("M6 48 L16 44 L8 51 L4 58Z","#68589c");
  });
  path("M64 5 L70 25 L64 54 L58 25Z",bevel,"#c8b6ff",1);
  path("M64 7 L64 44 L59 25Z","#dccaff");
  path("M64 65 L70 74 L64 86 L58 74Z","#9169ff",edge,1);
  spark(64,74,5,ice,1.5);
  // Lance and the grip move very slightly against the shoulders.
  place(28,82,(-9+cos(phase)*2)*PI/180,1,1,()=>{
    line("M0 -57 L0 37","#08051c",5);
    line("M-1 -56 L-1 34",edge,1.4);
    path("M0 -79 L-8 -56 L-4 -59 L0 -49 L5 -59 L9 -56Z",violet,edge,1.4);
    path("M0 -78 L0 -52 L-5 -57Z",ice);
    path("M-7 -1 L0 -6 L8 -3 L6 7 L-2 9 L-7 6Z","#181338",rim,1.5);
    for (let j=0;j<3;j++) line("M-6 "+(j*3)+" L4 "+(j*3-2),rim,1.1);
  });
}
for (let i=0;i<4;i++) slot(8+i,()=>sentinel(i));

// 12–15. Curled, torn wisps rather than uniformly scaled smoke circles.
for (let k=0;k<4;k++) slot(12+k,()=>{
  for (let i=0;i<7;i++) {
    const s=i%2===0?-1:1, u=sin(k*PI/2+i*3.8);
    place(64+(i-3)*11,118,.1*u,s*(.46+.18*Math.abs(u)),.52+.4*(1-Math.abs(i-3)/4),()=>{
      const d="M-16 0 C-54 -55 "+(46+u*21)+" -44 12 -82 Q3 -92 18 -115 Q17 -94 37 -83 C67 -44 5 -31 18 -13 Q37 -35 46 -23 Q25 -16 26 0Z";
      path(d,vgrad(-111,0,"#8653ff00","#3c207cee","#100c21f2","#09051a00"));
      line("M-18 -8 C-41 -50 "+(49+u*20)+" -53 18 -82",vgrad(-95,-9,"#8653ff00","#c390ff","#35064100"),2);
    });
  }
});

// 16–23. Negative-space eclipse, lens, radial parallax and broken glass.
slot(16,()=>{
  glare(64,64,64,"#09021b","#130d32","#171035bb","#100c2100");
  for(let i=0;i<205;i++) {
    const a=rand()*tau,r=rand()**.6*60,x=64+r*cos(a),y=64+r*sin(a);
    if(i%35===4) spark(x,y,rand()*3+2,"#ceeaff");
    else { const s=rand()*.78+.1; dot(x,y,s,s,["#ffffff","#81beff","#bc95ee"][i%3]); }
  }
});
slot(17,()=>{
  glare(64,64,64,"#030010","#18256a","#60b4fd9e","#4e66ff00");
  dot(64,64,41,41,"#020312");
  bloom("#5dcdff",6,()=>dot(64,64,40,40,null,grad(20,15,93,93,white,ice,"#379bfe","#9f84fc",white),2.6));
  dot(64,64,36.5,36.5,null,"#abc9ff85",.8);
  path("M7 85 Q18 81 30 70 Q55 29 90 52 C119 60 123 45 123 44 Q122 63 86 60 Q47 54 34 73 Q23 83 7 85Z",
    grad(35,70,110,50,"#b49afe","#dbfaff","#9bc4ff","#6e83ff42"));
  line("M6 92 Q29 85 43 70 Q56 54 89 63 T122 50","#96a6ff",1);
  spark(32,40,13);
  spark(90,60,9);
});
slot(18,()=>{
  radial(48,i=>{
    const f=rand()*18+3,l=rand()*27+35;
    const w=rand()*1.2+.1;
    shape([[0,f],[-w,l],[w,l]],vgrad(f,l,"#ffffff00",i%2?"#ffeaffd8":"#9be9ffff"));
  });
  radial(6,()=>line("M0 12 L0 57 L1 42","#e8ddff",.9));
});
slot(19,()=>{
  radial(8,i=>{
    const d=i%3===0?1:-1;
    const r=42+rand()*18;
    shape([[0,-6],[5*d,-20],[-2*d,-27],[8*d,-r],[10*d,-41],[1*d,-27],[8*d,-19]],
      vgrad(-r,-12,"#ffffff10","#8ebcff",white));
    line("M4 -20 L-7 -26 L-14 -48 M-8 -26 L-17 -31","#a8dfff88",1);
  });
});
for(let k=0;k<4;k++) slot(20+k,()=>{
  const t=k/4;
  radial(9,i=>{
    const a=sin((t+i*.31)*tau),r=38+10*a,w=9+5*cos(i*2);
    const pts=[[-w*.5,-r],[13,-56],[w*.5,-r+13],[-w*.8,-r-2]];
    shape(pts,grad(-5,-52,5,-25,"#dcfaff","#71baff44","#7a6fc100"),"#b8e8ffb3",.6);
    line("M13 -56 L"+(-w*.5)+" "+(-r),"#fff",1);
  });
});

// 24–29. Flame shapes are built as swept contours over six looping exposures.
for(let k=0;k<6;k++) slot(24+k,()=>{
  const t=k*tau/6;
  glare(64,69,58,"#ffec7cc9","#fe9c2d61","#ff750000");
  for(let j=0;j<3;j++){
    const outer=["#ff7316de","#ffcf28", "#fff8a3"][j];
    const edge=["#ffbb2680","#ffeb79",white][j];
    const start=54-j*12, h=105-j*17;
    let points=[[-start*.84,0],[-start,-29]];
    for(let i=-3;i<=3;i++) {
      const a=t+i*2+j*.65, x=i*start/3.65;
      const ht=h*(1-.16*Math.abs(i))*(.96+.08*sin(a));
      points.push([x-start*.1+cos(a)*6,-ht*.61],[x+cos(a+.6)*6,-ht],
        [x+cos(a+.8)*5,-ht*.82],[x+start*.17,-ht*(.37+.14*sin(a+.75))]);
    }
    points.push([start,-20],[start*.75,0]);
    place(64,117,0,1,1,()=>{
      path("M"+points.map(p=>p.join(" ")).join(" L")+"Z",vgrad(-h,0,edge,outer,outer,outer.slice(0,7)+"00"));
    });
  }
  glare(64,97,30,white,"#ffefa9c7","#fff8bb00");
  for(let i=0;i<6;i++) {
    const phase=i*4+t;
    place(63+sin(phase)*42,49+cos(phase)*29,cos(phase)*.25,1,1,()=>{
      path("M0 -9 L2 1 L0 5 L-1 0Z",white);
    });
  }
});
for(let k=0;k<2;k++) slot(30+k,()=>{
  const d=k?"M87 5 L44 25 L59 30 L24 58 L55 54 L39 86 L62 81 L52 123":
    "M27 5 L63 28 L52 38 L85 58 L63 60 L97 91 L72 88 L95 122";
  const b=k?"M24 58 L14 78 L23 72 L17 92 M44 25 L31 22 L18 32 M39 86 L23 106":
    "M63 28 L87 25 L107 41 M63 60 L26 79 L42 78 L24 103";
  bloom("#33dfff",6,()=>line(d,"#65d9ff",5));
  line(b,"#72e3ff",2.7);
  line(d,white,2.2); line(b,white,1.2);
  spark(k?24:85,58,9);
});

// 32–35. Two walking arrowheads, inset enamel dashes and restorative leaves.
for(let k=0;k<4;k++) slot(32+k,()=>{
  const ink=grad(64,8,64,93,"#cdfff7","#8bffe6","#3bf7c500");
  radial(2,()=>{
    path("M-50 -8 Q-44 -71 28 -41 L21 -54 L47 -31 L19 -26 L29 -35 Q-22 -56 -50 -8Z",ink);
    line("M-45 -27 Q-22 -70 23 -50","#dcfff0d8",1.4);
    for(let i=0;i<8;i++) place(0,0,-1+i*.28,1,1,()=>{
      path("M0 -40 L2 -36 L0 -32 L-2 -36Z",i===k*2?white:"#adffdb83");
      if(i%3===1) path("M0 -46 Q-10 -52 -8 -62 Q-1 -59 0 -46","#6feeca");
    });
  },-k*.25);
});
slot(36,()=>{
  const points=poly(6,57,.88,-PI/2);
  shape(points,vgrad(8,122,"#a4f6ff5c","#5f9fff13","#71eaff66"),ice,2.5);
  points.forEach((p,i)=>{
    const q=points[(i+1)%6];
    shape([p,q,[64,64]],grad(...p,64,64,i%2?"#daffffaf":"#669dff98","#69bbff00"));
    const a=[64+(p[0]-64)*.8,64+(p[1]-64)*.8],b=[64+(q[0]-64)*.8,64+(q[1]-64)*.8];
    shape([p,a,b,q],i%2?"#5da8ff72":"#dcffff69","#e8ffffa6",.5);
  });
  line("M29 49 L64 28 L98 48 M28 80 L64 101 L98 80","#b2f1ff",1.6);
});
slot(37,()=>{
  for(let i=-1;i<=1;i++)for(let j=-1;j<=1;j++){
    if(i!==0&&j===1)continue;
    saved(()=>{
      c.translate(31*i,36*j+Math.abs(i)*18);
      shape(poly(6,20,.96),i===j?"#b3faff32":"#99ccff0e","#c2fbffca",1);
    });
  }
});
slot(38,()=>{
  radial(3,i=>{
    const d=16*i;
    path("M-16 -50 L14 -59 L9 -54 L-31 -36 L-12 -47Z",white);
    path("M-23 -25 L-12 -38 L23 -42 L-7 -30Z","#ffffffc1");
    line("M-33 -43 L-22 -53 M18 -59 L34 -48",white,1.1);
  });
});
slot(39,()=>{
  for(let i=0;i<4;i++) place(72+i*9,64,0,1-i*.15,1-i*.14,()=>{
    const shade=["#e4ffff","#71f7ff","#738fff","#cca9ff"][i];
    path("M-30 -60 Q38 0 -30 60 Q15 2 -30 -60Z",grad(-25,0,5,0,shade+"00",shade));
  });
});

// 40–45. Three curved energy tides, independently tinted and counter-rotated.
for(let i=0;i<6;i++) slot(40+i,()=>{
  const t=i*tau/6;
  glare(64,64,63,white,"#ffffffbf","#ffffff2e","#ffffff00");
  radial(3,j=>{
    const v=sin(t+2*j)*9, h=cos(t+2*j)*7;
    const beam="M-16 17 C-64 -10 -17 "+(-54+v)+" 29 "+(-48+h)+" C-16 -31 -32 -20 -16 17Z";
    bloom(white,4,()=>path(beam,grad(-35,-30,30,-15,white,"#ffffff00")));
    line("M-43 12 C-67 -26 -22 -63 26 -53","#ffffffc4",1.4);
    path("M-32 -41 L-44 -19 L-39 -25 L-49 2 L-43 -32 L-39 -32Z",white);
  },t);
  glare(64,64,26,white,white,"#ffffff00");
});
slot(46,()=>{
  path("M3 27 L62 40 L37 24 L109 44 L125 64 L104 84 L14 97 L58 81 L3 81 L41 70 L12 63 L42 54Z",
    grad(5,0,99,0,"#ffffff00","#ffffffab",white));
  line("M10 46 L96 58 L31 60 L113 64 L29 68 L82 70 L6 86",white,2.1);
});
slot(47,()=>{
  radial(12,i=>{
    const r=35+rand()*26;
    path("M-2 -15 L-6 -34 L-2 -29 L3 "+(-r)+" L5 -18 L14 -24 L6 -7Z",vgrad(-r,0,"#ffffff88",white));
    line("M-3 -42 L-6 -57",white,1.1);
  });
  glare(64,64,58,white,white,"#ffffff00");
});

// 48–49. Left and right leaves of a ruled ledger, opened around a centre hinge.
for(const page of [0,1]) slot(48+page,()=>place(page?128:0,0,0,page?-1:1,1,()=>{
  path("M2 18 Q51 3 92 10 L124 17 L125 120 Q75 107 7 123Z","#1e1018","#d0924d",2.5);
  path("M10 18 Q68 -1 126 21 L126 115 Q76 99 14 116Z",vgrad(99,116,"#734522","#ffdda2","#713c23"));
  for(let j=0;j<4;j++) line("M14 "+(108+2*j)+" Q77 "+(90+3*j)+" 126 "+(111+j),
    j%2?"#ecd5ac":"#40261b",1);
  path("M10 11 Q66 -2 127 19 L127 111 Q77 93 19 108Z",
    grad(12,0,126,0,"#bc824c","#f7dfaf","#fff0c9","#efcf94","#623c28"),"#663518",1.4);
  line("M19 18 Q67 6 119 24 L119 101 Q75 87 26 99Z","#955839",1);
  for(let j=0;j<8;j++) line("M28 "+(28+9*j)+" Q71 "+(17+9*j)+" 111 "+(32+9*j),"#b7825785",.86);
  for(let j=0;j<4;j++) {
    place(j%2?112:26,j<2?(j%2?28:22):(j%2?94:93),0,1,1,()=>path("M0 -4 L3 0 L0 4 L-3 0Z","#975333"));
  }
  if(!page){
    const ink="#593124c9";
    for(let j=0;j<5;j++){
      let d="M32 "+(35+j*10);
      for(let x=35;x<91-j*2;x+=4) d+=" L"+x+" "+(30+j*10+rand()*7+Math.pow(x-68,2)/250);
      line(d,ink,1.3);
    }
    line("M32 82 Q44 76 53 80 T86 77",ink,1.4);
  }
}));
// Quill nib at (9,120). The handle pivots around this point while writing.
slot(50,()=>{
  const feather="M21 103 Q31 71 50 43 L49 56 Q71 14 121 5 Q110 26 96 41 L109 36 Q94 58 77 66 L85 66 Q73 82 43 88 L53 88 Q42 101 21 103Z";
  path(feather,grad(37,49,79,91,"#181325","#a7253a","#482033","#130d18"),"#f3c185",1.4);
  for(let i=0;i<15;i++){
    const x=31+i*5,y=92-i*5;
    const l=7+sin(i/14*PI)*13;
    line("M"+x+" "+y+" l"+(l*.4)+" "+(-l)+" M"+x+" "+y+" l"+l+" "+(-l*.38),
      i%2?"#ee8c749f":"#fbe5b84d",1);
  }
  line("M17 107 Q65 52 114 12","#311417",5);
  line("M17 107 Q65 52 114 12",gold,2.4);
  path("M7 121 L10 103 L25 97 L31 104 L25 116Z",grad(10,105,20,118,"#5d311a","#ffefba","#ae6232"),"#301524",1.2);
  dot(17,111,2.6,2.6,coal); line("M8 120 L17 111",coal,1);
});
slot(51,()=>{
  for(let i=0;i<18;i++){
    const y=rand()*38+46;
    line("M"+(4+rand()*21)+" "+y+" Q62 "+(y-18)+" "+(103+rand()*21)+" "+(y-8+rand()*7),
      i%3?"#fffffff2":"#ffffffad",rand()*4+.8);
  }
});
slot(52,()=>{
  const wax=grad(40,8,87,108,"#ff7560","#a41023","#670617","#b02132");
  const edge=poly(48,52).map(([x,y])=>[x+(rand()-.5)*10,y+(rand()-.5)*10]);
  bloom("#31101c",3,()=>shape(edge,wax,"#59121d",2));
  dot(64,64,42,42,"#791225","#ffb275",2);
  dot(64,64,38,38,null,"#e94c42",2);
  // A balance struck through the middle, cut into red wax.
  line("M64 33 L64 85 M50 86 L78 86 M36 51 L92 51",gold,4);
  for(let x of [45,83]){
    line("M"+x+" 50 l-10 18 h20 Z",gold,2);
    path("M"+(x-12)+" 68 q12 16 24 0Z",gold);
  }
  path("M64 30 L71 40 L64 50 L57 40Z",gold);
  spark(35,34,12);
});
slot(53,()=>{
  const p=poly(96,34).map(([x,y],i)=>[x+(rand()-.5)*29,y+(rand()-.5)*29]);
  shape(p,white);
  for(let j=0;j<70;j++){
    const a=rand()*tau,r=27+rand()*31,w=rand()**3*4+.7;
    dot(64+r*cos(a),64+r*sin(a),w,w,white);
  }
});
slot(54,()=>{
  for(let i=0;i<60;i++){
    const r=rand()*18+10, a=rand()*tau, d=rand()*34;
    glare(64+cos(a)*d,64+sin(a)*d,r,"#ffffffea","#ffffffa4","#ffffff00");
  }
});
slot(55,()=>{
  path("M12 122 Q33 47 119 6 L95 44 L74 50 L86 53 Q42 103 12 122",white);
  line("M12 122 Q33 75 105 21","#969696",3);
});

// 56–59. Tapered enamel title with an open edge for the caller's icon.
slot(56,()=>{
  const plate="M12 65 L56 15 L423 15 L448 26 L491 26 L476 46 L506 64 L476 82 L491 102 L448 102 L423 113 L56 113Z";
  bloom("#00060d",6,()=>path(plate,vgrad(12,116,"#234450","#0a202b","#061320"),vgrad(12,114,"#d5b169","#fcedbb","#946f43"),2.8));
  line("M57 21 L421 21 L445 32 L477 32 L466 48 L492 64 L466 80 L477 96 L445 96 L421 107 L57 107","#c8a866ad",1);
  line("M101 15 L390 15",grad(101,0,390,0,"#ffe39915",white,"#ffe39915"),3);
  path("M454 65 L466 54 L479 65 L466 76Z","#cfa36c");
  path("M462 65 L466 60 L471 65 L466 70Z","#ffeec2");
},4);
// Ground split and the leading edge of a descending shadow.
slot(60,()=>{
  for(let k=0;k<4;k++){
    const y=65-k*4;
    const d="M3 "+y+" Q128 "+(1+10*k)+" 253 "+y+" Q128 "+(126-10*k)+" 3 "+y+"Z";
    path(d,k===0?"#49329488":"#090818d9",grad(0,0,255,0,"#7f61ef00","#c997ff","#8561ff","#64dcff","#b997ff00"),1.5);
  }
  line("M18 69 L79 54 L52 65 L103 45 L84 56 L194 55 L210 63 L232 64","#a081ff",1.8);
},2);
slot(62,()=>{
  const d=poly(8,57,1,PI/8);
  shape(d,vgrad(8,121,"#253945","#091322","#010a11"),vgrad(6,118,"#ffffd7","#96774d","#d5aa62"),3);
  dot(64,64,48,48,null,"#bda670",1);
  radial(8,()=>path("M-6 -53 L0 -62 L6 -53 L0 -46Z",gold,"#5a3622",1));
});
slot(63,()=>{
  radial(4,()=>{
    path("M-31 -42 Q0 -66 31 -42 Q0 -60 -31 -42Z",white);
    path("M-5 -54 L0 -63 L5 -54 L0 -38Z",white);
    line("M-22 -39 Q-14 -45 -6 -45",white,1);
  });
});
fs.writeFileSync("assets/original/activation.png",sheet.toBuffer("image/png"));

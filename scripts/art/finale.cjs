// Ink and optical elements for the three-piece reveal. No imported artwork.
// 16 mask cells. Rebuild with Node and @napi-rs/canvas, then scripts/atlas.cjs finale.
const { createCanvas, Path2D } = require("@napi-rs/canvas");
const fs = require("node:fs");
const atlas = createCanvas(1024, 1024), page = atlas.getContext("2d");
let g, seed = 174218;
const tau = 2*Math.PI, white = "#fff";
const rand = (a,b) => a+(b-a)*((seed = (Math.imul(seed,1664525)+1013904223)>>>0)/2**32);
const gray = a => "rgba(255,255,255,"+a+")";
function cell(index, paint) {
  const canvas = createCanvas(768,768);
  g = canvas.getContext("2d");
  g.scale(3,3); g.translate(128,128);
  g.beginPath(); g.rect(-124,-124,248,248); g.clip();
  g.lineCap = g.lineJoin = "round";
  paint();
  page.imageSmoothingQuality = "high";
  page.drawImage(canvas, (index-1)%4*256, Math.floor((index-1)/4)*256, 256, 256);
}
function path(d,fill,line,w=1) {
  const p = new Path2D(d);
  if (fill) { g.fillStyle=fill; g.fill(p); }
  if (line) { g.lineWidth=w; g.strokeStyle=line; g.stroke(p); }
}
function arc(r,start=0,end=tau,a=1,w=1,x=0,y=0) {
  g.beginPath(); g.arc(x,y,r,start,end);
  g.lineWidth=w;g.strokeStyle=gray(a);g.stroke();
}
function stops(grad,...values) {
  values.forEach((a,i)=>grad.addColorStop(i/(values.length-1),gray(a)));
  return grad;
}
const ramp=(x,y,X,Y,...values)=>stops(g.createLinearGradient(x,y,X,Y),...values);
function light(x,y,w,h,alpha=1) {
  g.save();g.translate(x,y);g.scale(w,h);
  g.fillStyle=stops(g.createRadialGradient(0,0,0,0,0,1),alpha,alpha*.61,alpha*.26,alpha*.11,alpha*.042,alpha*.012,0);
  g.fillRect(-1,-1,2,2);g.restore();
}
function spin(n,f) {
  g.save();
  for(let i=0;i<n;i++){f(i);g.rotate(tau/n);}
  g.restore();
}
// 1. Interrupted scales and compass roses engraved on a brass astrolabe.
cell(1,()=>{
  arc(101,0,tau,.43,.8);arc(95,0,tau,.8,1);arc(73,0,tau,.53,.8);
  spin(60,i=>{
    const major=i%5===0;
    path("M0 92 V"+(major?78:86),null,gray(major?1:.72),major?2:1.1);
    if(major){
      path("M-3 104 L0 111 3 104 0 100Z",white);
      arc(104,.069,.44,.65,1.1);
      arc(77,.08,.445,.44,.64);
    }
  });
  spin(4,()=>{
    path("M-8 -101 L0 -122 8 -101 0 -84Z",null,white,1.25);
    path("M0 -118 L0 -87 5 -101Z",white);
    path("M-61 -60 Q0 -78 61 -60",null,gray(.7),.8);
    arc(112,.22,.69,.75,1.3);arc(112,.89,1.36,.75,1.3);
  });
});
// 2. Irregular glass fault. Preserve the pupil-sized negative space.
cell(2,()=>{
  const spokes=[];
  for(let i=0;i<13;i++){
    const a=(i+rand(-.29,.29))*tau/13, ray=[];
    for(const r of [14,31,51,82,130,182]){
      const b=a+rand(-.105,.105), k=r*rand(.87,1.11);
      ray.push([Math.cos(b)*k, Math.sin(b)*k]);
    }
    spokes.push(ray);
  }
  const p=a=>a.join(" ");
  for(const [i,a] of spokes.entries()){
    const b=spokes[(i+1)%spokes.length];
    for(let j=1;j<a.length;j++){
      const u=a[j-1],v=a[j],q=b[j-1],s=b[j];
      const trail="M"+p(u)+"L"+p(v);
      path(trail+"L"+p(s)+"L"+p(q)+"Z",ramp(...u,...s,rand(.03,.27),0,.015));
      path(trail,null,gray(rand(.46,.92)),rand(.55,1.55));
      if(rand(0,1)>.62)path("M"+p(v)+"L"+p(s)+"L"+p(u),null,gray(.47),.7);
      if(j===3)light(...v,7,7,.87);
    }
  }
});
// 3. Anamorphic flare with one sharp core. 4. Coloured bounce light.
cell(3,()=>{
  light(0,0,123,17,.53);light(0,0,55,42,.65);light(0,0,15,68,.46);
  path("M-124 0 Q-3 -2 0 -22 Q3 -2 124 0 Q2 2 0 22 Q-3 2 -124 0",ramp(-124,0,124,0,0,.72,1,.72,0));
  light(-46,0,8,6,.67);light(32,0,4,7,.51);
});
cell(4,()=>{light(0,0,124,124);light(0,0,82,82,.55);});
// 5. A single curled flame, trailing filaments taper away from its tip.
cell(5,()=>{
  path("M-112 42C-73 100 55 123 98 31Q117 -8 94 -58Q109 -45 115 -27Q114 -82 46 -113Q88 -81 77 -48Q67 -70 44 -72C100 6 28 61 -41 45Q-16 60 -6 61Q-52 75 -112 42Z",
    ramp(57,-112,4,109,1,.3,.95,.31,.94));
  path("M-103 48C11 140 147 27 72 -77C169 20 9 163 -103 48 M-66 58Q31 73 57 8Q52 33 45 40Q72 29 81 8Q52 72 -66 58",white);
  path("M-119 72Q-55 130 30 98Q-44 119 -119 72 M101 -68Q87 -106 55 -112Q90 -94 101 -68 M-41 27Q-19 53 17 35Q-28 42 -41 27",gray(.85));
});
// 6. Vertical wisps break into flecks rather than identical particles.
cell(6,()=>{
  for(let i=0;i<22;i++){
    const x=rand(-89,89), y=rand(-120,46), w=rand(3,19);
    path("M"+x+" 133 Q"+(x-w)+" 65 "+x+" 32 T"+(x+w)+" "+y+" Q"+(x+3*w)+" "+(y+44)+" "+(x+w)+" 19 T"+(x+2*w)+" 134",
      ramp(x,y,x,126,0,.4,rand(.4,.87),0));
    for(let j=0;j<3;j++){
      const ox=x+rand(-17,17), oy=rand(-118,76);
      path("M"+ox+" "+oy+"l2 -6 2 4 -3 9Z",gray(rand(.09,.85)));
    }
  }
});
// 7. Offset crescents, driven at two different angular speeds.
cell(7,()=>{
  spin(3,()=>{
    path("M-83 -69 Q-1 -144 94 -37 Q3 -115 -83 -69",ramp(-85,-65,97,-52,0,.66,1));
    arc(99,-2.51,-.75,.6,1.2);
    arc(110,-2.1,-1.4,.94,1.7);
    arc(87,-1.62,-.63,.35,.9);
    light(67,-74,26,25);
  });
});
// 8. Tapered brush edge. Used against motion, never behind a body of text.
cell(8,()=>{
  path("M-122 10Q-47 -29 122 -3L49 -3L83 3Q-28 0 -115 26L-82 11Z",
    ramp(-120,0,120,0,.34,1,1,.46,.03));
  for(let i=0;i<64;i++){
    const x=rand(-121,89), y=rand(-22,19), w=rand(6,67);
    path("M"+x+" "+y+"q"+w*.51+" -5 "+w+" -2q"+(-w*.4)+" 0 "+(-w)+" "+rand(2,6),gray(rand(.2,.94)));
  }
});
// 9. Split electric branch.
cell(9,()=>{
  const bolt="M-115 89L-85 48 -55 56 -26 -9 -8 10 45 -59 51 -41 115 -94 46 -24 41 -48 -9 24 -21 2 -54 62 -82 54Z";
  path(bolt,white);
  path("M-28 -6L-33 -31 -50 -38 -66 -96 -45 -44 -32 -39Z M22 -20L33 -6 68 -3 86 38 65 1 29 -2Z",gray(.79));
  light(45,-45,60,53,.77); light(-25,3,46,41,.79);
});
// 10. Rolled cloud with a negative curl and tapering horizontal tail.
cell(10,()=>{
  path("M-120 25C-68 25 -73 -16 -33 -11C-14 -80 87 -76 83 -18Q116 -16 121 26C44 12 26 65 -35 33L-8 36Q-45 12 -120 25Z",
    ramp(0,-64,0,43,.99,.23,.53,.95));
  path("M-48 -2C-16 -4 -13 70 57 25C20 39 6 -1 30 -15C2 -10 -3 17 24 32C-11 29 -11 -10 -48 -2 M-23 -25C6 -80 80 -42 60 -4C49 13 15 2 35 -16C9 -7 42 32 67 1C97 -50 9 -90 -23 -25",white);
});
// 11. Ink vortex, two tapering coils and radial droplets.
cell(11,()=>{
  path("M-99 51C-141 -59 -36 -141 59 -99C-26 -124 -103 -45 -80 9C-62 -60 29 -96 77 -37C130 33 46 128 -48 64C24 99 80 50 69 7C52 -37 9 -41 -16 -11C-39 25 12 46 27 12C13 73 -78 37 -31 -29C-92 16 -44 113 53 84C4 111 -81 91 -99 51Z",ramp(-80,-80,89,89,.27,1,.78,.32,1));
  spin(11,i=>{
    const r=rand(96,117);
    arc(r,-.46,-.19,rand(.34,1),rand(.7,2));
    light(r,0,rand(2,5),rand(3,9),.87);
  });
});
// 12. Pressure fronts. Open centre so nothing crosses a face.
cell(12,()=>{
  spin(86,i=>{
    const inner=rand(45,119), h=i%8===0?6:rand(.5,2);
    path("M"+inner+" 0L129 "+(-h*.5)+"V"+h*.5+"Z",ramp(inner,0,130,0,.07,.96,0));
  });
  arc(81,.12,2.27,.78,1.7);
  arc(84,3.64,5.64,.91,.87);
});
// 13. Black-feather pen, translucent split tip.
cell(13,()=>{
  path("M-65 62Q-73 20 -45 -18L-51 8 Q-26 -57 62 -80L38 -69L105 -102Q85 -52 74 -45L84 -74Q59 -8 9 4L40 -4Q6 33 -38 41L-16 43Q-47 61 -65 62",
    ramp(-50,14,58,37,.88,.34,.81,.11));
  path("M-109 112Q-13 -21 64 -68Q-30 14 -109 112",white);
  for(let j=0;j<13;j++){
    const x=rand(-56,38);
    path("M"+x+" "+(-x-3)+"q19 -7 38 -25",null,gray(.46),.98);
  }
});
// 14. Small angular sparks.
cell(14,()=>{
  for(let i=0;i<66;i++){
    const x=rand(-119,114), y=rand(-116,111), a=rand(.22,.89);
    path("M"+x+" "+y+"l"+rand(1,5)+" "+rand(-8,-3)+"l-1 5Z",gray(a));
    if(i%6===1)light(x,y,9,9,.59);
  }
});
// 15. The minute hand sweeps independently from the dial.
cell(15,()=>{
  path("M0 -92 L5 -68 1 -62 2 -13 6 -9 3 -5 2 19 0 34 -3 19 -3 -8Z",white);
  path("M-7 -55 L0 -71 7 -55 0 -31Z",null,gray(.75),1.6);
  arc(9,0,tau,1,2);arc(14,0,tau,.57,1);
  light(0,0,23,23,.84);
});
// 16. Hand-torn edge of a matte. The paper remains solid on its left.
cell(16,()=>{
  let d="M-125 -125H16";
  for(let y=-125;y<125;y+=2)
    d+="L"+(rand(-11,9)-y*.29+Math.sin(y*.09)*7)+" "+y;
  path(d+"L-125 125Z",ramp(-114,0,18,0,0,.6,1,1));
  for(let i=0;i<225;i++){
    const y=rand(-123,123),x=rand(-8,21)-y*.29;
    path("M"+x+" "+y+"l"+rand(3,19)+" -2 -5 3Z",gray(rand(.16,.73)));
  }
});
fs.writeFileSync("assets/original/finale.png",atlas.toBuffer("image/png"));

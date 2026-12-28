// Original cut brass, smoked glass, walnut and linen. Coordinates here are
// texture pixels. The same nine-slice plate can fit a phone or a monitor.
// Run node scripts/art/salon.cjs, then node scripts/atlas.cjs salon.
const fs = require("node:fs");
const { createCanvas } = require("@napi-rs/canvas");
const { list, pack } = require("./pack.cjs");
const { items, add } = list();
const tau = Math.PI * 2;
const brass = ["#885d30", "#ffe5a3", "#a67a42", "#674425", "#e3bf78", "#966435"];
const silver = ["#657d81", "#c1cec7", "#566d72", "#273c41", "#7a938c", "#455957"];
const gold = ["#8b5520", "#fff2b4", "#d8a65a", "#925022", "#ffdb83", "#b1762b"];
const grad = (c, x, y, u, v, colors) => {
  const g = c.createLinearGradient(x, y, u, v);
  colors.forEach((color, i) => g.addColorStop(i / (colors.length - 1), color));
  return g;
};
function light(c, x, y, r, color, alpha = 1) {
  const g = c.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, color); g.addColorStop(1, color.slice(0, 7) + "00");
  c.save(); c.globalAlpha *= alpha; c.fillStyle = g; c.fillRect(x-r, y-r, 2*r, 2*r); c.restore();
}
function trace(c, pts, fill, edge, line = 1) {
  c.beginPath();
  for (let i = 0; i < pts.length; i += 2) c[i ? "lineTo" : "moveTo"](pts[i], pts[i+1]);
  if (fill) { c.closePath(); c.fillStyle = fill; c.fill(); }
  if (edge) { c.lineWidth = line; c.strokeStyle = edge; c.stroke(); }
}
function frame(c, x, y, w, h, cut, fill, stroke, line = 1) {
  const r = Math.min(w/2, h/2, cut);
  trace(c, [x+r,y, x+w-r,y, x+w,y+r, x+w,y+h-r, x+w-r,y+h,
    x+r,y+h, x,y+h-r, x,y+r, x+r,y], fill, stroke, line);
}
function diamond(c, x, y, a, b, ink, stroke, thick) {
  trace(c, [x-a,y, x,y-b, x+a,y, x,y+b, x-a,y], ink, stroke, thick);
}
function circle(c, x, y, r, ink, stroke, thick = 1) {
  c.beginPath(); c.arc(x,y,r,0,tau);
  if (ink) { c.fillStyle = ink; c.fill(); }
  if (stroke) { c.lineWidth = thick; c.strokeStyle = stroke; c.stroke(); }
}
function mirror(c, w, h, draw) {
  for (const x of [0, w]) for (const y of [0, h]) {
    c.save(); c.translate(x,y); c.scale(x ? -1 : 1, y ? -1 : 1); draw(); c.restore();
  }
}
// Print a small gold corner fan with nested steps. No geometry outside its slice.
function fan(c, ink, shadow) {
  trace(c,[6,40, 6,20, 20,6, 40,6, 34,10, 22,10, 10,22, 10,34],ink);
  trace(c,[11,32, 11,22, 22,11, 32,11, 25,14, 14,25],shadow);
  diamond(c,11,11,3.6,3.6,ink);
  trace(c,[13,20, 20,13, 15,15],ink);
}
// The grain is deliberately confined to the edges, never scaled through the text.
function timber(c, w, h, thick) {
  mirror(c,w,h,()=>{
    c.save();
    trace(c,[0,0, w/2+1,0, w/2+1,thick, thick,thick],"#38221b");
    c.clip();
    for(let j=0;j<18;j++){
      c.beginPath(); c.moveTo(0, j*.82);
      c.bezierCurveTo(w*.23, j*.81+Math.sin(j)*3, w*.32, j*.82+Math.cos(j*2)*2, w*.55, j*.83);
      c.lineWidth=.75; c.strokeStyle=j%3===0?"#8d513c9f":"#130e0c7d"; c.stroke();
    }
    c.restore();
  });
}
function panel(c, w, h, rail) {
  const edge=grad(c,0,0,w,h,brass);
  const skin=grad(c,0,0,0,h,["#1b3338","#111e27","#101920","#091319"]);
  frame(c,2,2,w-4,h-4,17,"#070d10","#010608",3);
  c.save(); c.clip();
  if(rail) timber(c,w,h,16);
  frame(c,5,5,w-10,h-10,14,null,edge,2.6);
  frame(c,10,10,w-20,h-20,13,skin,"#050e14",4);
  c.save(); c.clip(); light(c,w*.18,0,w*.72,"#208b77",.13); c.restore();
  frame(c,11,11,w-22,h-22,11,null,"#bb945a9c",1.3);
  frame(c,15,15,w-30,h-30,9,null,"#fff2c518",1);
  c.restore();
  mirror(c,w,h,()=>fan(c,edge,"#f8e3a1a6"));
}
add("panel",156,156,[48,48,48,48],c=>panel(c,156,156,false));
add("register",208,212,[52,58,52,56],c=>panel(c,208,212,true));

// top, centre, underside, metal
const buttons = {
  play:      ["#fff2bc","#f6ce7a","#c48b3d",gold],
  go:        ["#38866a","#21624e","#143d33",brass],
  primary:   ["#f8daa0","#e7bf78","#ae7e43",brass],
  rune:      ["#356866","#204647","#163336",silver],
  secondary: ["#314651","#21323d","#182732",silver],
  quiet:     ["#1e2f38","#172630","#111d26",silver],
  off:       ["#1a272f","#15212a","#111b20",silver],
  ability:   ["#3b5f70","#244356","#142c40",brass],
  split:     ["#5b4768","#463955","#282339",brass],
  red:       ["#914641","#692f33","#421921",brass],
  nav:       ["#13242ef5","#0e1a24fa","#0a151efb",brass],
};
for(const [key,[a,b,d,metal]] of Object.entries(buttons)){
  const big=key==="play", off=key==="off", nav=key==="nav";
  const w=big?176:80,h=big?112:80,r=big?15:nav?6:8;
  add("btn_"+key,w,h,big?[57,42,57,52]:[24,22,24,30],c=>{
    const edge=grad(c,0,0,w,h,metal);
    const depth=big?10:5;
    const ht=h-depth;
    if (!nav) frame(c,3,depth+1,w-6,ht-4,r,"#080e12","#02090cb5",3);
    frame(c,3,depth-1,w-6,ht-4,r,off?"#0b1218":nav?"#07131a":"#0a171a");
    frame(c,3,3,w-6,ht-6,r,grad(c,0,4,0,ht-3,[a,b,d]),off?"#344650":nav?"#405058":edge,off||nav?1.5:big?4:2.2);
    if(nav){
      trace(c,[12,ht-4,w-12,ht-4],null,edge,2.3);
      trace(c,[10,5,w-10,5],null,"#84999466",1);
      return;
    }
    if(off)return;
    frame(c,6,6,w-12,ht-12,r-1,null,big?"#50321d":"#020f1970",big?2.4:1.5);
    frame(c,8,8,w-16,ht-16,r-2,null,big?"#fff4c0":"#fff2ce31",big?2:1);
    trace(c,[r+3,4,w-r-3,4],null,big?"#fff8d7":"#fef2d248",1.8);
    if(big){
      c.save(); frame(c,9,9,w-18,ht-18,r-3); c.clip();
      light(c,w/2,12,68,"#fff7c7",.55);
      mirror(c,w,ht,()=>{
        trace(c,[13,39,13,23,23,13,52,13],null,"#8b5927",1.45);
        trace(c,[17,31,17,24,24,17,32,17],null,"#8b5927",1.5);
        diamond(c,22,22,3.7,3.7,"#805122");
        diamond(c,49,13,4,2.6,"#805122");
      });
      c.restore();
    }
  });
}

const plates={
  well:["#081418","#0d1e24","#35494b"],chip:["#3d444a","#24292f","#b8bcc2"],
  vacant:["#0f1b23","#0b161c","#405358"], open:["#1e3b3e","#13292f","#997d52"],
  watching:["#192831","#101d25","#485a64"], seat:["#21333d","#101c24","#56686e"],
  seat_mine:["#254e48","#123432","#ba9761"],seat_live:["#543139","#251923","#c6776a"],
  seat_turn:["#235b4c","#143c35","#d1b276"],
};
for (const [key,[hi,lo,edge]] of Object.entries(plates)){
  const seat=key.startsWith("seat");
  add(key,88,88,[31,31,31,31],c=>{
    const rim=grad(c,0,0,86,74,[edge,seat?"#d7c596":hi,edge,edge]);
    frame(c,3,4,82,82,9,"#071117b5");
    frame(c,3,3,82,81,8,grad(c,0,2,0,84,[hi,lo]),key==="well"?edge:rim,seat?2.4:1.9);
    frame(c,6,6,76,75,6,null,"#def6f80f",1.35);
    if(key==="open"||key==="seat_turn"){
      trace(c,[3,23, 7,16, 7,71, 3,64],grad(c,0,16,0,72,gold));
      diamond(c,5,44,3.1,7,"#fce0a5");
    }
  });
}
add("medal",94,94,null,c=>{
  const m=grad(c,8,12,74,89,gold);
  circle(c,47,48,45,"#071419","#03090d",1.8);
  circle(c,47,46,41,grad(c,0,5,80,84,["#273d3d","#0b191f","#0b1d24"]),m,3);
  circle(c,47,46,35,null,"#d9ac6659",1.5);
  c.translate(47,46);
  for(let j=0;j<4;j++){
    diamond(c,0,-39,5,6,"#ffdf90","#271d0c",1);
    c.rotate(tau/4);
  }
});
// A spread of three brass-inlaid pieces. The glyphs are paths to keep
// the empty-space ornament independent of fonts and language.
add("trio",208,96,null,c=>{
  const ink="#ecd095", muted="#b09867";
  for (const side of [-1,1]){
    c.save(); c.translate(104,50); c.scale(side,1);
    trace(c,[61,0,100,0],null,muted,1.35);
    trace(c,[64,-5,90,-5],null,muted,.9);
    diamond(c,98,0,5,3,ink);
    c.restore();
  }
  for(const [n,x,y,angle] of [[7,71,53,-.32],[9,137,53,.32],[8,104,41,0]]){
    c.save(); c.translate(x,y); c.rotate(angle);
    c.fillStyle="#08161c"; c.strokeStyle=ink;c.lineWidth=2;
    c.beginPath();c.roundRect(-23,-31,46,66,6);c.fill();c.stroke();
    c.beginPath();c.roundRect(-21,-29,42,59,5);c.stroke();
    circle(c,0,19,3.4,ink);
    if(n===7)trace(c,[-10,-18,10,-18,-3,9],null,ink,5);
    if(n===8){circle(c,0,-13,7,null,ink,4.3);circle(c,0,1,8,null,ink,4.3)}
    if(n===9){circle(c,0,-11,8,null,ink,4.8);trace(c,[7,-9,5,2,-3,9],null,ink,4.8)}
    c.restore();
  }
});


// Original small brass pictograms. Shapes survive at the phone's 16–22px size.
const icons = {
  talk(c,fg){
    trace(c,[10,9, 38,9, 43,14, 43,30, 38,35, 27,35, 16,42, 16,35, 10,35, 5,30, 5,14, 10,9],null,fg,3);
    for(const x of [17,31])circle(c,x,18,2,fg);
    c.beginPath(); c.arc(24,20,8,.23*Math.PI,.77*Math.PI); c.stroke();
  },
  tiles(c,fg){
    for(const [x,y,a] of [[14,25,-.30],[29,23,.19]]){
      c.save();c.translate(x,y);c.rotate(a);c.fillStyle="#152832";
      c.beginPath();c.roundRect(-10,-15,21,31,3);c.fill();c.stroke();
      diamond(c,.5,0,5,8,fg);c.restore();
    }
  },
  settings(c,fg){
    c.translate(24,24);const teeth=[];
    for(let i=0;i<=32;i++){
      const a=(i+.5)*tau/32, r=i%4<2?20:15;
      teeth.push(Math.cos(a)*r,Math.sin(a)*r);
    }
    trace(c,teeth,null,fg,3);circle(c,0,0,7,null,fg,3);
  },
  book(c,fg){
    for(const x of [0,48]){
      c.save();c.translate(x,0);c.scale(x?-1:1,1);
      trace(c,[24,15, 17,10, 5,9, 5,35, 17,36, 24,40, 24,15],null,fg,3);
      for(const y of [19,26])trace(c,[11,y,18,y+1],null,fg,2.4);
      c.restore();
    }
  },
  admin(c,fg){
    trace(c,[14,5, 34,5, 41,12, 39,30, 24,43, 9,30, 7,12, 14,5],null,fg,3);
    trace(c,[24,11, 27,20, 35,22, 27,25, 24,34, 21,25, 13,22, 21,20],fg);
  },
  help(c,fg){
    circle(c,24,24,18,null,fg,3);
    c.beginPath();c.moveTo(18,18);c.bezierCurveTo(19,8,36,14,28,22);c.lineTo(24,26);c.lineTo(24,28);c.stroke();
    circle(c,24,34,2,fg);
  },
  menu(c,fg){
    for(const y of [12,24,36]){trace(c,[13,y,40,y],null,fg,3.6);diamond(c,6,y,3,3,fg)}
  }
};
for(const [key,draw] of Object.entries(icons))add("nav_"+key,48,48,null,c=>{
  const fg=grad(c,0,3,16,45,["#f4dba8","#ffedcc","#ce994b"]);
  c.lineJoin="round";c.lineCap="round";c.lineWidth=3;c.strokeStyle=fg;draw(c,fg);
});


// Linen grain and reflected light stay on the play surface. The frame is a
// separate transparent nine-slice, so its relief never stretches into a lane.
add("cloth",264,156,null,c=>{
  let seed=8496;
  const rand=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296};
  c.save();c.translate(128,64);c.scale(1.65,1);
  light(c,0,0,92,"#67ad88",.23);c.restore();
  for(let i=0;i<3300;i++){
    const x=rand()*264,y=rand()*156,v=.4+rand()*.9;
    trace(c,[x,y,x+v,y-.5*v],null,i%2 ? "#d6edca18" : "#010c1021",.6);
  }
  const rim=(n)=>grad(c,0,0,0,n,["#020c11ac","#030a0f3b","#070f1300"]);
  for(let i=0;i<2;i++){
    c.fillStyle=rim(18);c.fillRect(0,0,264,18);
    c.save();c.rotate(-Math.PI/2);
    c.fillStyle=rim(16);c.fillRect(-156,0,156,16);c.restore();
    c.translate(264,156);c.rotate(Math.PI);
  }
});
add("table",196,196,[64,64,64,64],c=>{
  const foil=grad(c,5,5,176,194,brass);
  c.lineJoin="round";
  frame(c,9,9,178,178,22,null,"#04100eca",17);
  frame(c,10,10,176,176,21,null,"#492d20",12);
  frame(c,10,10,176,176,21,null,grad(c,10,0,182,182,["#37251e","#804837","#45281f","#2f1d17","#663220"]),7);
  frame(c,7,7,182,182,24,null,foil,3);
  frame(c,14,14,168,168,17,null,"#180e0b",2);
  frame(c,17,17,162,162,15,null,foil,1.7);
  frame(c,20,20,156,156,13,null,"#040b0d72",3);
  mirror(c,196,196,()=>{
    trace(c,[9,58,9,29,29,9,58,9,48,13,30,13,13,30,13,48],foil);
    trace(c,[15,25,25,15,23,23],"#231c16",foil,1.4);
    diamond(c,19,19,3,3,"#f4d8a0");
    trace(c,[23,39,23,33,33,23,39,23,31,27,27,31],"#c5a365a7");
  });
});

// Same 102 × 133 live bounds as the original piece. Both passes are neutral
// and multiply by the equipped face and rim, including joker / sealed tints.
function rounded(c,x,y,w,h,r,ink,edge,thick=1){
  c.beginPath();c.roundRect(x,y,w,h,r);
  if(ink){c.fillStyle=ink;c.fill()}
  if(edge){c.strokeStyle=edge;c.lineWidth=thick;c.stroke()}
}
add("tile_side",112,144,null,c=>{
  rounded(c,3,12,106,130,19,"#00000045");
  rounded(c,5,13,102,127,16,"#0000007d");
  rounded(c,5,10,102,127,16,grad(c,5,0,107,0,[
    "#786659","#ede2d7","#fffaf2","#e9decf","#e5dbcd","#fffdf7","#c0ad98","#726456"
  ]),"#4e433a",1.5);
  rounded(c,5,11,102,120,16,"#543e2880");
  trace(c,[22,134,91,134],null,"#ffe7bdba",1.4);
});
add("tile_face",112,144,null,c=>{
  const polish=grad(c,12,0,99,130,["#ffffff","#d9cebf","#ffffff","#cabca9","#fcf7ed"]);
  rounded(c,5,4,102,124,16,polish,"#64564abd",1.5);
  rounded(c,8,7,96,117,13,grad(c,0,7,18,124,["#ffffff","#fffefa","#faf8f5","#ece6dd"]),"#ffffff",1.6);
  rounded(c,10,10,92,111,11,null,"#8567414f",1.5);
  trace(c,[18,8,90,8],null,"#ffffff",2);
  // A recessed stamp behind the existing suit pip.
  circle(c,56,98,14,"#ffffffad");
  circle(c,56,97,14,grad(c,56,83,56,111,["#b9a68671","#e3d8ca55","#ffffff91"]));
});
for(const state of ["new","error","pending","base"])add("grip_"+state,32,48,null,c=>{
  c.lineCap="round";c.lineJoin="round";
  if(state==="base"){
    for(const x of [10,22])for(const y of [7,24,41])circle(c,x,y,3.4,"#ffffff");
    return;
  }
  for(const y of [4,44])for(const x of [10,22])circle(c,x,y,2.3,"#ffffffa6");
  if(state==="new")trace(c,[4,24,12,32,28,16],null,"#ffffff",5.5);
  if(state==="pending")for(const x of [5,16,27])circle(c,x,24,3.3,"#ffffff");
  if(state==="error"){
    trace(c,[16,14,16,25],null,"#ffffff",6.1);circle(c,16,33,3.2,"#ffffff");
  }
});


// Each crest has as many facets in its crown as its catalogue rank.
// All stems / corner cuts end before the stretchable centre.
const ranks = [
  {ink:["#253c49","#152631","#101b23","#0c141c"],foil:["#6f8789","#edf5ff","#8299ac","#506171","#d7e8ec","#8da8b5"],stone:["#e7f4ff","#7a9ea9","#304353"]},
  {ink:["#403720","#26261d","#1b1c1c","#121718"],foil:gold,stone:["#fff1b0","#dc9741","#793e19"]},
  {ink:["#393057","#24223d","#171928","#111825"],foil:["#6275b9","#9fe2f4","#fce1ff","#a181cd","#8273cd","#93e8d8","#d9c8ff"],stone:["#eafcff","#b29df3","#5734a3"]},
  {ink:["#502830","#2d1d28","#211a24","#15151e"],foil:["#9a492a","#fff1bf","#eb9369","#af4843","#ffe69b","#bd7944"],stone:["#fff3ae","#ff7751","#9c243a"]},
];
function corners(c,w,h,n,metal){
  mirror(c,w,h,()=>{
    trace(c,[9,53,9,33,33,9,53,9,42,12,35,12,12,35,12,42],metal);
    trace(c,[14,40,14,34,34,14,40,14],null,metal,1.5);
    if(n>1){
      diamond(c,17,17,6,6,"#09131b",metal,2.2);
      diamond(c,17,17,2.6,2.6,metal);
    }
    if(n>=3)trace(c,[6,31,6,18,18,6,31,6,21,10,10,21],metal);
    if(n===4)trace(c,[5,52,8,44,8,23,23,8,44,8,52,5],null,"#ffefcd",1.1);
  });
}
for(const [i,r] of ranks.entries()){
  const n=i+1;
  add("card_"+n,168,180,[56,62,56,56],c=>{
    const foil=grad(c,3,0,143,190,r.foil);
    c.lineJoin="round";
    frame(c,3,4,162,173,17,"#060b12","#010407bb",5);
    frame(c,5,5,158,170,16,grad(c,0,3,0,178,r.ink),foil,3.5);
    c.save();c.clip();
    c.save();c.scale(1.6,1);light(c,52,2,64,r.stone[1],.19);c.restore();
    const shadow=grad(c,0,0,0,58,["#00000000","#050912ce","#00000000"]);
    for(let j=0;j<3;j++)trace(c,[6,31+j*7,31+j*7,6,41+j*7,6,6,41+j*7],shadow);
    c.restore();
    frame(c,9,9,150,162,18,null,"#050d12",3.8);
    frame(c,11,11,146,158,18,null,foil,1.25);
    frame(c,14,14,140,152,18,null,"#ffffff18",1.2);
    corners(c,168,180,n,foil);
  });
  add("crest_"+n,156,64,null,c=>{
    const metal=grad(c,0,13,154,52,r.foil);
    const gem=grad(c,55,4,92,51,r.stone);
    c.lineJoin="round";
    for(const a of [1,-1]){
      c.save();if(a<0){c.translate(156,0);c.scale(-1,1)}
      trace(c,[6,31,34,31,55,23,78,31,78,43,40,38],"#0d1319",metal,2);
      trace(c,[9,32,46,33,58,25,52,36],metal);
      if(n>1)trace(c,[20,23,43,24,67,13,48,28,39,29],metal);
      if(n>2)trace(c,[39,17,49,17,66,8,53,21],metal);
      if(n>3)trace(c,[44,41,58,42,71,55],metal);
      c.restore();
    }
    const k=15+n;
    diamond(c,78,31,k+6,k+7,"#080e15",metal,3);
    diamond(c,78,31,k,k+1,gem,r.stone[0],1.6);
    trace(c,[78-k,31,78,10+n,81,27],r.stone[0]);
    trace(c,[78,32,78+k,31,78,32+k],r.stone[2]);
    trace(c,[78-k,31,78,32+k,74,32],r.stone[1]);
    diamond(c,78,30,6,9,gem,"#ffffff8e",1.2);
    light(c,75,23,14,r.stone[0],.4);
    for(let j=0;j<n;j++)diamond(c,78+(j-(n-1)/2)*8,59,2.3,2.5,r.stone[0]);
  });
}
// Thin interleaved highlight. Its empty interior cannot flash across text.
add("edge_light",132,132,[46,46,46,46],c=>{
  for(const [w,a] of [[10,"#ffffff1d"],[6,"#ffffff44"],[2.8,"#ffffff"]])
    frame(c,5,5,122,122,16,null,a,w);
  frame(c,11,11,110,110,18,null,"#ffffffe0",1.4);
});
add("dial",184,184,null,c=>{
  c.translate(92,92);
  light(c,0,0,91,"#ffffff",.18);
  circle(c,0,0,80,null,"#ffffff83",1.6);
  circle(c,0,0,66,"#01090f47","#ffffffa0",1);
  for(let i=0;i<48;i++){
    const major=i%6===0,mid=i%3===0;
    if(major)diamond(c,0,-78,3.2,10,"#ffffffe0");
    else trace(c,[0,-77,0,mid?-68:-73],null,mid?"#ffffffe0":"#ffffff8e",mid?1.7:1.2);
    c.rotate(tau/48);
  }
  for(let j=0;j<8;j++){
    c.beginPath();c.arc(0,0,84,.09,tau/8-.09);c.lineWidth=1;c.strokeStyle="#ffffff7e";c.stroke();
    c.rotate(tau/8);
  }
});
// The matte overlaps a square crop; no copy of a portrait is stored here.
add("cameo",160,160,null,c=>{
  const foil=grad(c,0,0,140,152,["#6c6363","#fffefc","#ae9391","#857678","#fffbee","#807773"]);
  mirror(c,160,160,()=>{
    trace(c,[0,0,40,0,0,40],"#0a121a");
    trace(c,[4,29,4,12,12,4,29,4,16,10,10,16],foil);
    diamond(c,8,8,3.5,3.5,"#ffeeca");
  });
  frame(c,3,3,154,154,35,null,"#09121d",6);
  frame(c,4,4,152,152,35,null,foil,4);
  frame(c,8,8,144,144,32,null,"#0a132394",5);
  frame(c,9,9,142,142,32,null,"#fff9e885",1.6);
});

function render(){
  const {canvas,map,bottom}=pack("salon",items,768,1024);
  const dst=createCanvas(768,Math.ceil((bottom+2)/4)*4);
  dst.getContext("2d").drawImage(canvas,0,0);
  fs.writeFileSync("assets/original/salon.png",dst.toBuffer("image/png"));
  const rows=Object.entries(map).map(([k,v])=>`\t\t${k} = { ${v.join(", ")} },`);
  return "\tsalon = {\n"+rows.join("\n")+"\n\t},\n";
}
module.exports = {render};
if(require.main===module){
  const p="src/client/Sprites.luau";
  const src=fs.readFileSync(p,"utf8").replaceAll("\r","").replace(/\tsalon = \{\n[\s\S]*?\n\t\},\n/,"");
  if(!src.includes("\tstage = {"))throw Error("Missing sprite map");
  fs.writeFileSync(p,src.replace("\tstage = {",render()+"\tstage = {"));
}

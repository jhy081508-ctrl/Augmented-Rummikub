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

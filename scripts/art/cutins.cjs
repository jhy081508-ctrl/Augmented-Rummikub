// Neutral ink plates for UI compositing. Generate with Node and @napi-rs/canvas.
// The only inputs are these paths and a fixed seed. Each slot has a 4px gutter.
const { createCanvas, Path2D } = require("@napi-rs/canvas");
const fs = require("node:fs");
const page = createCanvas(1024, 1024), dest = page.getContext("2d");
let g, seed = 317839;
const pi = Math.PI, tau = pi * 2, white = "#ffffff", night = "#080c1a";
const rnd = (a, b) => a + (b - a) * ((seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 2 ** 32);
function draw(slot, fn) {
  const canvas = createCanvas(768, 768);
  g = canvas.getContext("2d");
  g.scale(3, 3);
  g.translate(128, 128);
  g.beginPath(); g.rect(-124, -124, 248, 248); g.clip();
  g.lineCap = g.lineJoin = "round";
  fn();
  dest.imageSmoothingQuality = "high";
  dest.drawImage(canvas, ((slot - 1) % 4) * 256, Math.floor((slot - 1) / 4) * 256, 256, 256);
}
function paint(d, fill, stroke, width = 1) {
  const p = new Path2D(d);
  if (fill) { g.fillStyle = fill; g.fill(p); }
  if (stroke) { g.strokeStyle = stroke; g.lineWidth = width; g.stroke(p); }
}
function gradient(x, y, X, Y, ...colors) {
  const grad = g.createLinearGradient(x, y, X, Y);
  colors.forEach((c, i) => grad.addColorStop(i / (colors.length - 1), c));
  return grad;
}
function arc(r, a, b, c, width, x = 0, y = 0) {
  g.beginPath(); g.arc(x, y, r, a, b);
  g.strokeStyle = c; g.lineWidth = width; g.stroke();
}
function glow(x, y, r, opacity = 1) {
  g.save(); g.globalAlpha *= opacity;
  const grad = g.createRadialGradient(x, y, 0, x, y, r);
  for (const [k, c] of [[0,white],[.07,"#ffffffed"],[.18,"#ffffff99"],[.43,"#ffffff40"],[1,"#ffffff00"]])
    grad.addColorStop(k,c);
  g.fillStyle = grad; g.fillRect(x-r,y-r,2*r,2*r); g.restore();
}
function around(n, fn) {
  for (let i = 0; i < n; i++) {
    g.save(); g.rotate(tau * i / n); fn(i); g.restore();
  }
}

// 1. Unidentified member. No costume, logo, hairstyle, face or weapon.
draw(1, () => {
  glow(0,-16,116,.72);
  arc(86,-2.78,-.36,"#ffffff8f",1);
  arc(82,-1.9,-.15,"#ffffff6b",.75);
  const bust = "M-119 123 L-110 88 Q-108 77 -94 70 L-38 43 Q-26 38 -26 15 L-37 -5 Q-44 -7 -46 -27 L-42 -32 Q-49 -92 0 -96 Q49 -92 42 -32 L46 -27 Q44 -7 37 -5 L26 15 Q26 38 38 43 L94 70 Q108 77 110 88 L119 123Z";
  paint(bust, gradient(-76,-46,73,82,"#465475","#151b33","#070a15","#12172a"), "#edf6ff",1.7);
  paint("M-42 -34 Q-47 -92 0 -96 Q-45 -81 -37 -18Z M-27 23 Q-31 43 -46 48 L-107 85 Q-108 77 -94 70 L-38 43Z","#ffffff65");
  paint("M25 14 L8 35 L-12 39 L27 30Z M104 78 L59 58 L92 88Z","#0b0c1d");
  paint("M-7 -74 L1 -83 L9 -74 L1 -65Z",null,"#ffffff80",.8);
  g.globalCompositeOperation = "destination-in";
  g.fillStyle = gradient(0,30,0,122,white,white,"#ffffff00"); g.fillRect(-124,-124,248,248);
});
// 2. Perspective lines, with a clear centre.
draw(2, () => {
  around(210, i => {
    const x = rnd(33,112), end = rnd(102,172), w = i % 6 ? rnd(.2,1.1) : rnd(1.6,4);
    g.globalAlpha = rnd(.19,.91);
    paint(`M${x} 0 L${end} -${w} L${end} ${w*.6}Z`,gradient(x,0,end,0,"#ffffff22",white));
  });
});
// 3. Lens caustic. Can be stretched separately from other eye accents.
draw(3, () => {
  glow(0,0,122,.8);
  glow(0,0,55,.98);
  paint("M-124 0 Q-7 -2 -4 -5 L0 -86 L4 -5 Q8 -2 124 0 Q7 2 4 5 L0 86 L-4 5 Q-8 2 -124 0",white);
  for(const d of [-1,1]) {glow(57*d,0,8,.4); glow(73*d,0,4,.56);}
});
// 4. Three churning arms, with a second layer rotating in opposition.
draw(4, () => {
  glow(0,0,110,.78);
  around(3, () => {
    paint("M-13 5 Q-39 -41 19 -76 Q68 -103 104 -48 Q57 -90 12 -48 Q-19 -22 -13 5",gradient(82,-86,-2,8,"#ffffff00","#ffffffde",white));
    for(let j=0;j<23;j++){
      const r=rnd(20,117), a=rnd(.05,1.2);
      arc(r,a,a+rnd(.15,1.47),"#ffffff82",rnd(.25,1.5));
    }
  });
  glow(0,0,47);
});
// 5. Foil card with inset diamond pip.
draw(5, () => {
  paint("M-65 -99 L66 -99 L66 99 L-65 99Z",gradient(-32,-110,45,98,"#ffffff","#929aaf","#25273a","#7c7e8a"),white,3);
  paint("M-56 -90 L57 -90 L57 90 L-56 90Z",night,"#ffffffda",1.5);
  around(2, () => {
    paint("M0 -67 L41 0 L0 -43 L-41 0Z",white);
    paint("M-45 -79 l7 10 l-7 10 l-7 -10Z",white);
    paint("M0 -31 L21 0 L0 0 L-21 0Z",white);
    paint("M-57 -52 L-38 -35 L-57 0 Z","#ffffff53");
  });
  glow(0,0,79,.48);
});
// 6. A formation of anonymous visors with spear tips breaking the horizon.
draw(6, () => {
  for(let i=0;i<20;i++){
    g.save(); g.translate(rnd(-116,110),rnd(-112,-29)); g.rotate(rnd(-.23,.23));
    paint("M-1 171 L-1 24 L-5 22 L0 0 L5 22 L1 24 L1 171",night,"#ffffff90",.75);
    g.restore();
  }
  for (const i of [-3,3,-2,2,-1,1,0]) {
    g.save();g.translate(i*37,19+Math.abs(i)*10);g.scale(1-Math.abs(i)*.1,1-Math.abs(i)*.1);
    paint("M-45 101 L-38 34 L-50 0 L-18 15 L-13 3 L-21 -40 L-4 -60 L0 -79 L6 -60 L20 -40 L15 3 L20 12 L50 0 L38 34 L47 101Z",night,"#ffffffae",1.9);
    paint("M-17 -31 L0 -25 L17 -31 L10 -21 L0 -19 L-10 -21Z M-43 7 L0 34 L44 5 L0 45Z",white);
    glow(0,-23,35,.6);g.restore();
  }
  g.globalCompositeOperation="destination-in";g.fillStyle=gradient(0,2,0,121,white,white,"#ffffff00");g.fillRect(-124,-124,248,248);
});
// 7. Curling banks of pearl vapour.
draw(7, () => {
  const d="M-119 22 Q-111 -9 -74 -15 C-66 -53 -9 -60 0 -21 C12 14 -31 25 -33 6 C-37 -6 -20 -11 -17 -1 C-7 -22 -49 -26 -50 4 Q-50 36 -5 30 C51 17 17 -42 68 -45 Q101 -53 119 -22 Q87 -42 74 -19 Q128 -7 80 25 Q52 56 -40 46Z";
  paint(d,gradient(0,-46,0,55,white,"#eeeeff","#a7a0c6aa","#ffffff00"),white,2.2);
  paint("M-110 46 Q-78 64 -26 58 M38 -42 Q58 -72 103 -51 M-72 -39 Q-57 -60 -37 -57",null,white,2);
});
// 8. Orb with latitude lines, two meridians and a luminous edge.
draw(8, () => {
  arc(105,0,tau,white,2.1);arc(99,0,tau,"#ffffff94",.8);
  for(let i=-3;i<=3;i++){
    const x=i*27, k=Math.sqrt(105*105-x*x);
    paint(`M${-k} ${x} Q0 ${x+29} ${k} ${x}`,null,"#ffffff66",.8);
    paint(`M0 -105 Q${i*59} 0 0 105`,null,"#ffffff84",.8);
  }
  glow(-73,-75,49);glow(88,55,40);
});
// 9. Open palm in perspective, behind the spatial grid.
draw(9, () => {
  paint("M-64 119 L-59 67 C-68 14 -88 -12 -91 -24 Q-91 -38 -79 -34 L-42 -5 L-59 -68 Q-58 -86 -44 -77 L-14 -26 L-16 -96 Q-11 -111 0 -99 L18 -31 L31 -87 Q38 -98 45 -87 L46 -10 L73 -55 Q88 -65 89 -51 L67 26 Q65 56 25 80 L19 120Z",gradient(-75,-70,16,114,"#dbeeff","#414466","#0c0b1d"),white,2);
  paint("M-50 -10 Q-25 2 -16 45 M-13 43 Q4 4 45 -2 M15 67 L-1 82 L-22 71",null,"#eeffffbd",2);
  glow(5,13,62,.9);
});
// 10. Ragged edge, stretched for the top and bottom of the panel.
draw(10, () => {
  for(let i=0;i<130;i++) {
    const a=rnd(-196,60),y=rnd(-44,42),b=a+rnd(10,254);
    paint(`M${a} ${y} L${b} ${y-rnd(-3,4)} L${a+16} ${y+rnd(.8,11)}Z`,"#ffffffd0");
  }
  g.globalCompositeOperation="destination-in";g.fillStyle=gradient(-123,0,123,0,"#ffffff00",white,white,"#ffffff00");g.fillRect(-124,-124,248,248);
});
// 11. An illuminated metal nib and a hairline.
draw(11, () => {
  paint("M-4 106 L-32 43 L-17 11 L17 11 L32 43 L0 111 L-1 49Z",gradient(-29,38,28,47,"#a0a5ba",white,"#525570",white),white,1.8);
  paint("M-14 10 L-10 -111 L10 -111 L14 10Z",night,white,2);
  paint("M-20 8 H20 V19 H-20Z M-18 -11 H18 V-6 H-18Z",white);
  glow(0,106,23);
});
// 12. Escapement ring and dial graduations.
draw(12, () => {
  around(60, i => {
    g.fillStyle = i % 5 ? "#ffffffaa" : white;
    g.fillRect(102, -1.3, i%5 ? 5 : 15, i%5 ? 1.1 : 3);
    if (!(i % 5)) paint("M94 -3 L99 0 L94 3 L83 0Z", white);
  });
  arc(110,0,tau,white,.8);arc(79,0,tau,"#ffffffb3",1.5);
  around(3,()=>{arc(117,.03,1.62,white,2);arc(121,1.07,1.79,"#ffffffa1",.6)});
  glow(105,0,24);
});
// 13. Uneven pressure front, for both compression and release.
draw(13, () => {
  around(5,()=>{
    paint("M91 12 Q107 68 24 110 Q91 65 88 39Z",white);
    paint("M112 5 Q110 55 67 85 Q116 36 112 5Z","#ffffffde");
    for(let i=0;i<18;i++){
      const r=rnd(75,121), a=rnd(0,1.1);
      arc(r,a,a+rnd(.1,.5),"#ffffff84",rnd(.2,1.95));
    }
  });
});
// 14. A low horizon throwing off many individual flickering tongues.
draw(14, () => {
  for(let i=0;i<59;i++){
    g.save();const x=rnd(-126,128);g.translate(x,122);g.scale(rnd(.23,1.05),rnd(.16,1));
    g.rotate(rnd(-.2,.2));g.globalAlpha=rnd(.3,.99);
    paint("M-18 0 Q-21 -36 -5 -74 Q14 -113 1 -128 Q25 -101 3 -66 Q-1 -44 14 -18 Q27 -81 35 -70 Q27 -24 22 0Z",
      gradient(0,-129,0,0,"#ffffff33","#ffffffa6",white));
    g.restore();
  }
  for(let i=0;i<46;i++){
    const x=rnd(-117,119),y=rnd(-114,43);
    paint(`M${x} ${y} l3 -9 l-1 14Z`,white);
  }
});
// 15. Graduated print screen, sized independently from the artwork.
draw(15, () => {
  for(let i=-16;i<=16;i++)for(let j=-16;j<=16;j++){
    const x=i*8+(j%2)*4, y=j*8;
    const r=2.8*Math.pow(Math.max(0,1-Math.hypot(x,y)/140),.9);
    g.fillStyle="#ffffffed";g.beginPath();g.arc(x,y,r,0,tau);g.fill();
  }
});
// 16. Thin sweeps with asymmetric ends, for scanning a band of light.
draw(16, () => {
  for (let i=0;i<35;i++){
    const y = rnd(-87,87), a=rnd(-114,0), len=rnd(17,154);
    paint(`M${a} ${y} l${len} -3 l${-len*.89} ${rnd(5,11)}Z`,
      gradient(a,0,a+len,0,"#ffffff00","#ffffffb3","#ffffff22"));
  }
});
fs.writeFileSync("assets/original/cutins.png",page.toBuffer("image/png"));

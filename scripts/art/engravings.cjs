// Engraved metal inlays. Artwork paths and author names in assets/engravings.
// Build with NODE_PATH=tools/node_modules node scripts/art/engravings.cjs
// and then node scripts/atlas.cjs medals tokens crests.
const { createCanvas, Path2D, ImageData } = require("@napi-rs/canvas");
const fs = require("node:fs");
const assert = require("node:assert/strict");
const plates = require("../../assets/engravings/plates.json");
const { clamp, rgb } = require("./relief.cjs");
const metals = [
  null,
  ["0a121b", "25323a", "536675", "89979b", "c8d5d6", "edf2ef", "fffced"],
  ["170f0a", "392010", "714421", "b57e39", "e7ba68", "ffe199", "fff6d1"],
  ["150e1c", "302137", "604653", "ad8073", "e3bb94", "fff0cd", "ffffee"],
  ["180b09", "482015", "8a3920", "c6703a", "efa955", "ffdb90", "ffffdb"],
].map(row => row && row.map(rgb));

// A two-pass chamfer transform in source pixels. The face, raised lip,
// fine carved rim and cast shadow share exactly the same signed contour.
function distance(mask, n, inside) {
  const d = new Float32Array(n*n);
  for (let i=0; i<d.length; i++) d[i] = (mask[4*i+3] >= 128) === inside ? n : 0;
  for (const a of [1,-1]) {
    for (let y=a===1 ? 1 : n-2; y>0 && y<n-1; y+=a) {
      for (let x=a===1 ? 1 : n-2; x>0 && x<n-1; x+=a) {
        const i = y*n + x, j = i-a*n;
        if (!d[i]) continue;
        d[i] = Math.min(d[i], d[i-a]+1, d[j]+1, d[j-1]+Math.SQRT2, d[j+1]+Math.SQRT2);
      }
    }
  }
  return d;
}

function plate(entry, size) {
  const n = 3 * size, unit = n/100;
  const canvas = createCanvas(n,n);
  const ctx = canvas.getContext("2d");
  const symbol = new Path2D(entry.path);
  const [l,t,r,b] = symbol.computeTightBounds();
  const scale = n * .893/Math.max(r-l,b-t);
  ctx.translate(n*.496, n*.481);
  ctx.scale(scale,scale);
  ctx.translate(-(l+r)/2,-(b+t)/2);
  ctx.fillStyle="#fff";
  ctx.fill(symbol);
  ctx.resetTransform();
  const m = ctx.getImageData(0,0,n,n).data;
  const inn = distance(m,n,true), out = distance(m,n,false);
  const ink = new Uint8ClampedArray(n*n*4);
  const palette = metals[entry.tier];
  function fill(i, brightness, alpha) {
    const v = clamp(brightness,0,5.999), j = v|0, f = v-j;
    for(let k=0;k<3;k++) ink[4*i+k] = palette[j][k]*(1-f)+palette[j+1][k]*f;
    ink[4*i+3] = alpha*255;
  }
  // Draw a satin face and vary the height only near edges. Normals are
  // sampled on both sides of the rim so thin strokes retain highlights.
  const height = new Float32Array(n*n);
  for (let i=0;i<height.length;i++) {
    const z = (inn[i] - 0.5)/unit;
    height[i] = clamp(z/1.48) + .18*clamp(z/4) - .105*Math.exp(-((z-2.75)**2)/.2);
  }
  const shadow = Math.round(1.72*unit)*n+Math.round(.68*unit);
  for (let y=2; y<n-2; y++) {
    for (let x=2; x<n-2; x++) {
      const i=y*n+x, u=x/unit, v=y/unit;
      const d = (inn[i]-.5)/unit;
      if (d<0) {
        const edge = (out[i]-.5)/unit;
        const shade = out[i-shadow]/unit;
        if (edge < 1.16) fill(i,.38,1);
        else if (shade < 1.14) fill(i,edge < 1.64 ? 1.8 : .52,.94);
        else if (shade < 4) fill(i,0, .56*clamp(1-(shade-1)/3));
        continue;
      }
      const dx = (height[i+1]-height[i-1])*.68 + (height[i+2]-height[i-2])*.16;
      const dy = (height[i+n]-height[i-n])*.68 + (height[i+2*n]-height[i-2*n])*.16;
      const gleam = (dx*.52 + dy*.86)*unit*2.88;
      const a = v + u*.23 + 3*Math.sin(u*.064);
      const band = 1.33*Math.exp(-((a-34)**2)/139) + .83*Math.exp(-((a-80)**2)/141);
      const hatch = Math.cos((u*.67+v)*3.12);
      const brush = Math.sin(u*.719-v*.27)*.058 + Math.cos(v*2.7+u*.26)*.065;
      const darkBand = 1.17*Math.exp(-((a-62)**2)/115);
      const rim = .64*Math.exp(-((a-93)**2)/60)*clamp(d/2);
      let metal = 3.93 + band + brush - .011*(a-45) - darkBand + rim;
      if (d<1.7) {
        metal = 3.46 + gleam*1.15 + .28*band;
        if (d < .4) metal += .18;
      } else if (d<2.16) metal += .72;
      else if (d<2.83) metal -= 1.26;
      else {
        metal -= clamp((a-31)/32)*clamp((hatch-.18)*1.6)*.89;
        metal -= Math.max(0, Math.cos((u*.62-v)*2.3)-.6)*clamp((a-63)/19);
      }
      fill(i,metal,1);
    }
  }
  ctx.putImageData(new ImageData(ink,n,n),0,0);
  return canvas;
}

function sheet(key, entries, columns, size) {
  const canvas = createCanvas(columns*size*2,Math.ceil(entries.length/columns)*size*2);
  const c=canvas.getContext("2d");
  c.imageSmoothingQuality="high";
  for (const [index,entry] of entries.entries()) {
    c.drawImage(plate(entry,size), (index%columns)*size*2, Math.floor(index/columns)*size*2,size*2,size*2);
  }
  fs.writeFileSync("assets/original/"+key+".png",canvas.toBuffer("image/png"));
}
assert.equal(new Set(plates.map(p=>p.source)).size,205);
for(let i=0;i<179;i++)assert.equal(plates[i].id,"A"+String(i+1).padStart(3,"0"));
sheet("medals",plates.slice(0,90),10,100);
sheet("tokens",plates.slice(90,179),10,100);
sheet("crests",plates.slice(179),6,168);

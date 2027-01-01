// Illustrations are local. Replace only the two selected 4:3 cells, keeping
// every other cell byte-identical even when there is transparent padding.
"use strict";
const assert = require("node:assert/strict");
const {zstdDecompressSync} = require("node:zlib");
const {pack} = require("./motion-pages.cjs");

function sheet(bytes, w, h) {
  const pieces = pack(bytes, 17).toString("base64").match(/.{1,120000}/g);
  assert(pieces.length <= 40);
  return [[w,h,pieces.length].join(" "), ...pieces];
}

function install(saved, cards) {
  if (!cards.size) return;
  const {createCanvas,ImageData}=require("@napi-rs/canvas");
  const [header, ...pieces] = saved.textures.get("portraitfolio");
  const [w,h] = header.split(" ").map(Number);
  const pixels = zstdDecompressSync(Buffer.from(pieces.join(""),"base64"), {maxOutputLength:w*h*4});
  assert.equal(pixels.length, w*h*4);
  const changed = new Map();
  const patches = {};
  for (const [key, card] of cards) {
    assert(key==="light" || key==="luffy", "unexpected illustrated rig");
    const slot = saved.manifest[key];
    assert(slot && slot.key === "portrait"+key && card.length===1024*768*4, "invalid card for "+key);
    const [x,y,tw,th] = slot.thumb;
    assert([x,y,tw,th].every(Number.isInteger) && x>=0 && y>=0 && tw>0 && th>0 && x+tw<=w && y+th<=h);
    assert(Math.abs(tw*3-th*4)<=4, "expected the 4:3 portrait cell");
    for (const [other,entry] of Object.entries(saved.manifest)) {
      if (key===other) continue;
      const [l,t,ww,hh] = entry.thumb;
      assert(x+tw<=l || x>=l+ww || y+th<=t || y>=t+hh, "overlapping portrait cells");
    }
    const full = createCanvas(1024,768);
    full.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(card),1024,768),0,0);
    const g = createCanvas(tw,th).getContext("2d");
    g.imageSmoothingQuality = "high";
    g.drawImage(full,0,0,tw,th);
    const thumbnail = Buffer.from(g.getImageData(0,0,tw,th).data);
    for(let row=0;row<th;row++) {
      const start = row*tw*4;
      thumbnail.copy(pixels, ((y+row)*w+x)*4, start, start+tw*4);
    }
    changed.set(slot.key,sheet(card,1024,768));
    patches[key]={...slot, width:1024,height:768,illustrated:true};
  }
  changed.set("portraitfolio",sheet(pixels,w,h));
  // Commit only after all views are prepared and all source checks passed.
  for (const [name,data] of changed) saved.textures.set(name,data);
  Object.assign(saved.manifest,patches);
}
module.exports={install};

// The contact sheet and the animation rig must agree on the portrait's
// coordinate system. Keep both paths in the same 1024-pixel viewport.
const fs = require("node:fs");

function sourceRect(im) {
  // The supplied phone captures have a centred panel and black bars.
  // Ordinary exports, including alpha, use the whole texture.
  const { width: w, height: h, data } = im;
  if (w !== 1170 || h !== 2532) return [0, 0, w, h];
  function dense(y) {
    let pixels = 0;
    for (let i = y * w * 4; i < (y + 1) * w * 4; i += 4)
      if (data[i + 3] && (data[i] || data[i + 1] || data[i + 2])) pixels++;
    return pixels > w * .38;
  }
  let top = h / 2, end = top;
  while (top > 0 && dense(top - 1)) top--;
  while (end < h && dense(end)) end++;
  if (top > 0 && top === h - end && end - top >= 600) return [0, top, w, end - top];
  return [0, 0, w, h];
}

function readPanel(key) {
  const { createCanvas, ImageData } = require("@napi-rs/canvas");
  const { PNG } = require("pngjs");
  const im = PNG.sync.read(fs.readFileSync("assets/collab/source/" + key + ".png"));
  const rect = sourceRect(im), scale = Math.min(1, 1024 / Math.max(rect[2], rect[3]));
  const w = Math.max(1, Math.round(rect[2] * scale)), h = Math.max(1, Math.round(rect[3] * scale));
  const tex = createCanvas(im.width, im.height);
  tex.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(im.data), im.width, im.height), 0, 0);
  const original = createCanvas(w, h);
  const ctx = original.getContext("2d");
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(tex, ...rect, 0, 0, w, h);
  return { rect, original };
}

module.exports = { readPanel, sourceRect };

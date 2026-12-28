// Personal Studio build only. Never writes to play/, src/ or assets/packed/.
// NODE_PATH=tools/node_modules node scripts/cutins.cjs [private-recordings.luau]
// Original PNGs stay byte-for-byte in assets/collab/source and outside Git.
const fs = require("node:fs"), path = require("node:path"), z = require("node:zlib");
const { createCanvas, ImageData } = require("@napi-rs/canvas");
const { PNG } = require("pngjs");
const assert = require("node:assert/strict");
const root = path.resolve("tools");
fs.mkdirSync(root, { recursive: true });
const dir = fs.mkdtempSync(path.join(root, "cutins-"));
for (const name of ["default.project.json", "src", "assets/packed"])
  fs.cpSync(name, path.join(dir, name), { recursive: true });
const activation = path.join(dir, "src/client/Activation");
if (process.argv[2]) {
  // Only numeric fields named by the public template can enter the private copy.
  const values = fs.readFileSync(process.argv[2], "utf8").replaceAll("\r", "");
  const file = path.join(activation, "Recordings.luau");
  const ids = new Map([...values.matchAll(/^\s*(\w+)\s*=\s*["']?(?:rbxassetid:\/\/)?([1-9]\d{0,19})["']?\s*,/gm)].map(m => [m[1], m[2]]));
  let used = 0;
  fs.writeFileSync(file, fs.readFileSync(file, "utf8").replace(/^(\s*)(\w+) = 0,/gm, (line, space, key) => {
    if (!ids.has(key)) return line;
    used++;
    return space + key + ' = "' + ids.get(key) + '",';
  }));
  assert(used > 0, "no matching recording slots");
}
const manifest = {};
const names = [...fs.readFileSync(path.join(activation, "Profiles.luau"), "utf8")
  .matchAll(/^add\(\s*"([a-z_]+)",/gm)].map(m => m[1]);
assert.equal(names.length, 15);

function sourceRect(im) {
  // The nine supplied phone captures are letterboxed. Use their contiguous
  // centre panel as a texture viewport. Ordinary transparent exports use the full PNG.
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

for (const name of names) {
  const src = "assets/collab/source/" + name + ".png";
  if (!fs.existsSync(src)) continue;
  const im = PNG.sync.read(fs.readFileSync(src));
  const rect = sourceRect(im), scale = Math.min(1, 768 / Math.max(rect[2], rect[3]));
  const w = Math.max(1, Math.round(rect[2] * scale)), h = Math.max(1, Math.round(rect[3] * scale));
  const tex = createCanvas(im.width, im.height);
  tex.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(im.data), im.width, im.height), 0, 0);
  const ctx = createCanvas(w, h).getContext("2d");
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(tex, ...rect, 0, 0, w, h);
  const rgba = Buffer.from(ctx.getImageData(0, 0, w, h).data);
  const packed = z.zstdCompressSync(rgba, { params: { [z.constants.ZSTD_c_compressionLevel]: 12 } });
  assert(z.zstdDecompressSync(packed).equals(rgba));
  const chunks = packed.toString("base64").match(/.{1,120000}/g);
  const key = "portrait" + name.replaceAll("_", "");
  const save = (suffix, value) => fs.writeFileSync(path.join(dir, "assets/packed", key + suffix + ".txt"), value);
  chunks.forEach((chunk, i) => save("_" + (i + 1), chunk));
  save("", [w, h, chunks.length].join(" "));
  manifest[name] = { key, rect, width: w, height: h };
}
assert(Object.keys(manifest).length, "No PNGs in assets/collab/source/");
fs.writeFileSync(path.join(dir, "portraits.json"), JSON.stringify(manifest, null, 2));
console.log(dir);

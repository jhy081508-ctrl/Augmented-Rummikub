// Personal Studio build only. Never writes to play/, src/ or assets/packed/.
// NODE_PATH=tools/node_modules node scripts/cutins.cjs [private-recordings.luau] [--place | --compact]
// --place packages available clips. --compact re-encodes the complete set.
// Both write and size-check a local place without uploading it.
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
const args = process.argv.slice(2);
const compact = args.includes("--compact");
const recordingFile = args.find(arg => !arg.startsWith("--"));
if (recordingFile) {
  // Only numeric fields named by the public template can enter the private copy.
  const values = fs.readFileSync(recordingFile, "utf8").replaceAll("\r", "");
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
assert.equal(names.length, 10);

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

// One shared contact sheet is available before any of the full-resolution
// originals. Keep the rect in the generated copy, never in the public catalogue.
const entries = names.filter(name => fs.existsSync("assets/collab/source/" + name + ".png"));
const cols = Math.ceil(Math.sqrt(entries.length)), cell = cols <= 3 ? 288 : 248;
const album = createCanvas(Math.max(1, cols * cell), Math.max(1, Math.ceil(entries.length / (cols || 1)) * cell));
const mini = album.getContext("2d");
mini.imageSmoothingQuality = "high";
function writeTexture(key, canvas) {
  const { width: w, height: h } = canvas;
  const rgba = Buffer.from(canvas.getContext("2d").getImageData(0, 0, w, h).data);
  const packed = z.zstdCompressSync(rgba, { params: { [z.constants.ZSTD_c_compressionLevel]: 12 } });
  const chunks = packed.toString("base64").match(/.{1,120000}/g);
  const save = (suffix, value) => fs.writeFileSync(path.join(dir, "assets/packed", key + suffix + ".txt"), value);
  chunks.forEach((chunk, i) => save("_" + (i + 1), chunk));
  save("", [w, h, chunks.length].join(" "));
}

// Pack the supplied 16:9 print in place of the rooftop (never alongside it).
// Leave the original intact. Only the unused right gutter falls outside this
// viewport. The personal place uses all 1024 texels for the visible artwork.
const print = "assets/collab/private/ink-table.png";
if (fs.existsSync(print)) {
  const im = PNG.sync.read(fs.readFileSync(print));
  const right = Math.round(im.width * 0.8);
  const scale = Math.min(1, 1024 / Math.max(right, im.height));
  const poster = createCanvas(Math.round(right * scale), Math.round(im.height * scale));
  const original = createCanvas(im.width, im.height);
  original.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(im.data), im.width, im.height), 0, 0);
  const ctx = poster.getContext("2d");
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(original, 0, 0, right, im.height, 0, 0, poster.width, poster.height);
  const packed = path.join(dir, "assets/packed");
  for (const part of fs.readdirSync(packed)) {
    if (/^rooftop_\d+\.txt$/.test(part)) fs.unlinkSync(path.join(packed, part));
  }
  writeTexture("rooftop", poster);
  const art = path.join(dir, "src/client/Art.luau");
  const code = fs.readFileSync(art, "utf8");
  assert(code.includes("Art.inkTable = nil"));
  fs.writeFileSync(art, code.replace("Art.inkTable = nil", "Art.inkTable = " + poster.width / poster.height));
}

for (const [i,name] of entries.entries()) {
  const src = "assets/collab/source/" + name + ".png";
  const im = PNG.sync.read(fs.readFileSync(src));
  const rect = sourceRect(im), scale = Math.min(1, 1024 / Math.max(rect[2], rect[3]));
  const w = Math.max(1, Math.round(rect[2] * scale)), h = Math.max(1, Math.round(rect[3] * scale));
  const tex = createCanvas(im.width, im.height);
  tex.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(im.data), im.width, im.height), 0, 0);
  const original = createCanvas(w, h);
  const ctx = original.getContext("2d");
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(tex, ...rect, 0, 0, w, h);
  const key = "portrait" + name.replaceAll("_", "");
  writeTexture(key, original);
  const k = (cell - 6) / Math.max(w,h);
  const thumb = [i % cols * cell + 3, Math.floor(i / cols) * cell + 3, Math.max(1, Math.round(w*k)), Math.max(1, Math.round(h*k))];
  mini.drawImage(original, ...thumb);
  manifest[name] = { key, rect, width: w, height: h, thumb };
}
assert(entries.length || fs.existsSync(print), "No portrait PNGs or lobby print supplied");
if (entries.length) writeTexture("portraitfolio", album);
const config = path.join(activation, "Portraits.luau");
const bound = new Set();
const data = fs.readFileSync(config, "utf8").replace(/^(\s*)(\w+)\s*=\s*\{[ \t]*/gm, (line, space, key) => {
  const item = manifest[key];
  if (!item) return line;
  assert(!bound.has(key), "Duplicate portrait slot " + key);
  bound.add(key);
  return line + "thumb = { " + item.thumb.join(", ") + " }, ";
});
for (const name of entries) assert(bound.has(name), "Missing portrait slot " + name);
fs.writeFileSync(config, data);
fs.writeFileSync(path.join(dir, "portraits.json"), JSON.stringify(manifest, null, 2));
require("./motion.cjs").bundle(dir, manifest, compact ? require("./shared-motion.cjs").compact : null);
if (compact || args.includes("--place")) {
  const localRojo = path.join(root, process.platform === "win32" ? "rojo.exe" : "rojo");
  const rojo = process.env.ROJO || (fs.existsSync(localRojo) ? localRojo : "rojo");
  const place = path.join(dir, compact ? "RummyChaos-Publish.rbxl" : "RummyChaos-Personal.rbxl");
  const stage = path.join(dir, "rojo-input.rbxl");
  try {
    require("node:child_process").execFileSync(rojo, ["build", path.join(dir, "default.project.json"), "-o", stage],
      { windowsHide: true, stdio: ["ignore", "pipe", "inherit"] });
    require("./compact-place.cjs").compactPlace(stage, place);
  } finally {
    if (fs.existsSync(stage)) fs.unlinkSync(stage);
  }
  console.log(place);
} else {
  console.log(dir);
}

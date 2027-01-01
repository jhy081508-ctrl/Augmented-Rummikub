// Pack only inside the disposable Rojo project. Originals live outside it.
const fs = require("node:fs"), path = require("node:path");
const assert = require("node:assert/strict");
const { pack, split, join } = require("./motion-pages.cjs");
const pixel = require("./pixel-codec.cjs");

function writeSheet(dir, key, width, height, packed, previous = 0) {
  assert(/^[a-z][a-z0-9]*$/.test(key) && width >= 1 && height >= 1 && width <= 1024 && height <= 1024);
  const chunks = new Map();
  const count = split(chunks, key, packed);
  chunks.set(key, [width, height, count].join(" "));
  for (const [id, data] of chunks) fs.writeFileSync(path.join(dir, id + ".txt"), data, { flag: previous ? "w" : "wx" });
  for (let i = count + 1; i <= previous; i++) fs.unlinkSync(path.join(dir, key + "_" + i + ".txt"));
  return count;
}

// Only the private staging tree is ever repacked. The legacy header still
// means straight RGBA. Filtering is worthwhile primarily on large prints.
function leanSheet(key, header, original) {
  const [w, h] = header.split(" ").map(Number);
  const rgba = pixel.unpackSheet(original, header);
  let best = original, mode = header.split(" ")[3];
  const plain = pack(rgba, 19);
  if (plain.length < best.length) { best = plain; mode = undefined; }
  if (/^(portrait|char|special60|rooftop)/.test(key) && best.length > 256 * 1024) {
    const stride = key.startsWith("portrait") || key === "charcovers" ? w * 4 : 0;
    const candidate = pack(pixel.encode(rgba, stride), 19);
    // Avoid adding a client-side pass on textures with tiny savings.
    if (candidate.length + 32768 < best.length) {
      best = candidate;
      mode = stride ? "D2" : "D1";
    }
  }
  const result = new Map();
  const n = split(result, key, best);
  const meta = [w, h, n, ...(mode ? [mode] : [])].join(" ");
  assert(pixel.unpackSheet(best, meta).equals(rgba), "texture mismatch " + key);
  result.set(key, meta);
  return result;
}

function repack(dir, lean = false) {
  const tmp = path.dirname(path.dirname(fs.realpathSync(dir)));
  assert(path.dirname(tmp) === fs.realpathSync("tools") && path.basename(tmp).startsWith("cutins-"));
  assert(path.join(tmp, "assets", "packed") === fs.realpathSync(dir));
  let saved = 0;
  for (const f of fs.readdirSync(dir).filter(f => /^[a-z][a-z0-9]*\.txt$/.test(f))) {
    const key = f.slice(0, -4);
    const header = fs.readFileSync(path.join(dir, f), "utf8").trim();
    const [w, h, n] = header.split(" ").map(Number);
    const bytes = join({ get: k => fs.readFileSync(path.join(dir, k + ".txt"), "utf8") }, key, n);
    if (lean) {
      const next = leanSheet(key, header, bytes);
      const count = next.size - 1;
      saved += bytes.length - join(next, key, count).length;
      for (const [name, text] of next) fs.writeFileSync(path.join(dir, name + ".txt"), text);
      for (let i = count + 1; i <= n; i++) fs.unlinkSync(path.join(dir, key + "_" + i + ".txt"));
      continue;
    }
    const rgba = pixel.unpackSheet(bytes, header);
    assert.equal(rgba.length, w * h * 4);
    const smaller = pack(rgba, 19);
    if (smaller.length >= bytes.length) continue;
    saved += bytes.length - smaller.length;
    writeSheet(dir, key, w, h, smaller, n);
  }
  console.error("Lossless texture savings", saved, "bytes");
}
module.exports = { writeSheet, repack, leanSheet };

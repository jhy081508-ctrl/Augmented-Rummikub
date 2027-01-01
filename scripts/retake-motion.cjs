// Repaint selected shots from the actual portraits in a personal M2 place.
// No dependency on the original JPG directory or on uploaded media.
// node scripts/retake-motion.cjs previous.rbxl tools/retakes [profile ...]
const fs = require("node:fs");
const path = require("node:path");
const z = require("node:zlib");
const assert = require("node:assert/strict");
const { createHash } = require("node:crypto");
const { tracks, keep, sharedValues, verify } = require("./motion.cjs");
const { assemble, decode, run } = require("./shared-motion.cjs");

// Windows are inclusive 48 Hz ticks. Always keep the original action
// cadence. Extra exposures are evaluated in the scene, never cross-faded.
const shots = {
  sukuna:  { scene: "shrine",       replace: [62, 141], extra: [[62, 141]], limits: [16, 38, 177] },
  // Use the donor's dictionary on both sides of the dragon kick. Even
  // held frames in the kick must keep their exact packet offsets.
  guy:     { scene: "eighth-gate",  preserve: [120, 149], extra: [[39, 108], [151, 171]], limits: [17, 40, 183] },
  luffy:   { scene: "dawn",         extra: [[18, 64], [87, 145], [161, 215]] },
  naruto:  { scene: "vortex",       extra: [[31, 124]], limits: [21, 51, 237] },
  tanjiro: { scene: "embers",       extra: [[27, 48], [67, 158]] },
  saitama: { scene: "impact",       extra: [[29, 59], [85, 205]], limits: [16, 38, 180] },
  light:   { scene: "verdict",      extra: [[11, 111]] },
  zilean:  { scene: "hourglass",    extra: [[36, 74], [87, 93]], limits: [25, 62, 286] },
};

function original(saved, key) {
  const stem = "motion" + key;
  const values = require("./motion-pages.cjs").ungroup(saved.films.get(key), stem);
  const [format, size, ...counts] = values.get(stem).split(" ");
  assert.equal(format, "M2", "shot repair needs a shared M2 film");
  const width = Number(size), height = width * 9 / 16;
  const packets = counts.map((count, i) => Number(count) ? Buffer.from(
    Array.from({ length: Number(count) }, (_, j) => values.get(stem + "_" + i + "_" + (j + 1))).join(""),
    "base64") : null);
  const book = z.zstdDecompressSync(packets[0]);
  const [header, ...parts] = saved.textures.get("portrait" + key);
  const [w, h] = header.split(" ").map(Number);
  assert.equal(w, 1024, "the rig expects a 1024-pixel portrait");
  const { createCanvas, ImageData } = require("@napi-rs/canvas");
  function image(w, h, bytes) {
    const c = createCanvas(w, h);
    c.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(bytes), w, h), 0, 0);
    return c;
  }
  return {
    width, packets, book,
    portrait: image(w, h, z.zstdDecompressSync(Buffer.from(parts.join(""), "base64"))),
    picture(t) {
      const tick = Math.max(0, Math.min(Math.round(48 * t), counts.length - 2));
      return image(width, height, decode(width, book, [tick], i => z.zstdDecompressSync(packets[i] || packets[i - 1])));
    },
  };
}

function exposures(key, packets) {
  const track = tracks[key], { replace, preserve, extra } = shots[key];
  const ticks = [];
  for (let i = 0; i < track.ticks; i++) {
    if (replace && (i < replace[0] || i > replace[1])) continue;
    if (preserve && i >= preserve[0] && i <= preserve[1]) continue;
    if (packets[i + 1] || keep(track, i) || extra.some(([a, b]) => i >= a && i <= b)) ticks.push(i);
  }
  return ticks;
}

async function render(key, source, ticks, raw) {
  const { canvas, ctx } = require("./cinematics/stage.cjs");
  const scene = require("./cinematics/" + shots[key].scene + ".cjs");
  assert.equal(scene.ticks, tracks[key].ticks);
  const draw = await scene.build(source);
  const c = canvas(), g = ctx(c);
  const scaled = canvas(source.width, source.width * 9 / 16), p = ctx(scaled);
  g.lineJoin = "round";
  g.imageSmoothingQuality = p.imageSmoothingQuality = "high";
  const fd = fs.openSync(raw, "wx");
  try {
    for (const tick of ticks) {
      g.save();
      draw(g, tick / 48);
      g.restore();
      p.drawImage(c, 0, 0, scaled.width, scaled.height);
      fs.writeSync(fd, p.getImageData(0, 0, scaled.width, scaled.height).data);
    }
  } finally {
    fs.closeSync(fd);
  }
}

function encode(key, source, ticks, raw, bin, palette) {
  const partial = shots[key].replace || shots[key].preserve;
  const limits = shots[key].limits || [18, 42, 198];
  const args = [raw, bin, ticks.length, source.width, ...limits];
  if (partial) {
    fs.writeFileSync(palette, source.book);
    args.push(palette);
  }
  run(process.env.MOTION_PACK || (process.platform === "win32" ? "tools/compact-pack.exe" : "tools/compact-pack"),
    args.map(String));
  const data = assemble(key, source.width, ticks, fs.readFileSync(bin), partial && source);
  const parts = sharedValues(key, data);
  verify(parts);
  assert.equal(parts.size, 0);
  return data;
}

const digest = data => createHash("sha256").update(data).digest("hex");

function validateKeys(keys) {
  assert(keys.length > 0 && keys.length === new Set(keys).size, "expected distinct shot names");
  for (const key of keys) assert(Object.hasOwn(shots, key), "unexpected profile " + key);
}

// An explicit build is the only way to replace recovered films. Do not let
// stale drafts from a different place override the new owner's portraits.
function applyRetakes(saved, file, dir, keys = Object.keys(shots)) {
  assert(saved && dir, "retakes require an original personal place and a retake directory");
  validateKeys(keys);
  const source = digest(fs.readFileSync(file));
  const films = new Map(), cards = new Map();
  for (const key of keys) {
    const meta = JSON.parse(fs.readFileSync(path.join(dir, key + ".json"), "utf8"));
    assert.equal(meta.source, source, "different donor for " + key);
    const bytes = fs.readFileSync(path.join(dir, key + ".m2"));
    assert.equal(meta.film, digest(bytes), "incomplete shot " + key);
    const values = sharedValues(key, bytes);
    const check = new Map(values);
    verify(check);
    assert.equal(check.size, 0);
    films.set(key, values);
    if (meta.card) {
      const raw = fs.readFileSync(path.join(dir, key + ".card"));
      assert.equal(meta.card, digest(raw), "incomplete illustration " + key);
      cards.set(key, raw);
    }
  }
  if (cards.size) require("./illustrated-cards.cjs").install(saved, cards);
  for (const [key, values] of films) saved.films.set(key, values);
}

async function main(file, dir, ...keys) {
  assert(file && dir, "expected previous.rbxl output-directory [profiles...]");
  if (!keys.length) keys = Object.keys(shots);
  validateKeys(keys);
  const source = digest(fs.readFileSync(file));
  const saved = require("./place-media.cjs").recover(file, Object.keys(tracks));
  fs.mkdirSync(dir, { recursive: true });
  const work = fs.mkdtempSync(path.join(dir, "render-"));
  const [raw, bin, palette] = ["shot.rgba", "shot.bin", "palette"].map(f => path.join(work, f));
  try {
    for (const key of keys) {
      const input = original(saved, key), ticks = exposures(key, input.packets);
      console.error("Rendering", key, ticks.length, "exposures");
      await render(key, input, ticks, raw);
      const data = encode(key, input, ticks, raw, bin, palette);
      fs.writeFileSync(path.join(dir, key + ".m2"), data);
      fs.writeFileSync(path.join(dir, key + ".json"), JSON.stringify({source, film: digest(data)}) + "\n");
      console.error(key, data.length, "bytes");
      fs.unlinkSync(raw);
    }
  } finally {
    for (const name of [raw, bin, palette]) if (fs.existsSync(name)) fs.unlinkSync(name);
    fs.rmdirSync(work);
  }
}

if (require.main === module) main(...process.argv.slice(2)).catch(e => { console.error(e); process.exitCode = 1; });
module.exports = { applyRetakes, exposures, shots };

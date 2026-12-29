// Package optional motion tracks. Only scripts/cutins.cjs
// adds these files to a personal Rojo tree. No video or sound goes into Git.
const fs = require("node:fs");
const path = require("node:path");
const z = require("node:zlib");
const assert = require("node:assert/strict");

const dictionary = 8192 * 128 + 24576 * 32 + 32767 * 16;
// Each track uses a 48 Hz clock. Only high-motion windows keep both
// pictures in each pair on desktop. The phone track always runs at 24 Hz.
const tracks = {
  gojo: { width: 1024, ticks: 288, bursts: [[80, 108], [194, 236]] },
  jinwoo: { width: 896, ticks: 216, bursts: [[76, 86], [112, 152]] },
};
const pack = data => z.zstdCompressSync(data, { params: { [z.constants.ZSTD_c_compressionLevel]: 12 } });
const segment = (stem, frame, part) => stem + "_" + frame + "_" + part;

function keep(track, tick) {
  return tick >= track.ticks || tick % 2 === 0 || track.bursts.some(([a, b]) => a <= tick && tick <= b);
}

function bundle(root, portraits) {
  const project = path.join(root, "default.project.json");
  const dir = path.join(root, "assets/motion");
  let used = false;
  for (const [key, track] of Object.entries(tracks)) {
    const src = path.join("assets/collab/private", key + "-motion.bin");
    if (!fs.existsSync(src)) continue;
    assert(portraits[key], "missing original portrait for " + key);
    if (!used) fs.mkdirSync(dir);
    encode(dir, "motion" + key, track, fs.readFileSync(src));
    used = true;
  }
  if (!used) return;
  const spec = JSON.parse(fs.readFileSync(project));
  spec.tree.ReplicatedStorage.ChaosMotion = { $path: "assets/motion" };
  fs.writeFileSync(project, JSON.stringify(spec, null, 2) + "\n");
}

function encode(dir, stem, track, input) {
  const ticks = track.ticks, phoneFrames = ticks / 2;
  const manifest = ["M1"];
  function write(key, value) {
    fs.writeFileSync(path.join(dir, key + ".txt"), value);
  }
  function save(index, bytes) {
    const encoded = pack(bytes).toString("base64");
    const count = Math.ceil(encoded.length / 120000);
    for (let i = 0; i < count; i++)
      write(segment(stem, index, i + 1), encoded.slice(i * 120000, (i + 1) * 120000));
    manifest.push(count);
  }
  save(0, input.subarray(0, dictionary));
  let offset = dictionary;
  for (let i = 0; i < ticks + phoneFrames; i++) {
    const length = input.readUInt32LE(offset);
    offset += 4;
    if (keep(track, i)) save(i + 1, input.subarray(offset, offset + length));
    else manifest.push(0);
    offset += length;
  }
  assert.equal(offset, input.length, "unexpected frame count for " + stem);
  write(stem, manifest.join(" "));
}

// Validate the actual model's chunks, not just the original offline data.
// Consume each value once so orphaned or duplicate assets fail verification.
function verify(values) {
  for (const [key, track] of Object.entries(tracks)) {
    const stem = "motion" + key;
    if (values.has(stem)) verifyTrack(values, stem, track);
  }
}

function verifyTrack(values, stem, track) {
  const { width, ticks } = track, phoneFrames = ticks / 2;
  const pixels = width * (width * 9 / 16) * 4;
  const sizes = values.get(stem).split(" ");
  values.delete(stem);
  assert.equal(sizes.shift(), "M1");
  assert.equal(sizes.length, ticks + phoneFrames + 1);
  let frames = 0;
  for (const [index, size] of sizes.entries()) {
    const n = Number(size);
    assert(Number.isInteger(n) && n >= 0 && n <= 40);
    assert.equal(n !== 0, index === 0 || keep(track, index - 1));
    if (!n) continue;
    const chunks = [];
    for (let i = 1; i <= n; i++) {
      const key = segment(stem, index, i);
      const text = values.get(key);
      assert(text && text.length <= 120000, key);
      chunks.push(text);
      values.delete(key);
    }
    const data = z.zstdDecompressSync(Buffer.from(chunks.join(""), "base64"));
    if (!index) {
      assert.equal(data.length, dictionary);
      continue;
    }
    let length = 0, i = 0;
    while (i < data.length) {
      const id = data.readUInt16LE(i);
      i += id === 65535 ? 18 : 2;
      length += id < 8192 ? 128 : id < 32768 ? 32 : 16;
    }
    assert.equal(i, data.length);
    assert.equal(length, index > ticks ? pixels / 4 : pixels);
    frames++;
  }
  console.log("PASS motion", stem, frames - phoneFrames, "full frames,", phoneFrames, "mobile frames");
}
module.exports = { bundle, verify };

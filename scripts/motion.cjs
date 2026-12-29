// Package a private, pre-rendered six-second shot. Only scripts/cutins.cjs
// adds these files to a personal Rojo tree. No video or sound goes into Git.
const fs = require("node:fs");
const path = require("node:path");
const z = require("node:zlib");
const assert = require("node:assert/strict");

const dictionary = 8192 * 128 + 24576 * 32 + 32767 * 16;
const pixels = 1024 * 576 * 4;
const ticks = 288;
const phoneFrames = ticks / 2;
const pack = data => z.zstdCompressSync(data, { params: { [z.constants.ZSTD_c_compressionLevel]: 12 } });
const stem = "motiongojo";
const segment = (frame, part) => stem + "_" + frame + "_" + part;

// Even ticks give a 24 fps baseline. Follow the captured 48 fps through the
// eyelids, camera cuts, fracture and fastest part of the ballistic glass arc.
function keep(tick) {
  return tick >= ticks || tick % 2 === 0 || (tick >= 80 && tick <= 108) || (tick >= 194 && tick <= 236);
}

function bundle(source, root) {
  const input = fs.readFileSync(source);
  const project = path.join(root, "default.project.json");
  const dir = path.join(root, "assets/motion");
  fs.mkdirSync(dir);
  const manifest = ["M1"];
  function write(key, value) {
    fs.writeFileSync(path.join(dir, key + ".txt"), value);
  }
  function save(index, bytes) {
    const encoded = pack(bytes).toString("base64");
    const count = Math.ceil(encoded.length / 120000);
    for (let i = 0; i < count; i++)
      write(segment(index, i + 1), encoded.slice(i * 120000, (i + 1) * 120000));
    manifest.push(count);
  }
  save(0, input.subarray(0, dictionary));
  let offset = dictionary;
  for (let i = 0; i < ticks + phoneFrames; i++) {
    const length = input.readUInt32LE(offset);
    offset += 4;
    if (keep(i)) save(i + 1, input.subarray(offset, offset + length));
    else manifest.push(0);
    offset += length;
  }
  assert.equal(offset, input.length, "expected 288 full frames plus 144 phone frames");
  write(stem, manifest.join(" "));
  const spec = JSON.parse(fs.readFileSync(project));
  spec.tree.ReplicatedStorage.ChaosMotion = { $path: "assets/motion" };
  fs.writeFileSync(project, JSON.stringify(spec, null, 2) + "\n");
}

// Validate the actual model's chunks, not just the original offline data.
// Consume each value once so orphaned or duplicate assets fail verification.
function verify(values) {
  const sizes = values.get(stem).split(" ");
  values.delete(stem);
  assert.equal(sizes.shift(), "M1");
  assert.equal(sizes.length, ticks + phoneFrames + 1);
  let frames = 0;
  for (const [index, size] of sizes.entries()) {
    const n = Number(size);
    assert(Number.isInteger(n) && n >= 0 && n <= 40);
    assert.equal(n !== 0, index === 0 || keep(index - 1));
    if (!n) continue;
    const chunks = [];
    for (let i = 1; i <= n; i++) {
      const key = segment(index, i);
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
  console.log("PASS motion", frames - phoneFrames, "full frames,", phoneFrames, "mobile frames");
}
module.exports = { bundle, verify };

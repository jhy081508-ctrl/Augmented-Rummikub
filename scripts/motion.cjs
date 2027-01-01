// Package optional motion tracks. Only scripts/cutins.cjs
// adds these files to a personal Rojo tree. No video or sound goes into Git.
const fs = require("node:fs");
const path = require("node:path");
const z = require("node:zlib");
const assert = require("node:assert/strict");

const dictionary = 8192 * 128 + 24576 * 32 + 32767 * 16;
// Each track uses a 48 Hz clock. M2 keeps extra pictures in high-motion
// windows for desktop and fast phones. M1 has a separate 24 Hz mobile copy.
const tracks = {
  luffy: { width: 1024, ticks: 264, bursts: [[96, 143], [176, 217]] },
  naruto: { width: 1024, ticks: 216, bursts: [[63, 103], [124, 161]] },
  light: { width: 1024, ticks: 264, bursts: [[52, 71], [143, 192]] },
  saitama: { width: 1024, ticks: 252, bursts: [[146, 204]] },
  tanjiro: { width: 1024, ticks: 234, bursts: [[48, 64], [97, 157]] },
  zilean: { width: 1024, ticks: 240, bursts: [[94, 151]] },
  guy: { width: 1024, ticks: 228, bursts: [[64, 99], [109, 162]] },
  sukuna: { width: 1024, ticks: 240, bursts: [[24, 39], [55, 78], [86, 102], [109, 157]] },
  gojo: { width: 1024, ticks: 288, bursts: [[80, 108], [194, 236]] },
  jinwoo: { width: 896, ticks: 216, bursts: [[76, 86], [112, 152]] },
};
const pack = data => z.zstdCompressSync(data, { params: { [z.constants.ZSTD_c_compressionLevel]: 12 } });
const segment = (stem, frame, part) => stem + "_" + frame + "_" + part;

function keep(track, tick) {
  return tick >= track.ticks || tick % 2 === 0 || track.bursts.some(([a, b]) => a <= tick && tick <= b);
}

// Load one self-contained shared track. Frame zero is the strip palette.
// Unstored odd ticks intentionally hold the previous picture.
function sharedValues(key, input) {
  const track = tracks[key], stem = "motion" + key;
  const data = Buffer.isBuffer(input) ? input : fs.readFileSync(input);
  const end = data.indexOf(10);
  assert(end > 0 && end < 8192, "bad shared film header");
  const header = JSON.parse(data.toString("utf8", 0, end));
  const { width, sizes } = header;
  assert.equal(header.key, key);
  assert(Number.isInteger(width) && width >= 320 && width <= track.width && width % 64 === 0);
  assert.equal(sizes.length, 1 + track.ticks);
  const manifest = ["M2", width];
  const values = new Map();
  let offset = end + 1;
  for (const [index, length] of sizes.entries()) {
    assert(Number.isInteger(length) && length >= 0 && offset + length <= data.length);
    assert(length > 0 || (index > 0 && index % 2 === 0));
    const b64 = data.toString("base64", offset, offset + length);
    offset += length;
    const count = Math.ceil(b64.length / 120000);
    assert(count <= 40);
    manifest.push(count);
    for (let i = 0; i < count; i++)
      values.set(segment(stem, index, i + 1), b64.slice(i * 120000, (i + 1) * 120000));
  }
  assert.equal(offset, data.length);
  values.set(stem, manifest.join(" "));
  return values;
}

function bundle(root, portraits, compact, restored, paged = false, lean = false) {
  const project = path.join(root, "default.project.json");
  const dir = path.join(root, "assets/motion");
  let used = false;
  for (const [key, track] of Object.entries(tracks)) {
    const src = path.join("assets/collab/private", key + "-motion.bin");
    const archived = path.join("assets/collab/private/packed", "motion" + key + ".txt");
    // Local saved M2s take precedence over the pre-portrait M1 archive.
    // A fresh compact render always bypasses this cache.
    const saved = path.join("assets/collab/private/shared", key + ".m2");
    if (!restored && !compact && !fs.existsSync(saved) && !fs.existsSync(src) && !fs.existsSync(archived)) continue;
    assert(portraits[key], "missing original portrait for " + key);
    if (!used) fs.mkdirSync(dir);
    if (restored || compact || fs.existsSync(saved)) {
      // A complete donor takes precedence over all local, possibly older, tracks.
      const segments = restored ? restored.get(key) : sharedValues(key, compact ? compact(key) : saved);
      const pages = require("./motion-pages.cjs");
      const output = lean ? pages.leanTrack(segments, "motion" + key)
        : paged ? pages.group(segments, "motion" + key) : segments;
      for (const [name, text] of output)
        fs.writeFileSync(path.join(dir, name + ".txt"), text);
    } else if (fs.existsSync(src)) encode(dir, "motion" + key, track, fs.readFileSync(src));
    else copyTrack(dir, archived, track);
    used = true;
  }
  if (!used) return;
  const spec = JSON.parse(fs.readFileSync(project));
  spec.tree.ReplicatedStorage.ChaosMotion = { $path: "assets/motion" };
  fs.writeFileSync(project, JSON.stringify(spec, null, 2) + "\n");
}

// Reuse recovered M1 clips byte-for-byte if the uncompressed master is
// unavailable. Copy only the segments named by this track's manifest.
function copyTrack(dir, archived, track) {
  const stem = path.basename(archived, ".txt");
  const [format, ...parts] = fs.readFileSync(archived, "utf8").trim().split(" ");
  assert.equal(format, "M1");
  assert.equal(parts.length, 1 + track.ticks * 3 / 2, "wrong duration for " + stem);
  for (const [frame, count] of parts.entries()) {
    const n = Number(count);
    assert(Number.isInteger(n) && n >= 0 && n <= 40);
    assert.equal(n > 0, frame === 0 || keep(track, frame - 1));
    for (let i = 1; i <= n; i++) {
      const name = segment(stem, frame, i) + ".txt";
      fs.copyFileSync(path.join(path.dirname(archived), name), path.join(dir, name));
    }
  }
  fs.copyFileSync(archived, path.join(dir, path.basename(archived)));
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
function verify(values, log = console.log) {
  for (const [key, track] of Object.entries(tracks)) {
    const stem = "motion" + key;
    if (values.has(stem)) verifyTrack(values, stem, track, log);
  }
}

function verifyExposure(data, pixels) {
  let length = 0, i = 0;
  while (i < data.length) {
    const id = data.readUInt16LE(i);
    i += id === 65535 ? 18 : 2;
    length += id < 8192 ? 128 : id < 32768 ? 32 : 16;
  }
  assert.equal(i, data.length);
  assert.equal(length, pixels);
}

function verifyTrack(values, stem, track, log) {
  const { ticks } = track;
  if (/^M[34] /.test(values.get(stem))) {
    // Validate directly against page slices. Don't recompress an entire
    // production film just to verify it or restore it on another machine.
    const { width, frames, sizes } = require("./motion-pages.cjs").timeline(values, stem);
    assert(width <= track.width && sizes.length === ticks + 1, "wrong film dimensions or duration");
    let count = 0;
    for (const [frame, n] of sizes.entries()) {
      if (frame && n) {
        verifyExposure(frames[frame], width * width * 9 / 4);
        count++;
      }
      for (let i = 1; i <= n; i++) assert(values.delete(segment(stem, frame, i)));
    }
    values.delete(stem);
    log("PASS motion", stem, width, "px,", count, "paged frames");
    return;
  }
  const sizes = values.get(stem).split(" ");
  values.delete(stem);
  const format = sizes.shift();
  assert(format === "M1" || format === "M2");
  const shared = format === "M2";
  const width = shared ? Number(sizes.shift()) : track.width;
  assert(Number.isInteger(width) && width >= 320 && width <= track.width && width % 64 === 0);
  const pixels = width * (width * 9 / 16) * 4;
  const phoneFrames = shared ? 0 : ticks / 2;
  assert.equal(sizes.length, ticks + phoneFrames + 1);
  let frames = 0;
  for (const [index, size] of sizes.entries()) {
    const n = Number(size);
    assert(Number.isInteger(n) && n >= 0 && n <= 40);
    if (shared) assert(n > 0 || (index > 0 && index % 2 === 0));
    else assert.equal(n !== 0, index === 0 || keep(track, index - 1));
    if (!n) continue;
    const chunks = [];
    for (let i = 1; i <= n; i++) {
      const key = segment(stem, index, i);
      const text = values.get(key);
      assert(text && text.length <= 120000 && /^[A-Za-z0-9+/]+={0,2}$/.test(text), key);
      chunks.push(text);
      values.delete(key);
    }
    // The largest literal span uses 18 encoded bytes for 16 output bytes.
    const maxOutputLength = index === 0 ? dictionary : pixels * 18 / 16;
    const data = z.zstdDecompressSync(Buffer.from(chunks.join(""), "base64"), { maxOutputLength });
    if (!index) {
      assert.equal(data.length, dictionary);
      continue;
    }
    verifyExposure(data, index > ticks ? pixels / 4 : pixels);
    frames++;
  }
  if (shared) log("PASS motion", stem, width, "px,", frames, "shared frames");
  else log("PASS motion", stem, frames - phoneFrames, "full frames,", phoneFrames, "mobile frames");
}
module.exports = { bundle, verify, tracks, dictionary, keep, pack, sharedValues };

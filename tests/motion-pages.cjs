// Private plates and videos are not required for these packing checks.
const assert = require("node:assert/strict");
const test = require("node:test");
const { group, leanTrack, ungroup, split, join, pack, timeline, MAX_FRAMES, LEAN_FRAMES } = require("../scripts/motion-pages.cjs");
const { verify, tracks, dictionary } = require("../scripts/motion.cjs");

function fixture() {
  const stem = "motionguy";
  const parts = new Map();
  const colors = Buffer.alloc(dictionary);
  colors.writeUInt32LE(0x72727272, 0);
  colors.writeUInt32LE(0x654321, 128);
  // A literal may contain any sequence of dictionary indices or escape codes.
  const literal = Buffer.alloc(8 * 18, 0xff);
  // Replace a palette span with eight 16-byte literal spans.
  const frame = Buffer.concat([literal, Buffer.alloc(2 * (320 * 180 / 32 - 1))]);
  const code = pack(frame, 3);
  const sizes = [split(parts, stem + "_0", pack(colors, 3))];
  for (let i = 1; i <= tracks.guy.ticks; i++)
    sizes.push(i % 4 === 2 ? 0 : split(parts, stem + "_" + i, code));
  parts.set(stem, ["M2", 320, ...sizes].join(" "));
  return { stem, parts };
}

test("lossless page conversion preserves literals, live palette ranges, holds and packet count", () => {
  const { stem, parts } = fixture();
  const grouped = group(parts, stem);
  assert.match(grouped.get(stem), /^M3 320 /);
  assert.equal(group(grouped, stem), grouped);
  assert(grouped.size < parts.size / 2);
  const before = timeline(parts, stem);
  const after = timeline(grouped, stem);
  assert(before.frames[0].subarray(0, 128).equals(after.frames[0].subarray(0, 128)));
  assert.equal(after.frames[0].readUInt32LE(128), 0);
  assert.deepEqual(after.frames.slice(1), before.frames.slice(1));
  assert.deepEqual(timeline(ungroup(grouped, stem), stem).frames, after.frames);
  let n = 0;
  for (const count of after.sizes.slice(1)) {
    if (!count) continue;
    n = count > 0 ? 1 : n + 1;
    assert(n <= MAX_FRAMES);
  }
  verify(grouped, () => {});
  assert.equal(grouped.size, 0);
});

test("invalid page index, missing payload, bad hold and bad offsets fail closed", () => {
  const { stem, parts } = fixture();
  const grouped = group(parts, stem);
  const header = grouped.get(stem).split(" ");
  for (const value of ["0", "-1", "41", "bad"]) {
    const next = [...header];
    next[3] = value;
    assert.throws(() => timeline(new Map(grouped).set(stem, next.join(" ")), stem));
  }
  const missing = new Map(grouped);
  missing.delete(stem + "_1_1");
  assert.throws(() => timeline(missing, stem));
  const packet = require("node:zlib").zstdDecompressSync(join(grouped, stem + "_1", 1));
  packet.writeUInt32LE(packet.length + 1, 4);
  split(grouped, stem + "_1", pack(packet, 1));
  assert.throws(() => timeline(grouped, stem));
});

test("M4 keeps literal pixels and seek positions including held frames", () => {
  const { stem, parts } = fixture();
  const before = timeline(parts, stem);
  const compact = leanTrack(parts, stem);
  assert.match(compact.get(stem), /^M4 320 /);
  assert.equal(leanTrack(compact, stem), compact);
  const result = timeline(compact, stem);
  assert.deepEqual(result.frames, before.frames);
  assert.deepEqual(timeline(ungroup(compact, stem), stem).frames, before.frames);
  let count = 0;
  for (const n of result.sizes.slice(1)) {
    if (n) count = n > 0 ? 1 : count + 1;
    assert(count <= LEAN_FRAMES);
  }
  const invalid = new Map(compact);
  const key = stem + "_1";
  const page = require("node:zlib").zstdDecompressSync(join(invalid, key, 1));
  page.writeUInt32LE(page.length, 4);
  split(invalid, key, pack(page, 1));
  assert.throws(() => timeline(invalid, stem));
  verify(compact, () => {});
  assert.equal(compact.size, 0);
});

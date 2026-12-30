// No recordings, personal drawings or native encoder needed.
const assert = require("node:assert/strict");
const test = require("node:test");
const z = require("node:zlib");
const { dictionary, pack, sharedValues, tracks, verify } = require("../scripts/motion.cjs");
const { assemble, decode } = require("../scripts/shared-motion.cjs");
const { exposures, shots } = require("../scripts/retake-motion.cjs");
const { sourceRect } = require("../scripts/source-panel.cjs");

test("the gallery and the rig see just the central panel of a phone capture", () => {
  const width = 1170, height = 2532, data = Buffer.alloc(width * height * 4);
  const panel = { width, height, data };
  data.fill(255, 827 * width * 4, 1705 * width * 4);
  data.fill(255, 2490 * width * 4, 2500 * width * 4); // system gesture bar
  assert.deepEqual(sourceRect(panel), [0, 827, width, 878]);
  data.fill(255, 826 * width * 4, 827 * width * 4);
  assert.deepEqual(sourceRect(panel), [0, 0, width, height]);
  assert.deepEqual(sourceRect({ width: 1024, height: 576 }), [0, 0, 1024, 576]);
});

test("preserve the source cadence and render actual intermediate exposures", () => {
  for (const [key, shot] of Object.entries(shots)) {
    const { ticks } = tracks[key];
    const [start, end] = shot.replace || [0, ticks - 1];
    const input = Array(ticks + 1).fill(null);
    for (let t = 0; t < ticks; t += 7) input[t + 1] = true;
    const selected = exposures(key, input);
    for (let t = 0; t < ticks; t++) {
      if (t < start || t > end) assert(!selected.includes(t));
      else if (input[t + 1] || t % 2 === 0 || shot.extra.some(([a, b]) => t >= a && t <= b))
        assert(selected.includes(t), key + " dropped tick " + t);
    }
    assert.deepEqual(selected, [...new Set(selected)].sort((a, b) => a - b));
  }
});

test("a partial take retains the dictionary, frame offsets and untouched packets", () => {
  const width = 320, key = "sukuna", tick = 63;
  const book = Buffer.alloc(dictionary);
  book.fill(255, 128, 256);
  const frame = Buffer.alloc(width * 180 / 32 * 2);
  const still = pack(frame), packets = [pack(book)];
  for (let i = 0; i < tracks[key].ticks; i++) packets.push(i % 2 ? null : still);
  const donor = { width, book, packets };
  const replacement = Buffer.from(frame);
  replacement.writeUInt16LE(1, 0);
  const length = Buffer.alloc(4);
  length.writeUInt32LE(replacement.length);
  const encoded = Buffer.concat([book, length, replacement]);
  const film = assemble(key, width, [tick], encoded, donor);
  const parts = sharedValues(key, film);
  const packet = i => Buffer.from(parts.get("motionsukuna_" + i + "_1"), "base64");
  assert(packet(0).equals(packets[0]));
  for (const i of [1, tick, tick + 2, 239]) assert(packet(i).equals(still));
  assert(!parts.has("motionsukuna_62_1"));
  assert.equal(packets[tick + 1], null);
  const pixels = decode(width, book, [tick], i => z.zstdDecompressSync(packet(i)));
  assert(pixels.subarray(0,128).equals(Buffer.alloc(128,255)));
  assert.equal(pixels[128], 0);
  verify(parts, () => {});
  assert.equal(parts.size, 0);
  encoded[0] ^= 1;
  assert.throws(() => assemble(key, width, [tick], encoded, donor), /palette changed/);
});

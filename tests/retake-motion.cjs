// No recordings, personal drawings or native encoder needed.
const assert = require("node:assert/strict");
const test = require("node:test");
const z = require("node:zlib");
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const { createHash } = require("node:crypto");
const { dictionary, pack, sharedValues, tracks, verify } = require("../scripts/motion.cjs");
const { assemble, decode } = require("../scripts/shared-motion.cjs");
const { applyRetakes, exposures, shots } = require("../scripts/retake-motion.cjs");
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
      if (t < start || t > end || (shot.preserve && t >= shot.preserve[0] && t <= shot.preserve[1]))
        assert(!selected.includes(t));
      else if (input[t + 1] || t % 2 === 0 || shot.extra.some(([a, b]) => t >= a && t <= b))
        assert(selected.includes(t), key + " dropped tick " + t);
    }
    assert.deepEqual(selected, [...new Set(selected)].sort((a, b) => a - b));
  }
});

test("keep every source packet for the kick and cover the three new impact windows", () => {
  const full = key => exposures(key, Array(tracks[key].ticks + 1).fill(true));
  const gate = full("guy");
  assert.deepEqual(gate.slice(118, 122), [118, 119, 150, 151]);
  assert.equal(gate.length, tracks.guy.ticks - 30);
  for (const [key, start, end] of [["saitama", 184, 205], ["luffy", 189, 211], ["tanjiro", 116, 158]]) {
    const planned = exposures(key, []);
    for (let i = start; i <= end; i++) assert(planned.includes(i), key + " missing impact tick " + i);
  }
});

test("reject invalid or duplicate retakes before reading from disk", () => {
  for (const names of [[], ["saitama", "saitama"], ["luffy", "../tanjiro"], [""], ["constructor"]]) {
    assert.throws(() => applyRetakes({}, "missing.rbxl", "unused", names), /distinct shot names|unexpected profile/);
  }
});

test("only install requested cuts and validate the entire selection before replacing anything", t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "rummy-shots-"));
  const files = ["source", "guy.m2", "guy.json", "luffy.json"].map(name => path.join(dir, name));
  t.after(() => {
    for (const file of files) if (fs.existsSync(file)) fs.unlinkSync(file);
    fs.rmdirSync(dir);
  });
  const sha = data => createHash("sha256").update(data).digest("hex");
  const width = 320, book = Buffer.alloc(dictionary);
  const packet = pack(Buffer.alloc(width * 180 / 32 * 2));
  const packets = [pack(book), ...Array(tracks.guy.ticks).fill(packet)];
  const film = assemble("guy", width, [], book, {width, book, packets});
  const [source, clip, meta, stale] = files;
  fs.writeFileSync(source, "original");
  fs.writeFileSync(clip, film);
  fs.writeFileSync(meta, JSON.stringify({source: sha("original"), film: sha(film)}));
  fs.writeFileSync(stale, JSON.stringify({source: sha("different")}));
  const saved = {films: new Map([["guy", "original"], ["luffy", "keep"]])};
  assert.throws(() => applyRetakes(saved, source, dir, ["guy", "luffy"]), /different donor/);
  assert.equal(saved.films.get("guy"), "original");
  applyRetakes(saved, source, dir, ["guy"]);
  assert.deepEqual(saved.films.get("guy"), sharedValues("guy", film));
  assert.equal(saved.films.get("luffy"), "keep");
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

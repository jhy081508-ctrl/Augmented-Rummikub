// Offline stills for --motion-check --dump. Read an exposure from the actual
// M2/M3 pages. No additional image or frame is stored in the Roblox build.
"use strict";
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const { timeline } = require("./motion-pages.cjs");

// Mirror the horizontal RGBA spans consumed by Activation/Motion.luau.
function pixels(raw, book, width) {
  const out = Buffer.alloc(width * width * 9 / 4);
  let cursor = 0, offset = 0;
  while (cursor < raw.length) {
    const id = raw.readUInt16LE(cursor);
    cursor += 2;
    const size = id < 8192 ? 128 : id < 32768 ? 32 : 16;
    assert(offset + size <= out.length);
    if (id === 65535) {
      assert.equal(raw.copy(out, offset, cursor, cursor + size), size);
      cursor += size;
    } else {
      const from = id * size + (id < 8192 ? 0 : id < 32768 ? 786432 : 1310720);
      assert.equal(book.copy(out, offset, from, from + size), size);
    }
    offset += size;
  }
  assert.equal(offset, out.length);
  return out;
}

module.exports = function exposure(dir, name, frame) {
  assert(/^[a-z]+$/.test(name));
  const stem = "motion" + name;
  const parts = { get(key) { return fs.readFileSync(path.join(dir, key + ".txt"), "utf8"); } };
  const { frames, width } = timeline(parts, stem);
  assert(frame > 0 && frame < frames.length);
  while (frame > 1 && !frames[frame]) frame--;
  const rgba = pixels(frames[frame], frames[0], width);
  return { width, height: width * 9 / 16, rgba };
};

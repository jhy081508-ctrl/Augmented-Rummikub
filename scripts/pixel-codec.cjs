// Lossless prefilter for RGBA sheets and film strip books. The corresponding
// Luau decoder works in place. No colour quantization, resampling or image I/O.
"use strict";
const assert = require("node:assert/strict");
const z = require("node:zlib");

function encode(raw, stride) {
  assert(raw.length % 4 === 0 && stride >= 0 && stride % 4 === 0 && stride <= raw.length);
  const coded = Buffer.allocUnsafe(raw.length);
  let last = 0;
  for (let i = 0; i < raw.length; i += 4) {
    const up = stride && i >= stride ? raw.readUInt32LE(i - stride) : 0;
    const current = (raw.readUInt32LE(i) - up) >>> 0;
    const delta = (current - last) >>> 0;
    // The low two channels predict the next two. Keep carries, including
    // into alpha, so the inverse is one integer operation on a packed word.
    coded.writeUInt32LE((delta - (delta & 65535) * 256) >>> 0, i);
    last = current;
  }
  return coded;
}

function restore(coded, stride) {
  assert(coded.length % 4 === 0 && stride >= 0 && stride % 4 === 0 && stride <= coded.length);
  let sum = 0;
  for (let i = 0; i < coded.length; i += 4) {
    const v = coded.readUInt32LE(i);
    const up = stride && i >= stride ? coded.readUInt32LE(i - stride) : 0;
    sum = (sum + v + ((v * 257) & 65535) * 256) >>> 0;
    coded.writeUInt32LE((sum + up) >>> 0, i);
  }
  return coded;
}

function unpackSheet(bytes, header) {
  const [w, h, , mode] = header.trim().split(" ");
  assert(+w >= 1 && +h >= 1 && +w <= 1024 && +h <= 1024);
  const n = w * h * 4;
  const raw = z.zstdDecompressSync(bytes, { maxOutputLength: n });
  assert.equal(raw.length, n, "wrong atlas length");
  if (!mode) return raw;
  assert(mode === "D1" || mode === "D2", "unknown pixel packing");
  return restore(raw, mode === "D2" ? w * 4 : 0);
}

module.exports = { encode, restore, unpackSheet };

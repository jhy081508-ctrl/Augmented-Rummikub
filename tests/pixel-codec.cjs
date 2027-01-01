// Exercise both texture layouts without the private game art.
const assert = require("node:assert/strict");
const test = require("node:test");
const z = require("node:zlib");
const pixel = require("../scripts/pixel-codec.cjs");
const { leanSheet } = require("../scripts/texture-bank.cjs");
const { join } = require("../scripts/motion-pages.cjs");

test("straight and filtered RGBA agree across scan lines, channel carries and slice boundaries", () => {
  const w = 513, h = 537;
  const original = Buffer.alloc(w * h * 4);
  let p = 0x12345678;
  for (let offset = 0; offset < original.length; offset += 4) {
    p = (Math.imul(p, 1664525) + 1013904223) >>> 0;
    original.writeUInt32LE(offset % 16 ? p : 0xffffffff, offset);
  }
  const raw = z.zstdCompressSync(original);
  assert(pixel.unpackSheet(raw, [w,h,1].join(" ")).equals(original));
  for (const stride of [0, w * 4]) {
    const coded = pixel.encode(original, stride);
    assert(!coded.equals(original));
    const mode = stride ? "D2" : "D1";
    const packed = z.zstdCompressSync(coded);
    assert(pixel.unpackSheet(packed, [w,h,1,mode].join(" ")).equals(original));
    assert(pixel.restore(coded, stride).equals(original));
  }
  assert.throws(() => pixel.restore(Buffer.alloc(7),0));
  assert.throws(() => pixel.unpackSheet(raw, [w,h,1,"D9"].join(" ")));
  assert.throws(() => pixel.unpackSheet(raw, [w-1,h,1].join(" ")));
  const compact = leanSheet("special60", [w,h,1].join(" "), raw);
  const header = compact.get("special60");
  const data = join(compact, "special60", Number(header.split(" ")[2]));
  assert(data.length <= raw.length);
  assert(pixel.unpackSheet(data, header).equals(original));
});

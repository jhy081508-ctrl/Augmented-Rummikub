// Mux full-size opaque WebP frames with no inter-frame dependencies.
const assert = require("node:assert/strict");
const chunk = (tag, payload) => {
  const header = Buffer.alloc(8);
  header.write(tag, 0, "ascii");
  header.writeUInt32LE(payload.length, 4);
  return Buffer.concat([header, payload, Buffer.alloc(payload.length % 2)]);
};
module.exports = function animatedWebp(frames, width, height, millis) {
  const ext = Buffer.alloc(10);
  ext[0] = 2;
  ext.writeUIntLE(width - 1, 4, 3);
  ext.writeUIntLE(height - 1, 7, 3);
  const data = [Buffer.from("WEBP"), chunk("VP8X", ext), chunk("ANIM", Buffer.alloc(6))];
  for (let input of frames) {
    assert.equal(input.toString("ascii", 8, 12), "WEBP");
    const meta = Buffer.alloc(16);
    meta.writeUIntLE(width - 1, 6, 3);
    meta.writeUIntLE(height - 1, 9, 3);
    meta.writeUIntLE(millis, 12, 3);
    meta[15] = 2;
    let image;
    for (let i = 12; i + 8 <= input.length; ) {
      const length = input.readUInt32LE(i + 4);
      const end = i + 8 + length + (length % 2);
      if (["VP8 ", "VP8L"].includes(input.toString("ascii", i, i + 4))) image = input.subarray(i, end);
      i = end;
    }
    assert.ok(image);
    data.push(chunk("ANMF", Buffer.concat([meta, image])));
  }
  return chunk("RIFF", Buffer.concat(data));
};

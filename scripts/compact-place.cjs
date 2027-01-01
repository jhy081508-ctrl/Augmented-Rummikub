// Rojo can store base64 as a very large raw LZ4 block. Transcode only
// large property blocks to Studio's Zstd format, preserving every property,
// reference, script and name. Never touch an existing Studio document.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const z = require("node:zlib");

function lz4(bytes, size) {
  const out = Buffer.allocUnsafe(size);
  let i = 0, pos = 0;
  function length(n) {
    if (n === 15) {
      let extra;
      do {
        assert(i < bytes.length, "short LZ4 length");
        extra = bytes[i++];
        n += extra;
      } while (extra === 255);
    }
    return n;
  }
  while (i < bytes.length) {
    const token = bytes[i++];
    const count = length(token >>> 4);
    assert(i + count <= bytes.length && pos + count <= size, "bad LZ4 literal");
    bytes.copy(out, pos, i, i + count);
    pos += count;
    i += count;
    if (i === bytes.length) break;
    const distance = bytes.readUInt16LE(i);
    i += 2;
    const match = length(token & 15) + 4;
    assert(distance > 0 && distance <= pos && pos + match <= size, "bad LZ4 match");
    // The source may overlap the destination on repeated runs.
    for (let end = pos + match; pos < end; pos++) out[pos] = out[pos - distance];
  }
  assert.equal(pos, size, "short LZ4 block");
  return out;
}

function compactPlace(source, output) {
  const data = fs.readFileSync(source);
  assert.equal(data.toString("ascii", 0, 8), "<roblox!");
  const chunks = [data.subarray(0, 32)];
  let last;
  for (let i = 32; i < data.length;) {
    assert(i + 16 <= data.length);
    const header = data.subarray(i, i + 16);
    const len = header.readUInt32LE(4), rawSize = header.readUInt32LE(8);
    const end = i + 16 + (len || rawSize);
    assert(end <= data.length, "truncated Rojo block");
    last = header.toString("ascii", 0, 4);
    const stored = data.subarray(i + 16, end);
    if (last === "PROP" && rawSize > 32 * 1024 && (!len || stored.readUInt32LE() !== 0xfd2fb528)) {
      const raw = len ? lz4(stored, rawSize) : stored;
      const level = rawSize > 8 * 1024 * 1024 ? 3 : 17;
      const packed = z.zstdCompressSync(raw, { params: { [z.constants.ZSTD_c_compressionLevel]: level } });
      assert(z.zstdDecompressSync(packed).equals(raw), "property mismatch");
      const copy = Buffer.from(header);
      copy.writeUInt32LE(packed.length, 4);
      if (packed.length < stored.length) chunks.push(copy, packed);
      else chunks.push(data.subarray(i, end));
    } else {
      chunks.push(data.subarray(i, end));
    }
    i = end;
  }
  assert.equal(last, "END\0");
  const bytes = chunks.reduce((n, chunk) => n + chunk.length, 0);
  const limit = 100 * 1024 * 1024;
  assert(bytes < limit, "Roblox place exceeds upload limit (" + bytes + " bytes). Reduce shared motion size.");
  fs.writeFileSync(output, Buffer.concat(chunks, bytes), {flag: "wx"});
  console.error("Local place", bytes, "bytes,", limit - bytes, "bytes below the publish limit");
}
module.exports = { compactPlace, lz4 };

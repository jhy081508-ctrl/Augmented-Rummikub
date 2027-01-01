// M3 and M4 group adjacent exposures, not clock ticks. A 0 still holds
// the preceding picture. Seeking needs one page, even after a long pause.
const assert = require("node:assert/strict");
const z = require("node:zlib");
const pixel = require("./pixel-codec.cjs");

const MAX_PAGE = 384 * 1024;
const MAX_FRAMES = 12;
const LEAN_PAGE = 768 * 1024;
const LEAN_FRAMES = 24;
const DICTIONARY = 8192 * 128 + 24576 * 32 + 32767 * 16;
const unpack = (bytes, maxOutputLength) => z.zstdDecompressSync(bytes, { maxOutputLength });
function pack(raw, level) {
  const result = z.zstdCompressSync(raw, {
    params: { [z.constants.ZSTD_c_compressionLevel]: level, [z.constants.ZSTD_c_contentSizeFlag]: 1 },
  });
  assert(unpack(result, raw.length).equals(raw));
  return result;
}
function join(parts, key, n) {
  assert(Number.isInteger(n) && n > 0 && n <= 40, "invalid part count " + key);
  const b64 = [];
  for (let j = 1; j <= n; j++) {
    const s = parts.get(key + "_" + j);
    assert(s && s.length <= 120000 && /^[a-zA-Z0-9+/]+={0,2}$/.test(s), "bad segment " + key);
    b64.push(s);
  }
  return Buffer.from(b64.join(""), "base64");
}
function split(parts, key, bytes) {
  const text = bytes.toString("base64");
  const n = Math.ceil(text.length / 120000);
  assert(n > 0 && n <= 40);
  for (let i = 0; i < n; i++) parts.set(key + "_" + (i + 1), text.slice(i * 120000, (i + 1) * 120000));
  return n;
}

// M4 keeps the 16-bit strip indices together. Each pair in the table gives
// the byte offsets of one frame's indices and its literal RGBA exceptions.
// Runtime reads both regions directly. Only offline tools rejoin them.
function separate(frames) {
  const header = 8 * (frames.length + 1);
  const page = Buffer.allocUnsafe(header + frames.reduce((n, f) => n + f.length, 0));
  const literals = Buffer.allocUnsafe(page.length);
  let at = header, lit = 0;
  frames.forEach((frame, index) => {
    page.writeUInt32LE(at, index * 8);
    page.writeUInt32LE(lit, index * 8 + 4);
    for (let pos = 0; pos < frame.length;) {
      const id = frame.readUInt16LE(pos);
      page.writeUInt16LE(id, at);
      pos += 2;
      at += 2;
      if (id === 65535) {
        assert(pos + 16 <= frame.length);
        lit += frame.copy(literals, lit, pos, pos + 16);
        pos += 16;
      }
    }
  });
  assert.equal(at + lit, page.length);
  page.writeUInt32LE(at, header - 8);
  page.writeUInt32LE(lit, header - 4);
  for (let pos = 4; pos < header; pos += 8) page.writeUInt32LE(at + page.readUInt32LE(pos), pos);
  literals.copy(page, at, 0, lit);
  return page;
}

function rejoin(page, pos) {
  let at = page.readUInt32LE(pos), lit = page.readUInt32LE(pos + 4);
  const end = page.readUInt32LE(pos + 8), limit = page.readUInt32LE(pos + 12);
  assert(at < end && end <= lit && lit <= limit && limit <= page.length && (end - at) % 2 === 0);
  const frame = Buffer.allocUnsafe(end - at + limit - lit);
  let i = 0;
  while (at < end) {
    const id = page.readUInt16LE(at);
    frame.writeUInt16LE(id, i);
    at += 2;
    i += 2;
    if (id === 65535) {
      assert(lit + 16 <= limit, "truncated literal");
      i += page.copy(frame, i, lit, lit + 16);
      lit += 16;
    }
  }
  assert.equal(lit, limit, "orphaned literal");
  return frame;
}

function timeline(parts, stem) {
  const [version, size, ...words] = parts.get(stem).split(" ");
  const lean = version === "M4";
  const stride = lean ? 8 : 4;
  assert(version === "M2" || version === "M3" || lean);
  assert(words.every(s => /^(?:-1|0|[1-9]\d?)$/.test(s)), "invalid frame index");
  const width = Number(size), sizes = words.map(Number);
  assert(width >= 320 && width <= 1024 && width % 64 === 0);
  assert(sizes.length > 1 && sizes.length <= 289 && sizes[0] > 0);
  const frames = Array(sizes.length).fill(null);
  frames[0] = unpack(join(parts, stem + "_0", sizes[0]), DICTIONARY);
  assert.equal(frames[0].length, DICTIONARY);
  if (lean) pixel.restore(frames[0], 0);
  let page, start, index = 0, end = 0;
  for (let i = 1; i < sizes.length; i++) {
    const n = sizes[i];
    if (n === 0) {
      assert(i % 2 === 0, "missing base exposure");
      continue;
    }
    if (version === "M2") {
      frames[i] = unpack(join(parts, stem + "_" + i, n), width * width * 9 / 4 * 18 / 16);
      continue;
    }
    if (n !== -1) {
      assert.equal(index, end, "incomplete page");
      page = unpack(join(parts, stem + "_" + i, n), lean ? LEAN_PAGE : MAX_PAGE);
      start = page.readUInt32LE(0);
      assert(start >= 2 * stride && start <= ((lean ? LEAN_FRAMES : MAX_FRAMES) + 1) * stride && start % stride === 0);
      end = start - stride;
      index = 0;
      assert.equal(page.readUInt32LE(start - 4), page.length);
      if (lean) assert.equal(page.readUInt32LE(end), page.readUInt32LE(4));
    }
    assert(page && index < end, "unexpected continuation");
    if (lean) {
      frames[i] = rejoin(page, index);
      index += stride;
      continue;
    }
    index += 4;
    const stop = page.readUInt32LE(index);
    assert(start < stop && stop <= page.length && stop % 2 === 0);
    frames[i] = page.subarray(start, stop);
    start = stop;
  }
  assert.equal(index, end, "truncated timeline");
  return { width, frames, sizes };
}

function leanTrack(parts, stem) {
  if (!/^M[23] /.test(parts.get(stem))) return parts;
  const {width, frames} = timeline(parts, stem);
  const output = new Map(), sizes = frames.map(frame => frame ? -1 : 0);
  sizes[0] = split(output, stem + "_0", pack(pixel.encode(frames[0], 0), 19));
  let first, group = [], bytes = 8;
  function flush() {
    if (!group.length) return;
    const page = separate(group);
    assert.equal(page.length, bytes);
    sizes[first] = split(output, stem + "_" + first, pack(page, 20));
    group = [];
    bytes = 8;
  }
  for (let i = 1; i < frames.length; i++) {
    const frame = frames[i];
    if (!frame) continue;
    if (frame.length + 16 > LEAN_PAGE) return parts;
    if (bytes + 8 + frame.length > LEAN_PAGE || group.length === LEAN_FRAMES) flush();
    if (!group.length) first = i;
    group.push(frame);
    bytes += frame.length + 8;
  }
  flush();
  output.set(stem, ["M4", width, ...sizes].join(" "));
  const restored = timeline(output, stem);
  assert.equal(width, restored.width);
  assert.equal(frames.length, restored.frames.length);
  frames.forEach((f, i) => assert(f ? f.equals(restored.frames[i]) : restored.frames[i] === null, stem + " tick " + i));
  const length = map => [...map.values()].reduce((n, s) => n + s.length, 0);
  return length(output) < length(parts) ? output : parts;
}

// The dictionary is a fixed-length address space. Empty only slots the whole
// film never reads. A literal is 16 bytes of RGBA, not eight dictionary IDs.
function compactBook(frames) {
  const used = new Uint8Array(65535);
  for (let i = 1; i < frames.length; i++) {
    const f = frames[i];
    if (!f) continue;
    let p = 0;
    while (p < f.length) {
      const id = f.readUInt16LE(p);
      p += 2;
      if (id === 65535) p += 16;
      else used[id] = 1;
    }
    assert.equal(p, f.length);
  }
  const book = Buffer.from(frames[0]);
  for (let i = 0; i < used.length; i++) {
    if (used[i]) continue;
    const size = i < 8192 ? 128 : i < 32768 ? 32 : 16;
    const at = i * size + (i < 8192 ? 0 : i < 32768 ? 786432 : 1310720);
    book.fill(0, at, at + size);
  }
  return book;
}

function group(parts, stem) {
  if (!parts.get(stem).startsWith("M2 ")) return parts;
  const { width, frames } = timeline(parts, stem);
  const result = new Map(), sizes = frames.map(f => f ? -1 : 0);
  sizes[0] = split(result, stem + "_0", pack(compactBook(frames), 19));
  let ids = [], length = 4;
  function flush() {
    if (!ids.length) return;
    const page = Buffer.allocUnsafe(length);
    let p = (ids.length + 1) * 4;
    page.writeUInt32LE(p, 0);
    for (let i = 0; i < ids.length; i++) {
      p += frames[ids[i]].copy(page, p);
      page.writeUInt32LE(p, 4 * (i + 1));
    }
    assert.equal(p, length);
    sizes[ids[0]] = split(result, stem + "_" + ids[0], pack(page, 18));
    length = 4;
    ids = [];
  }
  for (let i = 1; i < frames.length; i++) {
    const f = frames[i];
    if (!f) continue;
    // A pathological all-literal exposure may exceed the mobile page budget.
    // Retain its original independently seekable track instead of dropping it.
    if (f.length + 8 > MAX_PAGE) return parts;
    if (ids.length === MAX_FRAMES || length + 4 + f.length > MAX_PAGE) flush();
    ids.push(i);
    length += 4 + f.length;
  }
  flush();
  result.set(stem, ["M3", width, ...sizes].join(" "));
  const chars = map => [...map.values()].reduce((n, s) => n + s.length, 0);
  return chars(result) < chars(parts) ? result : parts;
}

// Only offline tools that require the old per-frame layout pay for expansion.
function ungroup(parts, stem) {
  if (!/^M[34] /.test(parts.get(stem))) return parts;
  const { width, frames } = timeline(parts, stem);
  const result = new Map();
  const sizes = frames.map((f, i) => f ? split(result, stem + "_" + i, pack(f, 3)) : 0);
  result.set(stem, ["M2", width, ...sizes].join(" "));
  return result;
}

module.exports = { group, leanTrack, ungroup, timeline, pack, split, join, MAX_PAGE, MAX_FRAMES, LEAN_PAGE, LEAN_FRAMES };

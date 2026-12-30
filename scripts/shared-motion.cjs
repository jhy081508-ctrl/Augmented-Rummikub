// Re-encode a local 48 Hz master or a recovered M1 track as one device-independent film.
// node scripts/shared-motion.cjs key width wideMSE midMSE fineMSE [bursts]
// The input is video only. Recorded voice is owned by the existing Roblox modules.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const z = require("node:zlib");
const { spawnSync } = require("node:child_process");
const { tracks, dictionary, keep, pack } = require("./motion.cjs");

// Local .bin masters have all 48 Hz frames. Read these directly instead of
// requiring a second copy of the same data extracted from a Studio place.
function reader(track, key) {
  const master = path.join("assets", "collab", "private", key + "-motion.bin");
  if (fs.existsSync(master)) {
    const file = fs.readFileSync(master);
    const frames = [file.subarray(0, dictionary)];
    let offset = dictionary;
    for (let i = 0; i < track.ticks * 3 / 2; i++) {
      const n = file.readUInt32LE(offset);
      offset += 4;
      assert(n && offset + n <= file.length, "Invalid master frame " + i);
      frames.push(file.subarray(offset, offset + n));
      offset += n;
    }
    assert.equal(offset, file.length, "Unexpected master length for " + key);
    return i => frames[i];
  }
  const prefix = path.join("assets", "collab", "private", "packed", "motion" + key);
  const [kind, ...counts] = fs.readFileSync(prefix + ".txt", "utf8").trim().split(" ");
  assert.equal(kind, "M1");
  assert.equal(counts.length, 1 + track.ticks * 3 / 2);
  function packet(index) {
    const chunks = [];
    for (let i = 1; i <= Number(counts[index]); i++)
      chunks.push(fs.readFileSync(prefix + "_" + index + "_" + i + ".txt", "utf8"));
    assert(chunks.length, "Unavailable frame " + index);
    return z.zstdDecompressSync(Buffer.from(chunks.join(""), "base64"));
  }
  return packet;
}

function expand(track, key, ticks) {
  const packet = reader(track, key);
  return decode(track.width, packet(0), ticks, packet);
}

function decode(width, book, ticks, packet) {
  assert.equal(book.length, dictionary);
  const bytes = width * width * 9 / 4;
  const raw = Buffer.allocUnsafe(bytes * ticks.length);
  let cursor = 0;
  for (const [i, tick] of ticks.entries()) {
    const frame = packet(tick + 1);
    let p = 0;
    while (p < frame.length) {
      const id = frame.readUInt16LE(p);
      p += 2;
      const len = id < 8192 ? 128 : id < 32768 ? 32 : 16;
      if (id === 65535) {
        frame.copy(raw, cursor, p, p + len);
        p += len;
      } else {
        const offset = id < 8192 ? id * 128 : id < 32768 ? 786432 + id * 32 : 1310720 + id * 16;
        book.copy(raw, cursor, offset, offset + len);
      }
      cursor += len;
    }
    assert.equal(p, frame.length);
    assert.equal(cursor, (i + 1) * bytes);
  }
  return raw;
}

function run(exe, args, input) {
  const result = spawnSync(exe, args, { input, windowsHide: true });
  if (result.error) throw result.error;
  if (result.stderr.length) console.error(result.stderr.toString().trim());
  assert.equal(result.status, 0, exe + " failed");
}

// With a donor, retain every unedited packet (including the palette) byte
// for byte. A partial take cannot safely introduce new palette indices.
function assemble(key, width, ticks, encoded, donor) {
  const packets = donor ? donor.packets.slice() : Array(tracks[key].ticks + 1).fill(null);
  if (donor) {
    assert.equal(width, donor.width);
    assert(encoded.subarray(0, dictionary).equals(donor.book), "palette changed under restored frames");
  } else {
    packets[0] = pack(encoded.subarray(0, dictionary));
  }
  let offset = dictionary;
  for (const tick of ticks) {
    const len = encoded.readUInt32LE(offset);
    offset += 4;
    assert(len && offset + len <= encoded.length);
    packets[tick + 1] = pack(encoded.subarray(offset, offset + len));
    offset += len;
  }
  assert.equal(offset, encoded.length);
  const sizes = packets.map(packet => packet?.length ?? 0);
  const header = Buffer.from(JSON.stringify({key, width, sizes}) + "\n");
  return Buffer.concat([header, ...packets.filter(Boolean)]);
}

// These profiles are drawn from local source art at build time. Keep the
// earlier action masters as archives only, even if they still exist on disk.
const portraits = new Set(["luffy", "naruto", "saitama", "tanjiro", "sukuna"]);
function create(key, width, wide, mid, fine, mode) {
  const track = tracks[key];
  assert(track && width >= 320 && width <= track.width && width % 64 === 0);
  assert([wide, mid, fine].every(n => Number.isSafeInteger(n) && n > 0 && n <= 4096));
  assert(["base", "bursts"].includes(mode));
  const ticks = Array.from({length: track.ticks}, (_, i) => i)
    .filter(i => i % 2 === 0 || (mode === "bursts" && keep(track, i)));
  const dir = path.join("tools", "release");
  fs.mkdirSync(dir, {recursive: true});
  const name = path.join(dir, [key, width, wide, mid, fine, mode].join("-"));
  const raw = name + "-" + process.pid + ".rgba";
  const bin = name + "-" + process.pid + ".bin";
  const master = path.join("assets", "collab", "private", key + ".mp4");
  const video = fs.existsSync(master);
  const scale = "scale=" + width + ":" + width * 9 / 16 + ":flags=area";
  const frames = video ? ["-i", master] : ["-f", "rawvideo", "-pix_fmt", "rgba",
    "-s", track.width + "x" + track.width * 9 / 16, "-r", "48", "-i", "pipe:0"];
  const selection = "not(mod(n,2))" + (mode === "bursts" ?
    track.bursts.map(([a,b]) => "+between(n," + a + "," + b + ")").join("") : "");
  try {
    // Light and Zilean can also render directly from the optional portrait set.
    // Retain the recorded master or M1 archive whenever one exists.
    const fromPortrait = (key === "light" || key === "zilean") && !video &&
      !fs.existsSync(path.join("assets/collab/private", key + "-motion.bin")) &&
      !fs.existsSync(path.join("assets/collab/private/packed", "motion" + key + ".txt")) &&
      fs.existsSync(path.join("assets/collab/source", key + ".png"));
    if (portraits.has(key) || fromPortrait) {
      run(process.execPath, ["scripts/red-shots.cjs", key, "--shared", String(width), mode, raw]);
    } else run(process.env.FFMPEG || (fs.existsSync("tools/package/ffmpeg.exe") ? "tools/package/ffmpeg.exe" : "ffmpeg"), ["-loglevel", "error", "-threads", "2", ...frames,
      "-an", "-vf", (video ? "select='" + selection + "'," : "") + scale, "-vsync", "0",
      "-pix_fmt", "rgba", "-f", "rawvideo", "-n", raw], video ? undefined : expand(track, key, ticks));
    assert.equal(fs.statSync(raw).size, width * width * 9 / 4 * ticks.length);
    run(process.env.MOTION_PACK || (process.platform === "win32" ? "tools/compact-pack.exe" : "tools/compact-pack"),
        [raw, bin, ticks.length, width, wide, mid, fine].map(String));
    const output = assemble(key, width, ticks, fs.readFileSync(bin));
    console.error(name, ticks.length, "frames", output.length, "bytes");
    return output;
  } finally {
    for (const file of [raw, bin]) if (fs.existsSync(file)) fs.unlinkSync(file);
  }
}
if (require.main === module) {
  const [key, width, wide, mid, fine, mode = "base"] = process.argv.slice(2);
  const data = create(key, Number(width), Number(wide), Number(mid), Number(fine), mode);
  const name = [key, width, wide, mid, fine, mode].join("-") + ".m2";
  fs.writeFileSync(path.join("tools", "release", name), data);
}

// Shared frames can be sampled at the device's available playback rate.
function widthFor(key) {
  return portraits.has(key) ? 640 : 576;
}
module.exports = { compact: key => create(key, widthFor(key), 18, 42, 198, "bursts"),
  widthFor, decode, assemble, run };

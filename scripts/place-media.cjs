// Recover the shipped cut-in data when changing computers. Never run donor
// scripts, import its hierarchy, or copy its gameplay, UI or asset paths.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const z = require("node:zlib");
const { lz4 } = require("./compact-place.cjs");
const motion = require("./motion.cjs");

// Read only plain strings from a binary Rojo/Studio place. Rojo normally
// writes LZ4, while a saved Studio place or compact build can use Zstd.
function readStrings(file, all = false) {
  assert(fs.statSync(file).size <= 256 * 1024 * 1024, "oversized donor place");
  const data = fs.readFileSync(file);
  assert(data.length >= 32 && data.toString("latin1", 0, 8) === "<roblox!", "expected a binary .rbxl");
  const classes = new Map(), values = new Map(), modules = new Map();
  let end = false, budget = 512 * 1024 * 1024;
  for (let pos = 32; pos < data.length;) {
    const kind = data.toString("latin1", pos, pos + 4);
    const packed = data.readUInt32LE(pos + 4), size = data.readUInt32LE(pos + 8);
    const first = pos + 16;
    pos = first + (packed || size);
    assert(pos <= data.length && !end, "invalid place block");
    if (kind === "END\0") end = true;
    if (kind !== "INST" && kind !== "PROP") continue;
    budget -= size;
    assert(budget >= 0 && size >= 8 && size <= 256 * 1024 * 1024, "invalid property block size");
    const raw = data.subarray(first, pos);
    const buf = !packed ? raw : raw.readUInt32LE(0) === 0xfd2fb528
      ? z.zstdDecompressSync(raw, { maxOutputLength: size }) : lz4(raw, size);
    assert.equal(buf.length, size);
    let i = 0;
    function number() {
      const n = buf.readUInt32LE(i);
      i += 4;
      return n;
    }
    function string() {
      const n = number();
      i += n;
      assert(i <= size, "truncated place string");
      return buf.toString("utf8", i - n, i);
    }
    const id = number(), key = string();
    if (kind === "INST") {
      if (key !== "ModuleScript" && key !== "StringValue" && !(all && (key === "LocalScript" || key === "Script"))) continue;
      i++; // serialization flags
      const count = number();
      assert(!classes.has(id) && count <= 100000 && count * 4 <= size - i, "invalid instance group");
      classes.set(id, { count, field: key === "StringValue" ? "Value" : "Source" });
    } else {
      const group = classes.get(id);
      if (!group || (key !== "Name" && key !== group.field)) continue;
      assert(buf[i++] === 1 && !group[key], "expected one plain string column");
      group[key] = Array.from({ length: group.count }, string);
      assert.equal(i, size);
    }
  }
  assert(end, "truncated place");
  for (const { Name, Source, Value } of classes.values()) {
    if (!Name || !(Source || Value)) continue;
    Name.forEach((name, i) => {
      if (!all && (Source ? !["Art", "Portraits", "Recordings"].includes(name)
        : !/^(?:portrait[a-z]+|motion[a-z]+|rooftop|charfaces|charcovers|charemotes|charportraits|charprofiles|charexpressions|charsleep|charboards)(?:_\d+){0,2}$/.test(name))) return;
      const target = Source ? modules : values;
      assert(!target.has(name), "ambiguous media property " + name);
      target.set(name, (Source || Value)[i]);
    });
  }
  return { values, modules };
}

function recover(file, names) {
  const { values, modules } = readStrings(file);
  const missing = names.filter(k => !values.has("motion" + k) || !values.has("portrait" + k));
  assert(!missing.length, "incomplete private place, missing portraits or films for " + missing.join(", "));
  const films = new Map(), check = new Map();
  for (const name of names) {
    const stem = "motion" + name;
    const entries = new Map();
    for (const [key, value] of values) {
      if (key !== stem && !key.startsWith(stem + "_")) continue;
      entries.set(key, value);
      check.set(key, value);
    }
    films.set(name, entries);
  }
  motion.verify(check, console.error);
  assert(!check.size, "unreferenced film segments");

  const textures = new Map();
  function sheet(key) {
    const header = values.get(key);
    assert(header && /^\d+ \d+ \d+(?: D[12])?$/.test(header), "missing texture " + key);
    const [width, height, n] = header.split(" ").map(Number);
    assert(width >= 1 && height >= 1 && width <= 1024 && height <= 1024 && n >= 1 && n <= 64);
    const parts = [];
    for (let i = 1; i <= n; i++) {
      const part = values.get(key + "_" + i);
      assert(part && part.length <= 120000 && /^[A-Za-z0-9+/]+={0,2}$/.test(part), "invalid texture segment " + key);
      parts.push(part);
    }
    const rgba = require("./pixel-codec.cjs").unpackSheet(Buffer.from(parts.join(""), "base64"), header);
    // Donor consumers, including the offline shot tools, expect raw RGBA.
    if (header.includes(" D")) {
      const plain = z.zstdCompressSync(rgba).toString("base64").match(/.{1,120000}/g);
      textures.set(key, [[width, height, plain.length].join(" "), ...plain]);
    } else textures.set(key, [header, ...parts]);
    return { key, width, height };
  }
  const folio = sheet("portraitfolio"), manifest = {};
  const coordinates = modules.get("Portraits") || "";
  // Retain only a known registration flag. No donor Luau is copied.
  const illustrated = new Set([...coordinates.matchAll(/^\s*(light|luffy)\s*=\s*\{\s*thumb\s*=\s*\{[^}\n]+\},\s*illustrated\s*=\s*true\s*,/gm)]
    .map(m => m[1]));
  const thumbs = new Map([...coordinates.matchAll(/^\s*(\w+)\s*=\s*\{\s*thumb\s*=\s*\{\s*(\d+,\s*\d+,\s*\d+,\s*\d+)\s*\}/gm)]
    .map(m => [m[1], m[2].split(",").map(Number)]));
  for (const name of names) {
    const thumb = thumbs.get(name);
    assert(thumb && thumb[2] && thumb[3] && thumb[0] + thumb[2] <= folio.width && thumb[1] + thumb[3] <= folio.height,
      "bad thumbnail for " + name);
    manifest[name] = { ...sheet("portrait" + name), thumb };
    if (illustrated.has(name)) manifest[name].illustrated = true;
  }
  // Older places used the shared rooftop. Carry only a personal lobby print.
  let printRatio;
  if (/^Art\.inkTable\s*=\s*\d/m.test(modules.get("Art") || "")) {
    const print = sheet("rooftop");
    printRatio = print.width / print.height;
  }
  if ([...values.keys()].some(k => k.startsWith("char"))) {
    for (const name of ["charfaces", "charcovers", "charemotes"]) sheet(name);
    if (values.has("charboards")) sheet("charboards");
    const extra = require("./portrait-series.cjs").keys;
    if (extra.some(k => values.has(k))) for (const key of extra) sheet(key);
  }
  return { manifest, films, textures, printRatio, recordings: modules.get("Recordings") || "" };
}

module.exports = { recover, readStrings };

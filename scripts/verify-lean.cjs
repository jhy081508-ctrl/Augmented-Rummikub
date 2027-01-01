// Compare two local binary place files. Never run scripts from either file.
// Usage: node scripts/verify-lean.cjs before.rbxl after.rbxl [--lean]
"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const z = require("node:zlib");
const { readStrings } = require("./place-media.cjs");
const { timeline, join } = require("./motion-pages.cjs");
const { unpackSheet } = require("./pixel-codec.cjs");

function locale({modules, values}) {
  const source = modules.get("Locale").replaceAll("\r", "");
  const decode = literal => JSON.parse(literal.replaceAll("\\031", "\\u001f"));
  const keys = JSON.parse(source.match(/^local keys=(.+)$/m)[1].replace(/^\{(.*)\}$/, "[$1]"));
  const rows = new Map();
  for (const [,id,text] of source.matchAll(/^do local row=\{\} words\["([a-z-]+)"\]=row for i,v in ipairs\(string\.split\((".*"),"\\031"\)\)/gm))
    rows.set(id, decode(text));
  for (const [,id,text] of source.matchAll(/^\["([a-z-]+)"\]=(".*"|true),$/gm)) {
    if (text !== "true") rows.set(id, decode(text));
    else {
      const pack = values.get("lang_" + id);
      assert(pack && pack.length <= 120000, "missing localized string " + id);
      rows.set(id, z.zstdDecompressSync(Buffer.from(pack, "base64"), {maxOutputLength: 1024 * 1024}).toString());
    }
  }
  assert.equal(rows.size, 45, "unexpected locale count");
  for (const [id,row] of rows) assert.equal(row.split("\x1f").length, keys.length, id);
  return { keys, rows };
}

function checkProject(file, data) {
  const root = path.join(path.dirname(file), "src");
  if (!fs.existsSync(root)) return;
  const remaining = new Map(data.modules);
  for (const name of fs.readdirSync(root, {recursive: true})) {
    if (!name.endsWith(".luau")) continue;
    const base = path.basename(name);
    const key = base === "Game.client.luau" ? "ChaosUI" :
      base === "init.luau" ? path.basename(path.dirname(name)) : base.split(".")[0];
    const text = fs.readFileSync(path.join(root, name), "utf8").replaceAll("\r", "");
    assert(remaining.get(key)?.replaceAll("\r", "") === text, "missing or outdated script " + key);
    remaining.delete(key);
  }
  assert.equal(remaining.size, 0, "unexpected script in place");
  console.log("PASS", data.modules.size, "staged scripts match the binary");
}

function compare(oldFile, newFile, lean) {
  const a = readStrings(oldFile, true), b = readStrings(newFile, true);
  checkProject(newFile, b);
  const oldSize = fs.statSync(oldFile).size, size = fs.statSync(newFile).size;
  assert(size < 100 * 1024 * 1024);
  const exceptions = new Set(["Art", "Motion", "MotionPages", "PixelCodec", "Locale", "ChaosUI"]);
  let unchanged = 0;
  for (const k of new Set([...a.modules.keys(),...b.modules.keys()])) {
    if (exceptions.has(k)) continue;
    assert(a.modules.has(k) && a.modules.get(k) === b.modules.get(k), "script mismatch " + k);
    unchanged++;
  }
  console.log("PASS", unchanged, "unchanged scripts including all server modules, recording IDs and portrait slots");
  const before = locale(a), after = locale(b);
  assert.deepEqual(before.keys, after.keys);
  for (const [key, row] of before.rows) assert(row === after.rows.get(key), "translation mismatch " + key);
  console.log("PASS", after.rows.size, "languages x", after.keys.length, "matching text entries");
  function stems(values) {
    return [...values.keys()].filter(k => !k.includes("_")).sort();
  }
  assert.deepEqual(stems(a.values), stems(b.values));
  const seen = new Set(), used = new Set();
  let textures = 0, pixels = 0, tracks = 0, frames = 0, ticks = 0, saved = 0;
  function track(map,key,set) {
    const result = timeline(map,key);
    set.add(key);
    result.sizes.forEach((n,i) => {
      for (let j = 1; j <= n; j++) set.add(key + "_" + i + "_" + j);
    });
    return result;
  }
  function sheet(values, key, set) {
    const header = values.get(key), [w,h,n] = header.split(" ").map(Number);
    const packed = join(values, key, n);
    set.add(key);
    for (let i = 1; i <= n; i++) set.add(key + "_" + i);
    return {w,h,bytes:packed.length,rgba:unpackSheet(packed,header)};
  }
  for (const key of stems(a.values)) {
    if (key.startsWith("motion")) {
      const x = track(a.values,key,seen), y = track(b.values,key,used);
      assert.equal(x.width, y.width);
      assert.equal(x.frames.length, y.frames.length);
      for (let i = 0; i < x.frames.length; i++) {
        const u = x.frames[i], v = y.frames[i];
        assert(u ? v && u.equals(v) : v === null, key + " dictionary or exposure mismatch " + i);
        if (i && u) frames++;
      }
      ticks += x.frames.length - 1;
      tracks++;
    } else {
      const x = sheet(a.values,key,seen), y = sheet(b.values,key,used);
      assert(x.w === y.w && x.h === y.h && x.rgba.equals(y.rgba), key + " pixel mismatch");
      textures++; pixels += x.w * x.h; saved += x.bytes - y.bytes;
    }
  }
  for (const [values,seenKeys] of [[a.values,seen],[b.values,used]]) {
    for (const [k,v] of values) {
      if (k.startsWith("lang_")) assert(after.rows.has(k.slice(5)), "unknown pack " + k);
      else assert(seenKeys.has(k), "unused entry " + k);
      if (!lean && k.startsWith("motion")) assert(v === a.values.get(k), "original film changed " + k);
    }
  }
  assert.equal(tracks, 10);
  console.log("PASS", textures, "sheets,", pixels, "pixel matches,", saved, "bytes saved before place encoding");
  console.log("PASS", tracks, "films,", frames, "exposures,", ticks, "ticks with holds,", lean ? "exact decoded packets" : "byte identical banks");
  console.log("PASS", oldSize, "->", size, "saved", oldSize-size, "headroom", 104857600-size, "bytes");
}
if (require.main === module) compare(process.argv[2], process.argv[3], process.argv.includes("--lean"));
module.exports = { compare, locale };

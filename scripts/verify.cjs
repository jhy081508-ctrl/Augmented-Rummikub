// Compare a Rojo XML build against every runtime source and atlas segment.
// The binary place can be built from the same default.project.json.
const assert = require("node:assert/strict");
const fs = require("node:fs"),
  z = require("node:zlib");
const read = (p) => fs.readFileSync(p, "utf8").replaceAll("\r", "");
const args = process.argv.slice(2);
const model = read(args.find(x => !x.startsWith("--")) || "tools/check.rbxlx");
const scripts = new Map(),
  values = new Map();
for (const [, type, body] of model.matchAll(
  /<Item class="(StringValue|ModuleScript|Script|LocalScript)"[^>]*>\s*<Properties>([\s\S]*?)<\/Properties>/g,
)) {
  const name = body.match(/<string name="Name">([^<]+)<\/string>/)[1];
  if (type === "StringValue") {
    assert(!values.has(name), name);
    values.set(name, body.match(/<string name="Value">([^<]+)<\/string>/)[1]);
  } else {
    assert(!scripts.has(name), name);
    scripts.set(name, body.match(/<string name="Source"><!\[CDATA\[([\s\S]*?)\]\]><\/string>/)[1]);
  }
}
// Optional release gate for a shareable place built without personal media.
if (args.includes("--public")) {
  assert(![...values.keys()].some(k => k.startsWith("char")), "private wardrobe atlas in public file");
  const packs = (scripts.get("CharacterPacks") || "").replace(/^\s*--.*$/gm, "");
  assert(/^\s*return\s*\{\s*\}\s*$/.test(packs), "private wardrobe in public file");
  assert(![...values.keys()].some(k => k.startsWith("portrait")), "bundled personal portrait in public file");
  assert(![...values.keys()].some(k => k.startsWith("motion")), "private film in public file");
  assert((scripts.get("Art") || "").includes("Art.inkTable = nil"), "personal lobby print in public file");
  const voice = scripts.get("Recordings") || "";
  const portrait = (scripts.get("Portraits") || "").replace(/^\s*--.*$/gm, "");
  const entries = [...voice.matchAll(/^\s*\w+\s*=\s*([^,]+),/gm)];
  assert(entries.length && entries.every(m => m[1].trim() === "0"), "recording ID in public file");
  assert(!/\bthumb\s*=/.test(portrait), "private contact sheet coordinates in public file");
  const slots = [...portrait.matchAll(/\bid\s*=\s*([^,}\n]+)/g)];
  assert(slots.length === 10 && slots.every(m => m[1].trim() === "0"), "portrait ID in public file");
  console.log("PASS public file has", entries.length, "empty voice slots and 10 empty portrait slots");
}
const total = scripts.size;
for (const folder of ["shared", "server", "client", "client/Activation"]) {
  for (const file of fs.readdirSync("src/" + folder).filter((f) => f.endsWith(".luau"))) {
    const name = file === "Game.client.luau" ? "ChaosUI" : file.split(".")[0];
    const code = read("src/" + folder + "/" + file);
    assert(scripts.get(name) === code, "missing or outdated script " + name);
    assert(
      !/HintSolver|BotRules|Enum\.KeyCode\.H\b|timeCurse|savedTime/.test(code),
      "retired feature in " + name,
    );
    scripts.delete(name);
  }
}
assert.equal(scripts.size, 0, "unmapped scripts");
require("./motion.cjs").verify(values);
const packed = fs.readdirSync("assets/packed").filter((f) => f.endsWith(".txt"));
assert.equal(values.size, packed.length);
for (const path of packed) {
  assert(values.get(path.slice(0, -4)) === read("assets/packed/" + path), "changed StringValue " + path);
}
let pixels = 0,
  sheets = 0;
const parts = values.size;
for (const key of Array.from(values.keys()).filter((key) => !key.includes("_"))) {
  const [w, h, n] = values.get(key).split(" ").map(Number);
  assert(w > 0 && h > 0 && w <= 1024 && h <= 1024 && n >= 1);
  const chunks = Array.from({ length: n }, (_, i) => {
    const name = key + "_" + (i + 1);
    const data = values.get(name);
    assert(data && data.length <= 120000, name);
    values.delete(name);
    return data;
  });
  const rgba = z.zstdDecompressSync(Buffer.from(chunks.join(""), "base64"));
  assert.equal(rgba.length, w * h * 4, key);
  values.delete(key);
  sheets++;
  pixels += w * h;
}
assert.equal(values.size, 0, "orphaned atlas fragments");
const prints = packed.filter(name => /^char[a-z]+\.txt$/.test(name));
if (prints.length) {
  const expected = ["charfaces", "charemotes", "charcovers"];
  if (prints.length > 3) expected.push(...require("./portrait-series.cjs").keys);
  if (prints.includes("charboards.txt")) expected.push("charboards");
  assert.deepEqual(prints.sort(), expected.map(k => k + ".txt").sort(), "incomplete wardrobe atlas");
}
assert.equal(sheets, 21 + Number(packed.includes("special60.txt")) + prints.length + packed.filter(name => /^portrait[a-z]+\.txt$/.test(name)).length);
console.log("PASS Rojo", total, "scripts", sheets, "atlases", parts, "values", pixels, "pixels");

// Shrink the generated locale table only inside a new Rojo staging tree.
// English stays available immediately, even if replication is incomplete.
"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const z = require("node:zlib");

function packLocales(stage) {
  const root = fs.realpathSync(stage);
  assert(path.dirname(root) === fs.realpathSync("tools") && path.basename(root).startsWith("cutins-"));
  const shared = path.join(root, "src/shared");
  assert.equal(fs.realpathSync(shared), shared);
  const file = path.join(shared, "Locale.luau");
  if (!fs.existsSync(file)) return;
  const src = fs.readFileSync(file, "utf8").replaceAll("\r", "");
  const keys = src.match(/^local keys=\{(.*)\}$/m);
  assert(keys && src.includes("local rows={"), "unexpected Locale format");
  const count = JSON.parse("[" + keys[1] + "]").length;
  const folder = path.join(shared, "Locale");
  const packs = new Map();
  let hasEnglish = false;
  const code = src.replace(/^\["([a-z-]+)"\]=(".*"),$/gm, (line, lang, literal) => {
    const row = JSON.parse(literal.replaceAll("\\031", "\\u001f"));
    assert.equal(row.split("\x1f").length, count, lang);
    if (lang === "en") {
      hasEnglish = true;
      return line;
    }
    assert(!packs.has(lang));
    const compressed = z.zstdCompressSync(Buffer.from(row), {
      params: { [z.constants.ZSTD_c_compressionLevel]: 19 },
    });
    const text = compressed.toString("base64");
    assert(text.length < 120000 && z.zstdDecompressSync(Buffer.from(text, "base64")).toString() === row);
    packs.set(lang, text);
    return '["' + lang + '"]=true,';
  });
  assert(hasEnglish && packs.size === 44, "incomplete locale pack");
  fs.mkdirSync(folder);
  for (const [lang, text] of packs) fs.writeFileSync(path.join(folder, "lang_" + lang + ".txt"), text, {flag: "wx"});
  fs.writeFileSync(path.join(folder, "init.luau"), code, {flag: "wx"});
  fs.unlinkSync(file);
  console.error("Locale packs", packs.size, "+ English,", count, "entries each");
}
module.exports = { packLocales };

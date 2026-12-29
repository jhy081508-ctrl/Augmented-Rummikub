// No private inputs. Build a small Rojo place with one synthetic M2 track.
const assert = require("node:assert/strict");
const { execFileSync } = require("node:child_process");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const test = require("node:test");
const z = require("node:zlib");
const { recover } = require("../scripts/place-media.cjs");
const { dictionary, tracks } = require("../scripts/motion.cjs");

const local = path.resolve("tools", process.platform === "win32" ? "rojo.exe" : "rojo");
const rojo = process.env.ROJO || (fs.existsSync(local) ? local : "rojo");
const packed = n => z.zstdCompressSync(Buffer.alloc(n)).toString("base64");
const frame = packed((320 * 180 / 32) * 2);
const segments = { motionguy_0_1: packed(dictionary) };
segments.motionguy = "M2 320 1" + " 1 0".repeat(tracks.guy.ticks / 2);
for (let i = 1; i <= tracks.guy.ticks; i += 2) segments["motionguy_" + i + "_1"] = frame;
for (const name of ["portraitfolio", "portraitguy", "portraitunused", "rooftop"]) {
  segments[name] = "2 1 1";
  segments[name + "_1"] = packed(8);
}

test("copy only stills, motion and thumbnail coordinates for active groups", t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "rummy-media-"));
  const project = path.join(dir, "test.project.json"), place = path.join(dir, "test.rbxl");
  const portrait = path.join(dir, "Portraits.luau"), art = path.join(dir, "Art.luau");
  t.after(() => {
    for (const file of [project, place, portrait, art]) if (fs.existsSync(file)) fs.unlinkSync(file);
    fs.rmdirSync(dir);
  });
  function build(changes, thumb = 1) {
    fs.writeFileSync(portrait, "return {\n guy = { thumb = { 0, 0, " + thumb + ", 1 }, id = 0 },\n}");
    fs.writeFileSync(art, "Art.inkTable = 2\nerror('never execute archived modules')");
    const tree = { $className: "DataModel", ReplicatedStorage: {
      Portraits: { $path: "Portraits.luau" }, Art: { $path: "Art.luau" },
    } };
    for (const [name, Value] of Object.entries({ ...segments, ...changes })) {
      if (Value != null) tree.ReplicatedStorage[name] = { $className: "StringValue", $properties: { Value } };
    }
    fs.writeFileSync(project, JSON.stringify({ name: "Test", tree }));
    execFileSync(rojo, ["build", project, "-o", place], { windowsHide: true });
    return place;
  }
  const media = recover(build({}), ["guy"]);
  assert.equal(media.printRatio, 2);
  assert.deepEqual(media.manifest.guy.thumb, [0, 0, 1, 1]);
  assert.equal(media.films.get("guy").get("motionguy_1_1"), frame);
  assert(!media.textures.has("portraitunused"));
  assert.throws(() => recover(place, ["guy", "sukuna"]), /missing.*sukuna/);
  assert.throws(() => recover(build({ motionguy_1_1: null }), ["guy"]), /motionguy_1_1/);
  assert.throws(() => recover(build({ portraitguy_1: null }), ["guy"]), /invalid texture segment/);
  assert.throws(() => recover(build({}, 3), ["guy"]), /bad thumbnail/);
  fs.truncateSync(place, fs.statSync(place).size - 1);
  assert.throws(() => recover(place, ["guy"]), /invalid place block/);
});

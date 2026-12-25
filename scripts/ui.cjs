// Non-interactive render and interaction checks. Run with node scripts/ui.cjs [luau-executable] [--dump] [--clip] [--audit] [--fallback]
// The generated fixture runs the actual UI source with deterministic signals, tween end points,
// mock content and real game snapshots. No disk access, purchases or sounds in the simulated client.
const { fixture, read } = require("./fixture.cjs");
let content =
  "local texturesDisabled=" + process.argv.includes("--fallback") + "\n" + read("tests/ui/Prelude.luau");
for (const name of ["Art", "Kit", "Vfx", "Layout", "Lounge", "Mobile"]) {
  content +=
    "\nmodules." + name + "=(function(script)\n" + read("src/client/" + name + ".luau") + "\nend)(child)\n";
}
content +=
  "\nlocal function exercise(w,h,dump,clip,audit)\n setSize(w,h)\n" + read("src/client/Game.client.luau");
content += "\n" + read("tests/ui/Scenes.luau") + "\nend\n";
const clip = process.argv.includes("--clip"),
  dump = clip || process.argv.includes("--dump");
const audit = process.argv.includes("--audit");
const sizes = [
  [1280, 720],
  [680, 1320],
  [1200, 604],
  [1364, 604],
  [680, 960],
];
if (audit) sizes.push([1280, 670], [1280, 900]);
for (const [w, h] of sizes) {
  content += "exercise(" + [w, h, dump, clip && w === 1280 && h === 720, audit].join(",") + ")\n";
}
const output = fixture(content, dump);
if (audit && !process.exitCode) require("./typography.cjs")(output);

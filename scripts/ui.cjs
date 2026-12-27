// Non-interactive render and interaction checks. Run with node scripts/ui.cjs [luau-executable] [--dump] [--clip] [--effects] [--audit] [--fallback]
// The generated fixture runs the actual UI source with deterministic signals, tween end points,
// mock content and real game snapshots. No disk access, purchases or sounds in the simulated client.
const { fixture, read } = require("./fixture.cjs");
let content =
  "local texturesDisabled=" + process.argv.includes("--fallback") + "\n" + read("tests/ui/Prelude.luau");
for (const name of ["Sprites", "Art", "Kit", "Vfx", "Layout", "Lounge", "Mobile"]) {
  content +=
    "\nmodules." + name + "=(function(script)\n" + read("src/client/" + name + ".luau") + "\nend)(child)\n";
}
for (const name of ["Pool", "Queue", "Events", "Scene", "A160", "A161", "A162", "A163", "A166", "C051", "C052", "C053", "Registry", "Controller", "Preview"]) {
  content +=
    "\nmodules." + name + "=(function(script)\n" + read("src/client/Activation/" + name + ".luau") + "\nend)(child)\n";
}
content +=
  "\nlocal function exercise(device,dump,clip,audit,effects)\n setSize(device)\n" + read("src/client/Game.client.luau");
const reel = process.argv.includes("--reel");
const activation = reel || process.argv.includes("--activation") || process.argv.includes("--fx-check");
let scenes = read("tests/ui/Scenes.luau");
if (activation) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) +
    "\nlocal function exerciseFX(reel)\n" + read("tests/ui/Activation.luau") + "\nend\nexerciseFX(" + reel + ")\n";
}
content += "\n" + scenes + "\nend\n";
const clip = process.argv.includes("--clip"),
  effects = process.argv.includes("--effects"),
  dump = clip || effects || reel || process.argv.includes("--activation") || process.argv.includes("--dump");
const audit = process.argv.includes("--audit");
// name, full screen, insets left/top/right/bottom, width taken by the Roblox button. 0 = desktop.
const sizes = [
  ["pc", 1280, 720, 0, 0, 0, 0, 0],
  ["iphone-portrait", 390, 844, 0, 47, 0, 34, 64],
  ["iphone-landscape", 844, 390, 47, 0, 47, 21, 64],
  ["small-portrait", 360, 640, 0, 0, 0, 0, 64],
  ["small-landscape", 667, 375, 0, 0, 0, 0, 64],
  ["wide-landscape", 915, 412, 30, 0, 0, 0, 108],
  ["tablet-portrait", 768, 1024, 0, 20, 0, 0, 64],
  ["tablet-landscape", 1024, 768, 0, 20, 0, 0, 64],
];
if (audit) sizes.push(["pc-low", 1280, 670, 0, 0, 0, 0, 0], ["pc-tall", 1280, 900, 0, 0, 0, 0, 0]);
for (const [name, ...n] of sizes) {
  if (reel && name !== "pc") continue;
  if (activation && dump && name !== "pc" && !name.startsWith("iphone-")) continue;
  content += `exercise({"${name}",${n.join(",")}},${dump},${clip && name === "pc"},${audit},${effects && ["pc", "iphone-portrait", "iphone-landscape"].includes(name)})\n`;
}
const output = fixture(content, dump);
if (audit && !process.exitCode) require("./typography.cjs")(output);

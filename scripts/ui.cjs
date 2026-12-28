// Non-interactive render and interaction checks. Run with node scripts/ui.cjs [luau-executable] [--dump] [--clip] [--effects] [--audit] [--fallback] [--audio-check] [--cutin-check | --cutins | --cutin-reel]
// The generated fixture runs the actual UI source with deterministic signals, tween end points,
// mock content and real game snapshots. No disk access, purchases or sounds in the simulated client.
const { fixture, read } = require("./fixture.cjs");
const banks = {};
if (process.env.PREVIEW_ATLAS) {
  const dir = process.env.PREVIEW_ATLAS;
  for (const name of require("fs").readdirSync(dir).filter(x => /^portrait[a-z]+\.txt$/.test(x))) {
    banks[name.slice(0,-4)] = read(require("path").join(dir,name)).split(" ").slice(0,2).map(Number);
  }
}
let content =
  "local bundledPortraits = {" + Object.entries(banks).map(([k,v])=>k+"={"+v+"}").join(",") + "}\n" +
  "local texturesDisabled=" + process.argv.includes("--fallback") + "\n" + read("tests/ui/Prelude.luau");
content += "\nmodules.Portraits=(function()\n" + read("src/client/Activation/Portraits.luau") + "\nend)()\n";
for (const name of ["Sprites", "Art", "Kit", "Signature", "Vfx", "Layout", "Lounge", "Mobile", "Home"]) {
  content +=
    "\nmodules." + name + "=(function(script)\n" + read("src/client/" + name + ".luau") + "\nend)(child)\n";
}
for (const name of ["Pool", "Queue", "Events", "Scene", "A160", "A161", "A162", "A163", "A166", "C051", "C052", "C053", "Registry", "Recordings", "Voice", "Cues", "Profiles", "Casts", "Motifs", "Cutin", "Controller", "Gallery", "Preview"]) {
  content +=
    "\nmodules." + name + "=(function(script)\n" + read("src/client/Activation/" + name + ".luau") + "\nend)(child)\n";
}
if (process.argv.includes("--audio-check")) {
  content += "\nlocal Random = {new=function() return {NextNumber=function() return 0 end} end}\n";
  content += "local mixer = (function()\n" + read("src/client/Audio.luau") + "\nend)()\n";
  fixture(content + read("tests/ui/Audio.luau"), false);
  return;
}
content +=
  "\nlocal function exercise(device,dump,clip,audit,effects)\n setSize(device)\n" + read("src/client/Game.client.luau");
const prismReel = process.argv.includes("--prism-reel");
const reel = prismReel || process.argv.includes("--reel");
const cutins = process.argv.includes("--cutins") || process.argv.includes("--cutin-check") || process.argv.includes("--cutin-reel");
const movie = process.argv.includes("--cutin-reel");
const movieDevice = process.env.CUTIN_DEVICE || "pc";
if (movie && !["pc", "iphone-portrait", "iphone-landscape"].includes(movieDevice))
  throw Error("CUTIN_DEVICE must be pc, iphone-portrait or iphone-landscape");
const activation = cutins || reel || process.argv.includes("--activation") || process.argv.includes("--fx-check");
let scenes = read("tests/ui/Scenes.luau");
if (cutins) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) +
    "\nlocal function exerciseCutins(movie)\n" + read("tests/ui/Cutins.luau") + "\nend\nexerciseCutins(" + movie + ")\n";
} else if (activation) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) +
    "\nlocal function exerciseFX(reel, prismReel)\n" + read("tests/ui/Activation.luau") + "\nend\nexerciseFX(" + reel + ", " + prismReel + ")\n";
}
// Keep fixture-only locals out of the shipped LocalScript register budget.
content += "\nlocal function runScenes()\n" + scenes + "\nend\nrunScenes()\nend\n";
const clip = process.argv.includes("--clip"),
  effects = process.argv.includes("--effects"),
  dump = movie || process.argv.includes("--cutins") || clip || effects || reel || process.argv.includes("--activation") || process.argv.includes("--dump");
const audit = process.argv.includes("--audit");
// name, full screen, insets left/top/right/bottom, width taken by the Roblox buttons, mouse.
// Phones keep only the logo button. A desktop window also has the menu and the chat icon.
const sizes = [
  ["pc", 1280, 720, 0, 0, 0, 0, 164, true],
  ["pc-studio", 1057, 543, 0, 0, 0, 0, 164, true],
  ["pc-full", 1920, 1080, 0, 0, 0, 0, 164, true],
  ["pc-portrait", 820, 1100, 0, 0, 0, 0, 164, true],
  ["iphone-portrait", 390, 844, 0, 47, 0, 34, 64, false],
  ["iphone-landscape", 844, 390, 47, 0, 47, 21, 64, false],
  ["small-portrait", 360, 640, 0, 0, 0, 0, 64, false],
  ["small-landscape", 667, 375, 0, 0, 0, 0, 64, false],
  ["wide-landscape", 915, 412, 30, 0, 0, 0, 108, false],
  ["tablet-portrait", 768, 1024, 0, 20, 0, 0, 64, false],
  ["tablet-landscape", 1024, 768, 0, 20, 0, 0, 64, false],
];
// Voice and other extras widen the button group. An ultra-wide and a square window stretch the page.
if (audit) sizes.push(["pc-voice", 1100, 620, 0, 0, 0, 0, 300, true], ["pc-wide", 2560, 1080, 0, 0, 0, 0, 164, true], ["pc-square", 1000, 900, 0, 0, 0, 0, 164, true]);
for (const [name, ...n] of sizes) {
  if (reel && name !== "pc") continue;
  if (movie && name !== movieDevice) continue;
  if (activation && dump && name !== "pc" && !name.startsWith("iphone-")) continue;
  content += `exercise({"${name}",${n.join(",")}},${dump},${clip && name === "pc"},${audit},${effects && ["pc", "iphone-portrait", "iphone-landscape"].includes(name)})\n`;
}
const output = fixture(content, dump);
if (audit && !process.exitCode) require("./typography.cjs")(output);

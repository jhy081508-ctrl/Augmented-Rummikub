// Non-interactive render and interaction checks. Run with node scripts/ui.cjs [luau-executable] [--dump] [--rack-check] [--clip] [--effects] [--audit] [--fallback] [--motion-check] [--audio-check] [--cutin-check | --cutins | --cutin-reel | --reveals]
// The generated fixture runs the actual UI source with deterministic signals, tween end points,
// mock content and real game snapshots. No disk access, purchases or sounds in the simulated client.
const { fixture, read } = require("./fixture.cjs");
// An archived client can be replayed against exactly the same snapshots and input scripts.
const source = process.env.UI_SOURCE || "src";
const client = process.env.UI_CLIENT || require("node:path").join(source, "client");
const readClient = (name) => read(require("path").join(client, name + ".luau"));
const trace = process.argv.includes("--controls");
const banks = {};
if (process.env.PREVIEW_ATLAS) {
  const dir = process.env.PREVIEW_ATLAS;
  for (const name of require("fs").readdirSync(dir).filter(x => /^(portrait[a-z]+|char[a-z]+|rooftop)\.txt$/.test(x))) {
    banks[name.slice(0,-4)] = read(require("path").join(dir,name)).split(" ").slice(0,2).map(Number);
  }
}
let content =
  "local bundledPortraits = {" + Object.entries(banks).map(([k,v])=>k+"={"+v+"}").join(",") + "}\n" +
  "local texturesDisabled=" + process.argv.includes("--fallback") + "\n" + read("tests/ui/Prelude.luau");
content += "\nmodules.Portraits=(function()\n" + readClient("Activation/Portraits") + "\nend)()\n";
content += "\nmodules.Profiles=(function()\n" + readClient("Activation/Profiles") + "\nend)()\n";
const optional = name => require("fs").existsSync(require("path").join(client, name + ".luau")) ? [name] : [];
if (optional("Activation/PixelCodec").length) {
  content += "\nmodules.PixelCodec=(function()\n" + readClient("Activation/PixelCodec") + "\nend)()\n";
}
if (optional("Activation/BoardFrame").length) {
  content += "\nmodules.BoardFrame=(function()\n" + readClient("Activation/BoardFrame") + "\nend)()\n";
}
for (const name of ["Sprites", ...optional("TableStyle"), "Art", ...optional("Arena"), "Kit", ...optional("Ink"), ...optional("MatchLog"), ...optional("CoinTopUp"), ...optional("SeasonView"), ...optional("HandTickets"),
  "Signature", "Vfx", "Layout", "Lounge", "Mobile", "RoundReview", "Home"]) {
  content +=
    "\nmodules." + name + "=(function(script)\n" + readClient(name) + "\nend)(child)\n";
}
for (const name of ["Pool", "Queue", "Events", "Scene", "A160", "A161", "A162", "A163", "A166", "C051", "C052", "C053", "Registry", "Recordings", "Voice", "Cues", "Casts", "Motifs", "Cutin", "Reveal", ...optional("Activation/MotionPages"), "Motion", "Folio", "Controller", "Gallery", "Preview"]) {
  const id = name.split("/").pop();
  content +=
    "\nmodules." + id + "=(function(script)\n" + readClient("Activation/" + id) + "\nend)(child)\n";
}
if (process.argv.includes("--audio-check")) {
  content += "\nlocal Random = {new=function() return {NextNumber=function() return 0 end} end}\n";
  content += "local mixer = (function()\n" + readClient("Audio") + "\nend)()\n";
  fixture(content + read("tests/ui/Audio.luau"), false);
  return;
}
content +=
  "\nlocal function exercise(device,dump,clip,audit,effects)\n setSize(device)\n" + readClient("Game.client");
const prismReel = process.argv.includes("--prism-reel");
const reel = prismReel || process.argv.includes("--reel");
const motion = process.argv.includes("--motion-check");
const reveals = process.argv.includes("--reveals");
const unlocks = process.argv.includes("--unlock-check");
const cutins = unlocks || process.argv.includes("--cutins") || process.argv.includes("--cutin-check") || process.argv.includes("--cutin-reel");
const movie = process.argv.includes("--cutin-reel");
const movieDevice = process.env.CUTIN_DEVICE || "pc";
if (movie && !["pc", "iphone-portrait", "iphone-landscape"].includes(movieDevice))
  throw Error("CUTIN_DEVICE must be pc, iphone-portrait or iphone-landscape");
const activation = reveals || cutins || reel || process.argv.includes("--activation") || process.argv.includes("--fx-check");
let scenes = read("tests/ui/Scenes.luau").replace("text=recipe.summary","text=recipe and recipe.summary").replace("Vfx.finale(vfxLayer,W,H,{kind=", "if not recipe then continue end Vfx.finale(vfxLayer,W,H,{kind=");
if (trace) {
  scenes = read("tests/ui/Controls.luau") + "\n" + scenes.replace(
    "local function capture(name, frozenBoard)", "$&\n traceInputs(name)");
}
if (process.argv.includes("--rack-check")) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) + read("tests/ui/RackHistory.luau");
} else if (process.argv.includes("--wardrobe")) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) + read("tests/ui/Wardrobe.luau");
} else if (motion) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) + read("tests/ui/Motion.luau");
} else if (reveals) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) + read("tests/ui/RevealFrames.luau");
} else if (cutins) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) +
    "\nlocal function exerciseCutins(movie, unlocks)\n" + read("tests/ui/Cutins.luau") + "\nend\nexerciseCutins(" + movie + "," + unlocks + ")\n";
} else if (activation) {
  scenes = scenes.slice(0, scenes.indexOf("assert(requests[1].op")) +
    "\nlocal function exerciseFX(reel, prismReel)\n" + read("tests/ui/Activation.luau") + "\nend\nexerciseFX(" + reel + ", " + prismReel + ")\n";
}
// Keep fixture-only locals out of the shipped LocalScript register budget.
content += "\nlocal function runScenes()\n" + scenes + "\nend\nrunScenes()\nend\n";
const clip = process.argv.includes("--clip"),
  effects = process.argv.includes("--effects"),
  dump = reveals || movie || process.argv.includes("--cutins") || clip || effects || reel || process.argv.includes("--activation") || process.argv.includes("--dump");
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
if (motion && audit) sizes.push(["pc-4k", 3840, 2160, 0, 0, 0, 0, 164, true]);
const only = process.argv.find(x => x.startsWith("--device="))?.slice(9).split(",");
if (only?.some(id => !sizes.some(([name]) => name === id))) throw Error("Unknown --device");
for (const [name, ...n] of sizes) {
  if (only && !only.includes(name)) continue;
  if (reel && name !== "pc") continue;
  if (movie && name !== movieDevice) continue;
  if (activation && dump && name !== "pc" && !name.startsWith("iphone-")) continue;
  content += `exercise({"${name}",${n.join(",")}},${dump},${clip && name === "pc"},${audit},${effects && ["pc", "iphone-portrait", "iphone-landscape"].includes(name)})\n`;
}
content=content.replace('__newindex = function(self, k, value)', '$&\n if (k=="Text" or k=="PlaceholderText") and type(value)=="string" then print("TX",value:gsub("\\n","\\\\n")) end')
const output=fixture(content,false,source)
require("fs").appendFileSync("tools/ui14.txt",output.split("\n").filter(l=>l.startsWith("TX\t")).map(l=>l.split("\t")[1]).join("\n")+"\n")
if (trace && !process.exitCode) {
  const lines = output.split("\n").filter(l => /^(KEY|TREE|MOVE)\t/.test(l));
  require("fs").mkdirSync("tools", { recursive: true });
  require("fs").writeFileSync(process.env.UI_TRACE || "tools/controls.tsv", lines.join("\n") + "\n");
}
if (audit && !process.exitCode) require("./typography.cjs")(output);

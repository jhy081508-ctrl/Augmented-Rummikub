// Compose the pictures in docs from rendered previews. Requires @napi-rs/canvas.
// Generate --clip and --activation frames first, followed by scripts/preview.cjs for each.
const { createCanvas, loadImage, GlobalFonts } = require("@napi-rs/canvas");
const fs = require("node:fs");
const fonts = process.env.PREVIEW_FONTS;
if (fonts) for (const name of ["700", "900"]) GlobalFonts.registerFromPath(fonts + "/" + name + ".ttf", "D" + name);
const face = (weight) => (fonts ? "D" + weight : weight + " Malgun Gothic");
const back = "#0d1118", gap = 8;
const shot = (name) => loadImage(fs.readFileSync("tools/preview/" + name + ".png"));
function save(name, canvas) {
  fs.writeFileSync("docs/" + name + ".png", canvas.toBuffer("image/png"));
  console.log(name, canvas.width, canvas.height);
}
async function grid(name, shots, columns, w) {
  const images = await Promise.all(shots.map(shot));
  const h = Math.max(...images.map((i) => Math.round((i.height * w) / i.width)));
  const canvas = createCanvas(columns * (w + gap) + gap, Math.ceil(images.length / columns) * (h + gap) + gap);
  const ctx = canvas.getContext("2d");
  ctx.imageSmoothingQuality = "high";
  ctx.fillStyle = back;
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  images.forEach((im, i) =>
    ctx.drawImage(im, gap + (i % columns) * (w + gap), gap + Math.floor(i / columns) * (h + gap), w, (im.height * w) / im.width),
  );
  save(name, canvas);
}
// The seventeen relics of the awakened collection with their names.
async function awakened() {
  const sheet = await loadImage(fs.readFileSync("assets/original/legends.png"));
  const catalog = fs.readFileSync("CATALOG.md", "utf8");
  const ids = [...Array.from({ length: 14 }, (_, i) => "A" + (159 + i)), "C051", "C052", "C053"];
  const tints = { 골드: "#e6bf6f", 프리즘: "#cbb0df", 초월: "#e5a184" };
  const columns = 6, cell = 210, line = 226, cut = sheet.width / 4;
  const canvas = createCanvas(columns * cell + 24, Math.ceil(ids.length / columns) * line + 20), ctx = canvas.getContext("2d");
  ctx.imageSmoothingQuality = "high";
  ctx.fillStyle = back;
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.textAlign = "center";
  ids.forEach((id, i) => {
    const row = catalog.match(new RegExp("^\\| " + id + " \\|.*$", "m"))[0].split("|").map((s) => s.trim());
    const name = id[0] === "A" ? row[4] : row[3], tint = tints[row[2]];
    const last = i >= Math.floor(ids.length / columns) * columns;
    const shift = last ? ((columns - (ids.length % columns)) * cell) / 2 : 0;
    const cx = 12 + shift + (i % columns) * cell + cell / 2, y = 14 + Math.floor(i / columns) * line;
    const light = ctx.createRadialGradient(cx, y + 84, 0, cx, y + 84, 104);
    light.addColorStop(0, tint + "99");
    light.addColorStop(1, tint + "00");
    ctx.fillStyle = light;
    ctx.fillRect(cx - cell / 2, y - 14, cell, line);
    ctx.drawImage(sheet, (i % 4) * cut, Math.floor(i / 4) * cut, cut, cut, cx - 84, y, 168, 168);
    ctx.fillStyle = "#fff";
    ctx.font = "21px " + face("900");
    ctx.fillText(name, cx, y + 190, cell - 12);
    ctx.fillStyle = tint;
    ctx.font = "14px " + face("700");
    ctx.fillText(row[2] + (id[0] === "C" ? " 콜라보" : ""), cx, y + 209);
  });
  save("awakened", canvas);
}
async function activation() {
  await grid("effects", ["C052", "C051", "C053", "A161", "A162", "A163", "A160", "A166"]
    .map((id) => "act-" + id + "_pc"), 2, 816);
  await grid("activation-phones", ["C052", "A163", "C051", "verdict"]
    .map((id) => "act-" + id + "_iphone-portrait"), 4, 384);
  await grid("activation-landscape", ["C052", "A163", "A162", "A166"]
    .map((id) => "act-" + id + "_iphone-landscape"), 2, 844);
  await grid("activation-results", ["act-quiet_pc", "hit-A163_pc", "act-zero_pc", "act-unlock_pc"], 2, 816);
  await grid("activation-studio", ["act-sandbox_pc"], 1, 1280);
  const casts = [
    "hit-C038", "hit-reverseAll", "act-C051", "act-C052", "hit-release", "hit-C055",
    "hit-C056", "hit-C057", "hit-C058", "hit-C059", "hit-C060", "act-seals",
  ];
  await grid("signature-44", casts.map((id) => id + "_pc"), 3, 592);
  await grid("seals-44", ["act-seals_iphone-landscape", "hit-C055_iphone-landscape"], 1, 850);
  await awakened();
}
async function collabs() {
  await grid("time-skills", ["fx-companion-075_iphone-landscape"], 1, 1100);
  const names = ["fx-link-070", "fx-prism-272", "fx-judgment-094", "fx-judgment-363"];
  await grid("prism-43", names.map((name) => name + "_iphone-landscape"), 2, 760);
}
async function roomsAndShop() {
  await collabs();
  await rooms();
}
async function rooms() {
  await grid("room-bots", ["roomBots_iphone-landscape"], 1, 1100);
  await grid("orders", ["orders_iphone-landscape"], 1, 1100);
  await grid("shop", ["shop_pc"], 1, 1280);
}
// A before/after pair always uses the same room, aspect ratio and input state.
// Optional --before=... is a separate directory of 4.5 public renders.
async function comparison(before) {
  const scenes = [["lobby", "방 목록"], ["busy", "공용 테이블과 손패"], ["draft", "무료 증강 선택"], ["shop", "증강 상점"]];
  const w = 922, h = Math.round(w * 9/16), pad = 28, gutter = 18, header = 84, caption = 54;
  const canvas = createCanvas(2*w + 2*pad + gutter, header + scenes.length*(h+caption) + pad);
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = "#101820";
  ctx.fillRect(0,0,canvas.width,canvas.height);
  ctx.imageSmoothingQuality = "high";
  for (const [i, title] of ["4.5    변경 전", "4.6    변경 후"].entries()) {
    const x = pad+i*(w+gutter);
    ctx.fillStyle = i === 0 ? "#b8bdc3" : "#f1d194";
    ctx.font = "31px " + face("900");
    ctx.fillText(title, x, 52);
    ctx.fillRect(x,72,w,2);
  }
  ctx.textAlign = "right";
  ctx.font = "19px " + face("700");
  ctx.fillText("RUMMY CHAOS     /     UI PREVIEW", canvas.width-pad,52);
  ctx.textAlign = "left";
  for (const [i,[name, label]] of scenes.entries()) {
    const y = header + i*(h+caption);
    ctx.fillStyle = "#f1e8d5";
    ctx.font = "24px " + face("700");
    ctx.fillText("0" + (i+1) + "    " + label, pad, y+35);
    const key = name+"_pc";
    const old = await loadImage(fs.readFileSync(require("node:path").join(before, key+".png")));
    ctx.drawImage(old, pad, y+caption, w,h);
    ctx.drawImage(await shot(key), pad+w+gutter, y+caption, w,h);
  }
  save("ui-46",canvas);
}
async function main() {
  if (process.argv.includes("--collabs")) return collabs();
  if (process.argv.includes("--shop")) return roomsAndShop();
  if (process.argv.includes("--ui")) {
    const before = process.argv.find(x => x.startsWith("--before="))?.slice(9);
    if (before) await comparison(before);
    await rooms();
  } else {
    await activation();
    if (process.argv.includes("--activation")) return;
    await roomsAndShop();
  }
  const phone = (names, side) => names.map((n) => n + "_iphone-" + side);
  await grid("mobile", phone(["lobby", "meld", "draft", "skills"], "portrait"), 4, 440);
  await grid("landscape", phone(["lobby", "meld", "busy", "shop"], "landscape"), 2, 844);
  for (const [name, frame] of Object.entries({ lobby: "lobby", table: "busy", lab: "lab", closet: "closet", stickers: "stickers" }))
    await grid(name, [frame + "_pc"], 1, 1280);
}
main();

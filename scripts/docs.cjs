// Compose the pictures in docs from rendered previews. Requires @napi-rs/canvas.
// First: node scripts/ui.cjs --clip, node scripts/preview.cjs, then the same with --effects.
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
    ctx.fillText(name, cx, y + 190);
    ctx.fillStyle = tint;
    ctx.font = "14px " + face("700");
    ctx.fillText(row[2] + (id[0] === "C" ? " 콜라보" : ""), cx, y + 209);
  });
  save("awakened", canvas);
}
async function main() {
  const phone = (names, side) => names.map((n) => n + "_iphone-" + side);
  await grid("mobile", phone(["lobby", "meld", "draft", "skills"], "portrait"), 4, 440);
  await grid("landscape", phone(["lobby", "meld", "busy", "shop"], "landscape"), 2, 844);
  for (const [name, frame] of Object.entries({ lobby: "lobby", table: "busy", shop: "shop", lab: "lab", closet: "closet", stickers: "stickers" }))
    await grid(name, [frame + "_pc"], 1, 1280);
  await grid("effects", ["A159-050", "A161-050", "C051-075", "C052-075", "C053-075", "praise-060"].map((n) => "fx-" + n + "_pc"), 3, 640);
  await awakened();
}
main();

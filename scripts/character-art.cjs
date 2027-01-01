// Compile the supplied 1672x941 proof into a private, offline texture bank.
// No product IDs, no repainted numbers, no API calls. Coordinates are pixels,
// zero based, right/bottom exclusive. Nothing is changed in the source folder.
const fs = require("node:fs"), path = require("node:path"), assert = require("node:assert/strict");
const { pack } = require("./motion-pages.cjs");
const { writeSheet } = require("./texture-bank.cjs");
const series = require("./portrait-series.cjs");

const characters = [
  // key, name, rail, highlight, felt, shadow, cover bounds, tile center, two reaction bounds and labels
  ["gojo", "고죠 사토루", "9174CE", "DFD0FF", "392D5A", "151328", [10, 258], 283, [201, 391, "여유 만만"], [201, 396, "장난기"]],
  ["sukuna", "료멘 스쿠나", "BF484B", "FFACAB", "57272E", "21131C", [262, 496], 421, [405, 607, "비웃음"], [410, 604, "압도"]],
  ["guy", "마이트 가이", "458568", "ADECC4", "20473C", "0D211E", [500, 729], 557, [623, 817, "엄지 척"], [624, 817, "뭐라고?!"]],
  ["saitama", "사이타마", "BD8541", "FFE0AE", "4E3626", "211A19", [732, 969], 692, [831, 1019, "무념무상"], [835, 1019, "어라?"]],
  ["naruto", "나루토", "D57930", "FFCF92", "59301C", "241514", [972, 1201], 827, [1032, 1223, "활짝"], [1037, 1223, "집중"]],
  ["luffy", "루피", "BC5448", "FFBF99", "4D2332", "19192C", [1205, 1441], 962, [1235, 1442, "호탕한 웃음"], [1239, 1442, "깜짝!"]],
  ["tanjiro", "탄지로", "467CB0", "AADEFF", "203F5F", "101D30", [1443, 1666], 1098, [1456, 1655, "따뜻한 미소"], [1457, 1655, "결의"]],
];

function source(file) {
  const { PNG } = require("pngjs"), { createCanvas, ImageData } = require("@napi-rs/canvas");
  const image = PNG.sync.read(fs.readFileSync(file));
  const canvas = createCanvas(image.width, image.height);
  const pixels = new Uint8ClampedArray(image.data.buffer, image.data.byteOffset, image.data.length);
  canvas.getContext("2d").putImageData(new ImageData(pixels, image.width, image.height), 0, 0);
  return canvas;
}
function sheet(key, w, h, paint) {
  const canvas = paint && require("@napi-rs/canvas").createCanvas(w, h);
  const ctx = canvas && canvas.getContext("2d");
  if (ctx) {
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = "high";
  }
  function place(src, rect, x, y, width = rect[2], height = rect[3], radius = 0) {
    const [sx, sy, sw, sh] = rect;
    assert(sx >= 0 && sy >= 0 && sx + sw <= src.width && sy + sh <= src.height);
    assert(x >= 2 && y >= 2 && x + width <= w - 2 && y + height <= h - 2);
    const slot = { sheet: key, x, y, w: width, h: height };
    if (!ctx) return slot;
    ctx.save();
    // Only rounded panel corners lie outside the sticker. Keep the artist's
    // drawn border, expression marks, background and internal lighting.
    if (typeof radius === "function") {
      radius(ctx, x, y, width, height);
    } else if (radius) {
      ctx.beginPath();
      ctx.roundRect(x, y, width, height, radius);
      ctx.clip();
    }
    // Multi-stage texture sampling avoids aliasing on the 1024px originals.
    if (sw > 2.2 * width && key !== "charemotes") {
      let img = src, bounds = [sx, sy, sw, sh];
      while (bounds[2] > 2.2 * width) {
        const tmp = require("@napi-rs/canvas").createCanvas(Math.round(bounds[2]/2), Math.round(bounds[3]/2));
        tmp.getContext("2d").drawImage(img, ...bounds, 0, 0, tmp.width, tmp.height);
        img = tmp;
        bounds = [0, 0, tmp.width, tmp.height];
      }
      ctx.drawImage(img, ...bounds, x, y, width, height);
    } else ctx.drawImage(src, sx, sy, sw, sh, x, y, width, height);
    ctx.restore();
    return slot;
  }
  return { key, canvas, w, h, place, bytes: () => Buffer.from(ctx.getImageData(0, 0, w, h).data) };
}

function compose(input) {
  const art = source(path.join(input, "ensemble-original.png"));
  assert(art.width === 1672 && art.height === 941, "Use the original 1672x941 layout or update the UVs");
  const file = path.join(input, "gojo-reactions.png");
  const extra = fs.existsSync(file) ? source(file) : null;
  if (extra) assert(extra.width === 2 * extra.height, "Expected two square transparent reactions");
  return series.extend(layout(art, extra, true), series.sources(input, source), sheet, true, printMask);
}

function layout(art, extra, paint) {
  // Three banks have different lifetimes. A rack requests only the 7 small
  // portraits. Full cards enter the cache when the closet first needs them.
  const faces = sheet("charfaces", 840, 120, paint);
  const covers = sheet("charcovers", 1008, 772, paint);
  const emotes = sheet("charemotes", 848, extra ? 620 : 544, paint);
  const packs = characters.map(([id, name, rim, foil, felt, shadow, [left, right], mid, top, bottom], index) => {
    const hero = covers.place(art, [left, 15, right - left, 382], index % 4 * 252 + 2, Math.floor(index / 4) * 386 + 2, right - left, 382, 30);
    // The first printed numeral in the proof starts below row 849. The runtime
    // draws the actual value and suit from the match, even for 10 through 13.
    const mark = faces.place(art, [mid - 56, 736, 112, 113], 4 + index * 120, 3);
    const tiles = [{ id: "print_" + id, name: id === "gojo" ? "고죠 · 자수정" : name, art: mark, finish: "ink" }];
    const reactions = [top, bottom].map(([x1, x2, label], row) => {
      const j = index * 2 + row, h = row ? 123 : 130;
      const texture = emotes.place(art, [x1, row ? 561 : 420, x2 - x1, h], (j % 4) * 212 + 3, Math.floor(j / 4) * 136 + 3, x2 - x1, h, 24);
      return { name: label, art: texture };
    });
    return { key: "ink_" + id, name, rim, foil, felt, shadow, hero, tiles, reactions, commercialApproved: false };
  });
  const gojo = packs[0];
  const close = { ...gojo.hero, x: gojo.hero.x + 12, y: gojo.hero.y + 32, w: 224, h: 168 };
  gojo.tiles.push({ id: "print_gojo_night", name: "고죠 · 월야", art: close, finish: "window" });
  if (extra) {
    const prints = ["당황", "각성"].map((name, i) => {
      const icon = emotes.place(extra, [extra.height * i, 0, extra.height, extra.height], 426 + i * 212, 410, 206, 206);
      return { name, art: icon };
    });
    gojo.reactions.push(...prints);
    const eye = prints[1].art;
    const crop = { ...eye, x: eye.x + 25, y: eye.y + 14, w: 160, h: 154 };
    gojo.tiles.push({ id: "print_gojo_ice", name: "고죠 · 육안", art: crop, finish: "ice" });
  }
  return { sheets: [faces, emotes, covers], packs };
}

function luau(v) {
  if (Array.isArray(v)) return "{\n" + v.map(luau).join(",\n") + "\n}";
  if (v && typeof v === "object") return "{ " + Object.keys(v).map(k => k + " = " + luau(v[k])).join(", ") + " }";
  return JSON.stringify(v);
}

// Compile transparent ink once. In play, gold selection and ivory shading
// show through the same sprite without a client-side pixel pass.
function printMask(rgba) {
  const paper = [243, 225, 208];
  for (let i = 0; i < rgba.length; i += 4) {
    const coverage = Math.min(1, Math.max(0, (198 - rgba[i + 1]) / 100));
    if (!coverage || !rgba[i + 3]) { rgba.fill(0, i, i + 4); continue; }
    if (coverage === 1) continue;
    for (let k = 0; k < 3; k++) {
      const ink = (rgba[i + k] - paper[k] * (1 - coverage)) / coverage;
      rgba[i + k] = Math.round(Math.max(0, Math.min(255, ink)));
    }
    rgba[i + 3] = Math.round(rgba[i + 3] * coverage);
  }
}
function writeCatalog(dir, packs) {
  const exportDir = path.join(dir, "wardrobe");
  fs.mkdirSync(exportDir, { recursive: true });
  fs.writeFileSync(path.join(exportDir, "catalog.json"), JSON.stringify(packs, null, 2));
  fs.writeFileSync(path.join(dir, "src/shared/CharacterPacks.luau"), "-- Private preview. No sale authorizations.\nreturn " + luau(packs) + "\n");
}
// Rebuild only known UVs from a portable place. Never read or run any
// wardrobe code, ownership flags or sales settings from that place.
function restore(dir, textures) {
  const extra = textures.get("charemotes")[0].startsWith("848 620 ");
  const old = layout({ width: 1672, height: 941 }, extra && { width: 2, height: 1 }, false);
  const { sheets, packs } = series.extend(old, textures.has("charportraits") && series.sources(""), sheet, false);
  for (const { key, w, h } of sheets) {
    assert(textures.get(key)[0].startsWith(w + " " + h + " "), "unexpected artwork dimensions in " + key);
  }
  writeCatalog(dir, packs);
}

// Independent working files are optional and never copied into the Rojo
// hierarchy. Each RGBA rectangle is identical to what the renderer samples.
function exportSprites(exportDir) {
  const { PNG } = require("pngjs");
  const packs = JSON.parse(fs.readFileSync(path.join(exportDir, "catalog.json"), "utf8"));
  const sheets = new Map(["charfaces", "charcovers", "charemotes", ...series.keys].filter(key =>
    fs.existsSync(path.join(exportDir, key + ".png"))).map(key =>
    [key, PNG.sync.read(fs.readFileSync(path.join(exportDir, key + ".png")))]));
  for (const pack of packs) {
    assert(/^ink_[a-z]+$/.test(pack.key));
    const dir = path.join(exportDir, "characters", pack.key.slice(4));
    fs.mkdirSync(dir, { recursive: true });
    function copy(id, rect) {
      assert(/^[a-z_0-9]+$/.test(id));
      const sheet = sheets.get(rect.sheet);
      const { x, y, w: width, h: height } = rect;
      assert([x, y, width, height].every(Number.isInteger) && width > 0 && height > 0);
      assert(x >= 0 && y >= 0 && x + width <= sheet.width && y + height <= sheet.height);
      const data = Buffer.alloc(width * height * 4);
      for (let row = 0; row < height; row++) {
        const start = ((y + row) * sheet.width + x) * 4;
        sheet.data.copy(data, row * width * 4, start, start + width * 4);
      }
      const png = PNG.sync.write({ width, height, data });
      assert(PNG.sync.read(png).data.equals(data));
      fs.writeFileSync(path.join(dir, id + ".png"), png, { flag: "wx" });
    }
    copy("cover", pack.hero);
    for (const tile of pack.tiles) {
      copy("tile_" + tile.finish, tile.art);
      if (tile.joker) copy("tile_" + tile.finish + "_joker", tile.joker);
    }
    for (const profile of pack.profiles || []) copy(profile.id, profile.art);
    pack.reactions.forEach((item, i) => copy("emote_" + String(i + 1).padStart(2, "0"), item.art));
  }
}

function install(dir, input) {
  const { PNG } = require("pngjs");
  const { sheets, packs } = compose(input);
  const out = path.join(dir, "assets/packed");
  const exportDir = path.join(dir, "wardrobe");
  fs.mkdirSync(exportDir);
  for (const plate of sheets) {
    const { width, height } = plate.canvas;
    const data = plate.bytes();
    if (plate.key === "charfaces") printMask(data);
    const bytes = pack(data, 18);
    writeSheet(out, plate.key, width, height, bytes);
    fs.writeFileSync(path.join(exportDir, plate.key + ".png"), PNG.sync.write({ width, height, data }));
    console.error("Private texture", plate.key, width, height, bytes.length);
  }
  writeCatalog(dir, packs);
  exportSprites(exportDir);
}
module.exports = { compose, install, restore, exportSprites };

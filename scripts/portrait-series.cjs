// Offline UV layout for the artist's full-colour set. The printed 7 and suit
// never enter a playable tile. The bottom edge is a shared, transparent mask
// over the regular ivory face, so every suit and value stays live.
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");

const keys = ["charportraits", "charprofiles", "charexpressions", "charsleep"];
const prints = [
  // key, source, interior (x,y,width,height), eye line, monochrome x, goodnight index
  ["gojo", "gojo", 75, 166, 408, 462, 369, 38, 0],
  ["sukuna", "tiles", 263, 44, 195, 251, 142, 147, 1],
  ["jinwoo", "jinwoo", 94, 112, 831, 890, 406, 253, 2],
  ["guy", "tiles", 699, 43, 182, 253, 113, 360, 3],
  ["nightguy", "tiles", 907, 42, 185, 254, 146, 469, -1],
  ["saitama", "tiles", 1118, 42, 184, 254, 105, 576, 4],
  ["naruto", "tiles", 1326, 42, 180, 254, 114, 676, 5],
  ["luffy", "tiles", 24, 444, 201, 222, 509, 779, 6],
  ["tanjiro", "tiles", 254, 445, 193, 221, 519, 889, 7],
];
// Each row has its own non-uniform gutters. The left painted nameplates
// and every column reserved for later releases are outside these ranges.
const poses = {
  jinwoo: [0, 114, [260, 418, 590, 761, 927, 1153, 1330, 1536],
    ["침묵", "각성", "시선", "설마?", "일어나라", "커피 한 잔", "그림자 군단"]],
  gojo: [123, 238, [263, 415, 584, 753, 945, 1128, 1339, 1536],
    ["씨익", "폭소", "술식 발동", "진짜?", "육안", "허식 자", "무한대"]],
  sukuna: [248, 365, [254, 423, 570, 750, 916, 1121, 1342, 1536],
    ["흠", "하하하", "못 봐주겠군", "여유", "광소", "화염", "저주의 왕"]],
  guy: [375, 481, [263, 424, 584, 760, 934, 1119, 1253, 1404, 1536],
    ["진지", "최고!", "기합", "후우", "반짝", "호쾌", "도전장", "인정!"]],
  nightguy: [488, 596, [255, 414, 571, 739, 920, 1088, 1266, 1400, 1536],
    ["투지", "포효", "붉은 눈", "돌진", "한계 돌파", "팔문 개방", "붉은 증기", "밤가이"]],
  saitama: [603, 690, [290, 415, 555, 740, 926, 1060, 1227, 1369, 1536],
    ["멍", "하품", "글쎄", "진짜야?", "어?", "진심", "차 한 잔", "진심 펀치"]],
  naruto: [697, 793, [264, 416, 570, 731, 914, 1081, 1202, 1364, 1536],
    ["의기양양", "히히", "기합", "인술", "각성", "뭐야?!", "가자!", "차크라"]],
  luffy: [800, 902, [258, 420, 570, 720, 907, 1054, 1226, 1374, 1536],
    ["하하!", "좋았어", "에엑!", "배고파", "집중", "한 방", "밀짚모자", "니카"]],
  tanjiro: [907, 1016, [268, 430, 573, 759, 911, 1069, 1211, 1357, 1536],
    ["집중", "기합", "물의 호흡", "각성", "어라?!", "방긋", "전력", "물결"]],
};

function sources(input, read) {
  const root = path.join(input, "series");
  if (read && !fs.existsSync(root)) return;
  const images = {};
  for (const key of ["ensemble-emotes", "gojo", "jinwoo", "tiles", "goodnight"]) {
    const w = key === "jinwoo" ? 1024 : 1536;
    const h = key === "jinwoo" ? 1536 : 1024;
    const image = read ? read(path.join(root, key + ".png")) : { width: w, height: h };
    assert(image.width === w && image.height === h, "Unexpected original dimensions for " + key);
    images[key] = image;
  }
  return images;
}

function wave(ctx, x, y, w, h) {
  ctx.beginPath();
  ctx.moveTo(x, y + h * 0.17);
  ctx.quadraticCurveTo(x, y, x + w * 0.15, y);
  ctx.lineTo(x + w * 0.85, y);
  ctx.quadraticCurveTo(x + w, y, x + w, y + h * 0.17);
  ctx.lineTo(x + w, y + h * 0.85);
  ctx.bezierCurveTo(x + w * 0.88, y + h * 1.01, x + w * 0.63, y + h * 0.79, x + w * 0.24, y + h * 0.96);
  ctx.quadraticCurveTo(x, y + h * 1.06, x, y + h * 0.85);
  ctx.closePath();
  ctx.clip();
}

function extend(layout, images, sheet, paint, maskInk) {
  if (!images) return layout;
  const [faces, icons, emotes, sleep] = [
    sheet(keys[0], 896, 528, paint), sheet(keys[1], 992, 372, paint),
    sheet(keys[2], 1024, 1008, paint), sheet(keys[3], 656, 364, paint),
  ];
  const add = (id, name, rim, foil, felt, shadow) => layout.packs.push({
    key: "ink_" + id, name, rim, foil, felt, shadow, tiles: [], reactions: [], commercialApproved: false,
  });
  add("jinwoo", "성진우", "8863D3", "DAC9FF", "35265C", "151328");
  add("nightguy", "팔문 가이", "D34A3D", "FFB399", "611D28", "250F19");
  const packs = new Map(layout.packs.map(p => [p.key.slice(4), p]));
  let profileIndex = 0;
  function icon(img, rect) {
    const j = profileIndex++;
    return icons.place(img, rect, 2 + j % 8 * 124, 2 + Math.floor(j / 8) * 124, 120, 120, 26);
  }
  for (const [i, [id, file, x, y, w, h, eye, monoX, night]] of prints.entries()) {
    const pack = packs.get(id), src = images[file];
    const crop = (height, offset) => [x, Math.max(y, Math.min(y + h - height, Math.round(eye - offset * height))), w, height];
    const art = faces.place(src, crop(Math.round(w * 168 / 216), 0.43), 4 + i % 4 * 224, 4 + Math.floor(i / 4) * 176, 216, 168, wave);
    pack.order = i + 1;
    pack.originalReactions = pack.reactions.length;
    pack.tiles.unshift({id: "portrait_" + id, name: pack.name, art, finish: "portrait"});
    pack.profiles = [
      {id: "profile_" + id, name: pack.name, art: icon(src, crop(w, 0.43))},
      {id: "profile_" + id + "_seal", name: pack.name + " · 인장", art: icon(images.tiles, [monoX, 820, 93, 97])},
    ];
    if (!pack.hero) {
      const j = id === "jinwoo" ? 9 : 10;
      pack.hero = faces.place(src, [x, y, w, h], 4 + j % 4 * 224, 4 + Math.floor(j / 4) * 176, Math.round(w / h * 168), 168, 15);
      // Two new engraved faces share the last row. Sample the ink itself
      // so the selected/unselected ivory background stays continuous.
      const emblem = faces.place(images.tiles, [monoX, 820, 93, 97], id === "jinwoo" ? 678 : 790, 361);
      if (paint) {
        const ctx = faces.canvas.getContext("2d");
        const sample = ctx.getImageData(emblem.x, emblem.y, emblem.w, emblem.h);
        maskInk(sample.data);
        ctx.putImageData(sample, emblem.x, emblem.y);
      }
      pack.tiles.push({id: "print_" + id, name: pack.name + " · 인장", art: emblem, finish: "ink"});
    } else {
      pack.tiles[1].name = pack.name + " · 인장";
    }
    const [top, end, cuts, titles] = poses[id];
    assert(cuts.length === titles.length + 1);
    for (const [j, name] of titles.entries()) {
      const width = cuts[j + 1] - cuts[j], height = end - top;
      const scale = Math.min(124 / width, 108 / height, 1);
      const rect = emotes.place(images["ensemble-emotes"], [cuts[j], top, width, height],
        2 + j * 128, 2 + i * 112, Math.round(width * scale), Math.round(height * scale));
      pack.reactions.push({name, art: rect});
    }
    if (night >= 0) {
      const col = night % 4, row = Math.floor(night / 4);
      const rect = sleep.place(images.goodnight, [7 + col * 383.5, row ? 516 : 79, 373, row ? 418 : 415],
        3 + col * 164, 3 + row * 182, 158, 176, 23);
      pack.reactions.push({ name: "좀 잘게~", art: rect });
    }
  }
  const gojo = packs.get("gojo");
  for (const [j, name] of ["웃음", "여유", "허식 자", "육안", "옆모습"].entries()) {
    const left = [554,751,949,1142,1336][j];
    gojo.profiles.push({id: "profile_gojo_" + (j+1), name: "고죠 · " + name, art: icon(images.gojo, [left, 45, 175, 172])});
  }
  // The sunglasses tile is a single alternate face from the proof. Never
  // include its printed lower mark. The game owns the purple joker glyph.
  gojo.tiles[0].joker = icons.place(images.gojo, [1391, 529, 114, 90], 870, 252, 120, 94, wave);
  layout.sheets.push(faces, icons, emotes, sleep);
  return layout;
}
module.exports = { keys, sources, extend };

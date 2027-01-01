// Optional, approximate layout and animation preview. The Luau fixture emits the actual widget tree.
// Requires @napi-rs/canvas and Node 24+. No interaction with a running Studio.
const { createCanvas, ImageData, GlobalFonts } = require("@napi-rs/canvas");
const fs = require("node:fs");
const cp = require("node:child_process");
// Optional: PREVIEW_FONTS=folder with latin.ttf, 500.ttf, 700.ttf and 900.ttf. Otherwise Windows fonts are used.
const fontDir = process.env.PREVIEW_FONTS;
if (fontDir) {
  for (const name of ["latin", "500", "700", "900"]) GlobalFonts.registerFromPath(fontDir + "/" + name + ".ttf", "P" + name);
}
// RAW_SLICES=1 draws nine-slice corners as if UIScale did not shrink them. Both ways must look right.
const rawSlices = !!process.env.RAW_SLICES;
const worker = process.argv.includes("--batch");
const out = "tools/preview/";
let ctx,
  W,
  H,
  level = 0,
  canvas,
  shot,
  inset = false,
  safeX = 0,
  safeY = 0,
  corner = 0,
  buttons = 0,
  unscale = 1,
  imgs = {},
  issues = [];
const style = (v) => (v ? "#" + v : "#000000");
function unwind() {
  while (level > 0) {
    ctx.restore();
    level--;
  }
}
// Stand-in for the Roblox buttons that an experience cannot remove: the logo on every
// device, on a desktop also the pill with the menu, the chat and other icons.
function systemButton() {
  if (!corner) return;
  const desktop = buttons >= 150;
  ctx.save();
  ctx.translate(safeX, safeY);
  ctx.scale(1 / corner, 1 / corner);
  ctx.fillStyle = "rgba(18,18,21,.82)";
  ctx.beginPath();
  ctx.roundRect(desktop ? 9 : 14, desktop ? 10 : 7, 44, 44, 22);
  if (desktop) ctx.roundRect(61, 10, buttons - 69, 44, 22);
  ctx.fill();
  ctx.strokeStyle = "#fff";
  ctx.lineWidth = 2;
  if (desktop) {
    for (const y of [25, 32, 39]) ctx.strokeRect(77, y, 21, 0.1);
    ctx.beginPath();
    ctx.roundRect(121, 23, 21, 15, 3);
    ctx.moveTo(128, 38);
    ctx.lineTo(131, 42);
    ctx.lineTo(135, 38);
    ctx.stroke();
  }
  ctx.translate(desktop ? 31 : 36, desktop ? 32 : 29);
  ctx.rotate(0.26);
  ctx.fillStyle = "#fff";
  ctx.fillRect(-9, -9, 18, 18);
  ctx.fillStyle = "#222";
  ctx.fillRect(-3, -3, 6, 6);
  ctx.restore();
}
function finish() {
  if (!canvas) return;
  unwind();
  if (inset) ctx.restore();
  inset = false;
  systemButton();
  fs.mkdirSync("tools/preview", { recursive: true });
  if (shot.startsWith("clipfx") || shot.startsWith("clipcut-")) {
    fs.writeFileSync(out + shot + ".webp", canvas.toBuffer("image/webp", 75));
  } else if (shot.startsWith("clip")) {
    const small = createCanvas(960, 540);
    small.getContext("2d").drawImage(canvas, 0, 0, 960, 540);
    fs.writeFileSync(out + shot + ".webp", small.toBuffer("image/webp", 82));
  }
  if (!shot.startsWith("clip") || parseInt(shot.slice(4)) % 6 === 0)
    fs.writeFileSync("tools/preview/" + shot + ".png", canvas.toBuffer("image/png"));
  canvas = null;
}
function frame(p) {
  finish();
  shot = p[1];
  // Logical units at 2x the physical pixels of the simulated device.
  const width = shot.startsWith("clipfx") ? 800 :
    (shot.startsWith("clipcut-") && shot.endsWith("iphone-portrait")) ? 560 : 960;
  const px = shot.startsWith("clip") ? width / +p[2] : 2 * (+p[6] || 1);
  unscale = rawSlices ? 1 / (+p[6] || 1) : 1;
  safeX = +p[4] || 0;
  safeY = +p[5] || 0;
  buttons = +p[7] || 0;
  corner = buttons > 0 ? +p[6] : 0;
  W = +p[2];
  H = +p[3];
  canvas = createCanvas(Math.round(W * px), Math.round(H * px));
  ctx = canvas.getContext("2d");
  ctx.scale(px, px);
  if (!shot.startsWith("swatch-")) {
    ctx.fillStyle = "#091921";
    ctx.fillRect(0, 0, W, H);
  }
  level = 0;
}
function render(p) {
  const depth = +p[1],
    name = p[2],
    x = +p[3],
    y = +p[4],
    w = +p[5],
    h = +p[6],
    r = Math.min(w / 2, h / 2, +p[10]);
  while (level > depth) {
    ctx.restore();
    level--;
  }
  ctx.save();
  level++;
  const zoom = Number(p[30]) || 1;
  ctx.translate(x - w * zoom * Number(p[31]), y - h * zoom * Number(p[32]));
  ctx.scale(zoom, zoom);
  ctx.translate(w / 2, h / 2);
  ctx.rotate((Math.PI * +p[7]) / 180);
  ctx.translate(-w / 2, -h / 2);
  ctx.beginPath();
  ctx.roundRect(0, 0, w, h, r);
  if (+p[9] < 1) {
    ctx.globalAlpha = 1 - p[9];
    ctx.fillStyle = style(p[8]);
    if (p[20] || p[22]) {
      let angle = (+p[21] * Math.PI) / 180,
        dx = Math.cos(angle),
        dy = Math.sin(angle),
        len = (Math.abs(dx * w) + Math.abs(dy * h)) / 2;
      let gx = w * (0.5 + Number(p[28] || 0)),
        gy = h * (0.5 + Number(p[29] || 0));
      let g = ctx.createLinearGradient(gx - dx * len, gy - dy * len, gx + dx * len, gy + dy * len);
      for (let pair of (p[22] || p[20]).split(",")) {
        let [k, v] = pair.split(":");
        g.addColorStop(
          +k,
          p[22]
            ? style(p[8]) +
                Math.round(255 * (1 - v))
                  .toString(16)
                  .padStart(2, "0")
            : style(v),
        );
      }
      ctx.fillStyle = g;
    }
    ctx.fill();
    ctx.globalAlpha = 1;
  }
  if (+p[12] > 0 && p[33] !== "Contextual") {
    ctx.lineWidth = +p[12];
    ctx.globalAlpha = 1 - p[13];
    ctx.strokeStyle = style(p[11]);
    ctx.stroke();
    ctx.globalAlpha = 1;
  }
  if (p[23] === "true") ctx.clip();
  if (p[27] === "ImageLabel") {
    let [key, index, corner] = name.split("_"),
      im = imgs[key];
    if (key.startsWith("film") && process.env.PREVIEW_MOTION) {
      const id = key + "_" + index;
      if (!imgs[id]) {
        const { width, height, rgba } = require("./preview-film.cjs")(process.env.PREVIEW_MOTION, key.slice(4), Number(index));
        const still = createCanvas(width, height);
        still.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(rgba), width, height), 0, 0);
        imgs[id] = still;
      }
      im = imgs[id];
      p = p.slice();
      if (corner === "ambient") {
        const scale = Math.max(w / im.width, h / im.height);
        p[37] = (im.width - w / scale) / 2; p[38] = (im.height - h / scale) / 2;
        p[39] = w / scale; p[40] = h / scale;
      } else p[37] = "";
    }
    if (!im) return;
    ctx.globalAlpha = 1 - p[24];
    if (key.startsWith("char") || key.startsWith("film")) {
      if (r > 0) ctx.clip();
      part(im, p, w, h);
    } else if (key === "medals" || key === "tokens" || key === "crests" || key === "salon" || key === "chrome" || key === "stage" || key === "letters" || key === "activation" || key === "signatures" || key === "cutins" || key === "finale" || key.startsWith("portrait") || key === "wordmark") part(im, p, w, h);
    else if (+index) {
      let cols = key === "inlay" || key === "gilding" ? 3 : 4,
        sw = im.width / cols,
        i = index - 1;
      let sx = (i % cols) * sw + 1,
        sy = Math.floor(i / cols) * sw + 1,
        cell = sw - 2;
      if (corner) {
        cell *= 0.5;
        sy += cell;
        if (corner === "right") sx += cell;
      }
      if (corner) {
        const cut = createCanvas(w, h),
          local = cut.getContext("2d");
        local.drawImage(im, sx, sy, cell, cell, 0, 0, w, h);
        const reversed = corner === "right";
        let g = local.createLinearGradient(reversed ? w : 0, h, reversed ? 0 : w, 0);
        for (let pair of p[22].split(",")) {
          let [t, v] = pair.split(":");
          g.addColorStop(+t, "rgba(255,255,255," + (1 - v) + ")");
        }
        local.globalCompositeOperation = "destination-in";
        local.fillStyle = g;
        local.fillRect(0, 0, w, h);
        ctx.drawImage(cut, 0, 0);
      } else ctx.drawImage(im, sx, sy, cell, cell, 0, 0, w, h);
    } else {
      let s = Math.max(w / im.width, h / im.height);
      const cut = createCanvas(Math.ceil(w), Math.ceil(h)),
        local = cut.getContext("2d");
      local.drawImage(im, (im.width - w / s) / 2, (im.height - h / s) / 2, w / s, h / s, 0, 0, w, h);
      if (p[22]) {
        const g = local.createLinearGradient(0, 0, 0, h);
        for (let pair of p[22].split(",")) {
          let [t, v] = pair.split(":");
          g.addColorStop(+t, "rgba(255,255,255," + (1 - v) + ")");
        }
        local.globalCompositeOperation = "destination-in";
        local.fillStyle = g;
        local.fillRect(0, 0, w, h);
      }
      ctx.drawImage(cut, 0, 0);
    }
    ctx.globalAlpha = 1;
  }
  if (p[14]) {
    let str = p[14],
      size = +p[15],
      weight = p[17] === "GothamBlack" ? 900 : p[17] === "GothamMedium" ? 400 : 700;
    ctx.font = fontDir
      ? size + "px " + "P" + (weight === 400 ? 500 : weight) + ',"Noto Color Emoji"'
      : weight + " " + size + 'px "' + (weight === 900 ? "Arial Black" : "Arial") + '","Malgun Gothic"';
    ctx.textAlign = (p[18] || "left").toLowerCase();
    ctx.textBaseline = "middle";
    ctx.fillStyle = style(p[16]);
    const font = ctx.font.replace(/[\d.]+px/, "@px");
    const lines = str.split("|");
    const scaled = p[34] === "true",
      least = +p[35] || 8;
    let rows = [];
    const measure = (t) => ctx.measureText(t).width;
    const wrap = () => {
      rows = [];
      for (let line of lines) {
        if (p[19] !== "true" && !scaled) {
          rows.push(line);
          continue;
        }
        let row = "";
        for (let word of line.split(/(?<= )/)) {
          if (row && measure(row + word.trimEnd()) > w + 0.5) {
            rows.push(row);
            row = "";
          }
          for (let char of word) {
            if (measure(row + char) > w + 0.5) {
              rows.push(row);
              row = char;
            } else row += char;
          }
        }
        rows.push(row);
      }
    };
    wrap();
    while (scaled && size > least && rows.length * size * 1.15 > h + 1) {
      size -= 0.5;
      ctx.font = font.replace("@px", size + "px");
      wrap();
    }
    if (p[19] !== "true" && !scaled) {
      let line = rows[0];
      if (measure(line) > w + 3) {
        issues.push([shot, "width", Math.round(measure(line) - w), line]);
        while (line.length > 1 && measure(line + "…") > w) line = line.slice(0, -1);
        rows[0] = line + "…";
      }
    }
    let lh = size * 1.15;
    if (rows.length * lh > h + 2) issues.push([shot, "height", Math.ceil(rows.length * lh - h), str]);
    let start = p[25] === "Top" ? 0 : (h - rows.length * lh) / 2;
    const at = ctx.textAlign === "center" ? w / 2 : ctx.textAlign === "right" ? w : 0;
    ctx.globalAlpha = 1 - (+p[36] || 0);
    if (p[33] === "Contextual") {
      ctx.lineJoin = "round";
      ctx.lineWidth = 2 * p[12];
      ctx.strokeStyle = style(p[11]);
      rows.forEach((t, i) => ctx.strokeText(t, at, start + (i + 0.5) * lh));
    }
    rows.forEach((t, i) => ctx.fillText(t, at, start + (i + 0.5) * lh));
    ctx.globalAlpha = 1;
  }
}
// Interface parts: tint, then plain stretch or nine slices as Roblox draws them.
const tinted = new Map();
// UIGradient over an image: vertical or angled colour and transparency stops.
function washed(im, p, w, h) {
  const k = 3, cut = createCanvas(Math.max(1, Math.ceil(w * k)), Math.max(1, Math.ceil(h * k))), c = cut.getContext("2d");
  c.scale(cut.width / w, cut.height / h);
  const main = ctx, colors = p[20], fades = p[22];
  p = p.slice(); p[20] = p[22] = "";
  ctx = c;
  const alpha = main.globalAlpha;
  part(im, p, w, h);
  const a = (+p[21] * Math.PI) / 180, dx = Math.cos(a), dy = Math.sin(a), len = (Math.abs(dx * w) + Math.abs(dy * h)) / 2;
  const gx = w * (0.5 + Number(p[28] || 0)), gy = h * (0.5 + Number(p[29] || 0));
  const fill = () => c.createLinearGradient(gx - dx * len, gy - dy * len, gx + dx * len, gy + dy * len);
  const stops = (list) => list.split(",").map((s) => s.split(":"));
  if (colors) {
    const mask = createCanvas(cut.width, cut.height), m = mask.getContext("2d");
    m.drawImage(cut, 0, 0);
    const g = fill();
    for (const [t, v] of stops(colors)) g.addColorStop(+t, "#" + v);
    c.globalCompositeOperation = "multiply";
    c.fillStyle = g;
    c.fillRect(0, 0, w, h);
    c.globalCompositeOperation = "destination-in";
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.drawImage(mask, 0, 0);
    c.scale(cut.width / w, cut.height / h);
  }
  if (fades) {
    const g = fill();
    for (const [t, v] of stops(fades)) g.addColorStop(+t, "rgba(0,0,0," + (1 - v) + ")");
    c.globalCompositeOperation = "destination-in";
    c.fillStyle = g;
    c.fillRect(0, 0, w, h);
  }
  ctx = main;
  ctx.globalAlpha = alpha;
  ctx.drawImage(cut, 0, 0, w, h);
}
function part(im, p, w, h) {
  if (p[20] || p[22]) return washed(im, p, w, h);
  const whole = p[37] === "";
  const [sx, sy, sw, sh] = whole ? [0, 0, im.width, im.height] : [+p[37], +p[38], +p[39], +p[40]];
  const color = p[43] && p[43] !== "ffffff" ? p[43] : "";
  let src = im, ox = sx, oy = sy;
  if (color) {
    const id = [p[2], sx, sy, sw, sh, color].join();
    if (!tinted.has(id)) {
      const t = createCanvas(sw, sh), c = t.getContext("2d");
      c.drawImage(im, sx, sy, sw, sh, 0, 0, sw, sh);
      c.globalCompositeOperation = "multiply";
      c.fillStyle = "#" + color;
      c.fillRect(0, 0, sw, sh);
      c.globalCompositeOperation = "destination-in";
      c.drawImage(im, sx, sy, sw, sh, 0, 0, sw, sh);
      tinted.set(id, t);
    }
    src = tinted.get(id); ox = oy = 0;
  }
  if (!p[41]) return ctx.drawImage(src, ox, oy, sw, sh, 0, 0, w, h);
  const [l, t, r, b] = p[41].split(",").map(Number), k = +p[42] * unscale;
  const cut = createCanvas(Math.max(1, Math.ceil(w * 3)), Math.max(1, Math.ceil(h * 3))), c = cut.getContext("2d");
  c.imageSmoothingQuality = "high";
  const X = [0, l, r, sw], Y = [0, t, b, sh];
  const U = [0, l * k, w - (sw - r) * k, w].map((v) => Math.round(v * 3)), V = [0, t * k, h - (sh - b) * k, h].map((v) => Math.round(v * 3));
  for (let i = 0; i < 3; i++)
    for (let j = 0; j < 3; j++)
      if (U[i + 1] > U[i] && V[j + 1] > V[j]) c.drawImage(src, ox + X[i], oy + Y[j], X[i + 1] - X[i], Y[j + 1] - Y[j], U[i], V[j], U[i + 1] - U[i], V[j + 1] - V[j]);
  ctx.drawImage(cut, 0, 0, w, h);
}
function drawBatch() {
  const lines = fs.readFileSync(0, "utf8").split("\n");
  // Render the exact packed pixels from the shipped atlases.
  const dir = process.env.PREVIEW_ATLAS || "assets/packed";
  const packed = (key) => fs.readFileSync(dir + "/" + key + ".txt", "utf8");
  for (let f of fs.readdirSync(dir).filter((f) => /^[a-z][a-z0-9]*\.txt$/.test(f))) {
    const key = f.split(".")[0];
    const [w, h, n] = packed(key).split(" ").map(Number);
    const data = Buffer.from(
      Array.from({ length: n }, (_, i) => packed(key + "_" + (i + 1))).join(""),
      "base64",
    );
    const rgba = require("./pixel-codec.cjs").unpackSheet(data, packed(key));
    let im = createCanvas(w, h);
    im.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(rgba), w, h), 0, 0);
    imgs[key] = im;
  }
  // The reel advances only the real Luau effects. Its tile and seat tree
  // is stationary within a cue. Render that part once per worker and cue.
  let frozen, key, reuse = false;
  for (let line of lines) {
    let p = line.split("\t");
    if (p[0] === "FRAME") {
      frame(p);
      reuse = !!p[8] && p[8] === key && !!frozen;
      key = p[8];
    }
    if (p[0] === "FX" && key && canvas) {
      unwind();
      if (reuse) ctx.putImageData(frozen, 0, 0);
      else frozen = ctx.getImageData(0, 0, canvas.width, canvas.height);
      reuse = false;
    }
    if (p[0] === "SAFE" && canvas) {
      unwind();
      ctx.save();
      ctx.translate(safeX, safeY);
      inset = true;
    }
    if (p[0] === "F" && canvas && !reuse) render(p);
  }
  finish();
  console.log(JSON.stringify(issues));
}
// Each canvas keeps a native display list. Bound peak memory even when
// capturing long sequences on machines with limited texture memory.
function main() {
  const input = fs.readFileSync("tools/frames.tsv", "utf8").replaceAll("\r", "");
  const names = process.argv.slice(2);
  const frames = input
    .split(/(?=^FRAME\t)/m)
    .filter(
      (f) =>
        f.startsWith("FRAME\t") && (!names.length || names.some((name) => f.split("\t", 2)[1].includes(name))),
    );
  if (!frames.length) throw Error("No matching frames. Run scripts/ui.cjs with --dump or --clip.");
  const animation = frames.map((f) => f.split("\t", 2)[1]).filter((s) => s.startsWith("clip"));
  const batch = animation.length ? 12 : 3;
  for (let i = 0; i < frames.length; i += batch) {
    let logs = cp.execFileSync(process.execPath, [__filename, "--batch"], {
      input: frames.slice(i, i + batch).join(""),
      encoding: "utf8",
      windowsHide: true,
    });
    issues.push(...JSON.parse(logs));
    if (i % 30 === 0) console.log(i + 1, "/", frames.length);
  }
  fs.writeFileSync("tools/overflow.json", JSON.stringify(issues, null, 2));
  if (animation.length === 168 || (animation.length && animation.every((name) => name.startsWith("clipfx")))) {
    const webp = require("./webp.cjs");
    fs.writeFileSync(
      out + (animation[0].startsWith("clipfx") ? "activation.webp" : "combos.webp"),
      webp(
        animation.map((f) => fs.readFileSync(out + f + ".webp")),
        animation[0].startsWith("clipfx") ? 800 : 960,
        animation[0].startsWith("clipfx") ? 450 : 540,
        50,
      ),
    );
  }
  console.log("text overflow", issues.length, issues.slice(0, 6));
  if (issues.length) process.exitCode = 1;
}
if (worker) drawBatch();
else main();

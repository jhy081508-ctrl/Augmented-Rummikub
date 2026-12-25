// Optional, approximate layout and animation preview. The Luau fixture emits the actual widget tree.
// Requires @napi-rs/canvas and Node 24+. No interaction with a running Studio.
const { createCanvas, ImageData } = require("@napi-rs/canvas");
const fs = require("node:fs");
const cp = require("node:child_process");
const worker = process.argv.includes("--batch");
const zlib = require("node:zlib");
const out = "tools/preview/";
let ctx,
  W,
  H,
  level = 0,
  canvas,
  shot,
  imgs = {},
  issues = [];
const style = (v) => (v ? "#" + v : "#000000");
function finish() {
  if (!canvas) return;
  fs.mkdirSync("tools/preview", { recursive: true });
  if (shot.startsWith("clip")) {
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
  W = +p[2];
  H = +p[3];
  canvas = createCanvas(W, H);
  ctx = canvas.getContext("2d");
  ctx.fillStyle = "#091921";
  ctx.fillRect(0, 0, W, H);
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
  if (+p[12] > 0) {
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
    if (!im) return;
    ctx.globalAlpha = 1 - p[24];
    if (+index) {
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
      ctx.drawImage(im, (im.width - w / s) / 2, (im.height - h / s) / 2, w / s, h / s, 0, 0, w, h);
    }
    ctx.globalAlpha = 1;
  }
  if (p[14]) {
    let str = p[14],
      size = +p[15],
      weight = p[17] === "GothamBlack" ? 900 : p[17] === "GothamMedium" ? 400 : 700;
    ctx.font = weight + " " + size + 'px "' + (weight === 900 ? "Arial Black" : "Arial") + '","Malgun Gothic"';
    ctx.textAlign = (p[18] || "left").toLowerCase();
    ctx.textBaseline = "middle";
    ctx.fillStyle = style(p[16]);
    let rows = [],
      measure = (t) => ctx.measureText(t).width;
    for (let line of str.split("|")) {
      if (p[19] === "true") {
        let row = "";
        for (let char of line) {
          if (measure(row + char) > w + 0.5) {
            rows.push(row);
            row = char;
          } else row += char;
        }
        rows.push(row);
      } else {
        if (measure(line) > w + 3) {
          issues.push([shot, "width", Math.round(measure(line) - w), line]);
          while (line.length > 1 && measure(line + "…") > w) line = line.slice(0, -1);
          line += "…";
        }
        rows.push(line);
      }
    }
    let lh = size * 1.15;
    if (rows.length * lh > h + 2) issues.push([shot, "height", Math.ceil(rows.length * lh - h), str]);
    let start = p[25] === "Top" ? 0 : (h - rows.length * lh) / 2;
    rows.forEach((t, i) =>
      ctx.fillText(
        t,
        ctx.textAlign === "center" ? w / 2 : ctx.textAlign === "right" ? w : 0,
        start + (i + 0.5) * lh,
      ),
    );
  }
}
function drawBatch() {
  const lines = fs.readFileSync(0, "utf8").split("\n");
  // Render the exact packed pixels from the shipped atlases.
  const packed = (key) => fs.readFileSync("assets/packed/" + key + ".txt", "utf8");
  for (let f of fs.readdirSync("assets/packed").filter((f) => /^[a-z]+\.txt$/.test(f))) {
    const key = f.split(".")[0];
    const [w, h, n] = packed(key).split(" ").map(Number);
    const data = Buffer.from(
      Array.from({ length: n }, (_, i) => packed(key + "_" + (i + 1))).join(""),
      "base64",
    );
    const rgba = zlib.zstdDecompressSync(data);
    let im = createCanvas(w, h);
    im.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(rgba), w, h), 0, 0);
    imgs[key] = im;
  }
  for (let line of lines) {
    let p = line.split("\t");
    if (p[0] === "FRAME") frame(p);
    if (p[0] === "F" && canvas) render(p);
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
  for (let i = 0; i < frames.length; i += 3) {
    let logs = cp.execFileSync(process.execPath, [__filename, "--batch"], {
      input: frames.slice(i, i + 3).join(""),
      encoding: "utf8",
      windowsHide: true,
    });
    issues.push(...JSON.parse(logs));
    if (i % 30 === 0) console.log(i + 1, "/", frames.length);
  }
  fs.writeFileSync("tools/overflow.json", JSON.stringify(issues, null, 2));
  if (animation.length === 96) {
    const webp = require("./webp.cjs");
    fs.writeFileSync(
      out + "combos.webp",
      webp(
        animation.map((f) => fs.readFileSync(out + f + ".webp")),
        960,
        540,
        50,
      ),
    );
  }
  console.log("text overflow", issues.length, issues.slice(0, 6));
  if (issues.length) process.exitCode = 1;
}
if (worker) drawBatch();
else main();

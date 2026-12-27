// Draws parts at three times their size, scales them down and packs them tightly.
const { createCanvas } = require("@napi-rs/canvas");
const K = 3;

function list() {
  const items = [];
  return { items, add: (name, w, h, slice, draw, extra) => items.push({ name, w, h, slice, draw, extra }) };
}

// Each item goes into the free rectangle that leaves the shortest leftover side.
function place(items, width, height) {
  const gap = 4; // clear pixels stop neighbours from bleeding in
  let free = [{ x: 2, y: 2, w: width - 2, h: height - 2 }];
  const spots = new Map();
  for (const it of items) {
    const w = it.w + gap, h = it.h + gap;
    let best = null, score = Infinity;
    for (const f of free)
      if (f.w >= w && f.h >= h) {
        const s = Math.min(f.w - w, f.h - h) + f.y * 0.05;
        if (s < score) (best = f), (score = s);
      }
    if (!best) return null;
    const r = { x: best.x, y: best.y, w, h };
    spots.set(it.name, r);
    const next = [];
    for (const f of free) {
      if (r.x >= f.x + f.w || r.x + r.w <= f.x || r.y >= f.y + f.h || r.y + r.h <= f.y) {
        next.push(f);
        continue;
      }
      if (r.x > f.x) next.push({ x: f.x, y: f.y, w: r.x - f.x, h: f.h });
      if (r.x + r.w < f.x + f.w) next.push({ x: r.x + r.w, y: f.y, w: f.x + f.w - r.x - r.w, h: f.h });
      if (r.y > f.y) next.push({ x: f.x, y: f.y, w: f.w, h: r.y - f.y });
      if (r.y + r.h < f.y + f.h) next.push({ x: f.x, y: r.y + r.h, w: f.w, h: f.y + f.h - r.y - r.h });
    }
    const inside = (a, b) => a.x >= b.x && a.y >= b.y && a.x + a.w <= b.x + b.w && a.y + a.h <= b.y + b.h;
    free = next.filter((a, i) => !next.some((b, j) => i !== j && inside(a, b) && (i > j || !inside(b, a))));
  }
  return spots;
}

// Try several orders and keep the shortest sheet. The seed keeps builds identical.
function arrange(name, items, width, height) {
  let seed = 7;
  const dice = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const base = items.slice().sort((a, b) => Math.max(b.w, b.h) - Math.max(a.w, a.h) || b.w * b.h - a.w * a.h);
  let best = null, low = Infinity;
  for (let i = 0; i < 70; i++) {
    const order = i ? base.map((it, k) => [k + dice() * (2 + (i % 13)), it]).sort((a, b) => a[0] - b[0]).map((e) => e[1]) : base;
    const spots = place(order, width, height);
    if (!spots) continue;
    const bottom = Math.max(...items.map((it) => spots.get(it.name).y + it.h));
    if (bottom < low) (best = spots), (low = bottom);
  }
  if (!best) throw Error("Parts do not fit on " + name);
  return best;
}

function pack(name, items, width = 1024, height = 1024) {
  const spots = arrange(name, items, width, height);
  const out = createCanvas(width, height), oc = out.getContext("2d");
  oc.imageSmoothingEnabled = true;
  oc.imageSmoothingQuality = "high";
  const map = {};
  let used = 0;
  for (const it of items) {
    const { x, y } = spots.get(it.name);
    const im = createCanvas(it.w * K, it.h * K), c = im.getContext("2d");
    c.scale(K, K);
    it.draw(c);
    // Two halvings keep fine gold lines smooth.
    const mid = createCanvas(Math.round(it.w * 1.5), Math.round(it.h * 1.5)), m = mid.getContext("2d");
    m.imageSmoothingEnabled = true;
    m.imageSmoothingQuality = "high";
    m.drawImage(im, 0, 0, mid.width, mid.height);
    oc.drawImage(mid, x, y, it.w, it.h);
    map[it.name] = [x, y, it.w, it.h, ...(it.slice || [])];
    used += it.w * it.h;
  }
  const bottom = Math.max(...items.map((it) => spots.get(it.name).y + it.h));
  console.log(name, items.length, "parts,", Math.round((used * 100) / (width * height)) + "% filled, height", bottom);
  return { canvas: out, map, bottom };
}

module.exports = { list, pack };

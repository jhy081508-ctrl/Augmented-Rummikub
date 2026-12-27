// Small sculpting engine: a flat mask becomes a lit metal, enamel or ivory relief.
const { createCanvas, ImageData } = require("@napi-rs/canvas");
const rgb = (h) => [0, 2, 4].map((i) => parseInt(h.slice(i + (h[0] === "#"), i + 2 + (h[0] === "#")), 16));
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const hexa = (h, a) => "rgba(" + rgb(h).join(",") + "," + a + ")";

function ramp(stops) {
  const list = stops.map(([t, h]) => [t, rgb(h)]);
  return (v) => {
    v = clamp(v);
    for (let i = 1; i < list.length; i++)
      if (v <= list[i][0]) return mix(list[i - 1][1], list[i][1], (v - list[i - 1][0]) / (list[i][0] - list[i - 1][0]));
    return list[list.length - 1][1];
  };
}

// Exact squared distance transform (Felzenszwalb and Huttenlocher), separable.
function edt(grid, w, h) {
  const n = Math.max(w, h),
    f = new Float64Array(n),
    v = new Int32Array(n),
    z = new Float64Array(n + 1);
  const pass = (len, read, write) => {
    for (let q = 0; q < len; q++) f[q] = read(q);
    let k = 0;
    v[0] = 0;
    z[0] = -1e20;
    z[1] = 1e20;
    for (let q = 1; q < len; q++) {
      let s;
      do {
        const r = v[k];
        s = (f[q] + q * q - f[r] - r * r) / (2 * q - 2 * r);
      } while (s <= z[k] && --k > -1);
      k++;
      v[k] = q;
      z[k] = s;
      z[k + 1] = 1e20;
    }
    k = 0;
    for (let q = 0; q < len; q++) {
      while (z[k + 1] < q) k++;
      write(q, (q - v[k]) ** 2 + f[v[k]]);
    }
  };
  for (let x = 0; x < w; x++) pass(h, (q) => grid[q * w + x], (q, d) => (grid[q * w + x] = d));
  for (let y = 0; y < h; y++) pass(w, (q) => grid[y * w + q], (q, d) => (grid[y * w + q] = d));
  return grid;
}

function distances(mask, w, h, inside) {
  const g = new Float64Array(w * h);
  for (let i = 0; i < g.length; i++) g[i] = mask[i * 4 + 3] > 127 === inside ? 1e12 : 0;
  edt(g, w, h);
  for (let i = 0; i < g.length; i++) g[i] = Math.sqrt(g[i]);
  return g;
}

const ramps = {
  // Aged brass, pewter, violet gilt and red gold: worn metals rather than polished toys.
  gold: ramp([[0, "1d1207"], [0.2, "553916"], [0.42, "94702f"], [0.6, "c8a255"], [0.78, "ead296"], [0.92, "faf0d4"], [1, "ffffff"]]),
  silver: ramp([[0, "12161d"], [0.22, "3b434f"], [0.45, "77818e"], [0.65, "acb4bd"], [0.82, "dfe3e6"], [1, "ffffff"]]),
  prism: ramp([[0, "170f22"], [0.2, "453158"], [0.42, "7f6397"], [0.6, "b69cc6"], [0.78, "e2d3ea"], [1, "ffffff"]]),
  molten: ramp([[0, "1c0808"], [0.2, "5a2018"], [0.42, "a05336"], [0.6, "d39a62"], [0.78, "f0d29c"], [1, "fffaf0"]]),
  steel: ramp([[0, "090b10"], [0.25, "262c37"], [0.5, "545d6b"], [0.72, "98a1ac"], [0.88, "e2e6ea"], [1, "ffffff"]]),
  ink: ramp([[0, "05060e"], [0.4, "14182c"], [0.65, "2d3557"], [0.85, "6f7fb4"], [1, "d6e2ff"]]),
};

// Metal: chiselled light plus a sky and ground reflection.
const metal = (name, base = 0.5) => (p) => {
  const lit = p.nx * -0.52 + p.ny * -0.78;
  const sheen = p.t >= 1 ? 0.1 * Math.sin((p.u * 1.1 + p.v * 1.7) * 6.3) : 0;
  return ramps[name](base + lit * 0.52 + sheen + (0.5 - p.v) * 0.2);
};
// Enamel: deep colour, dark rim, soft bounce at the bottom and one crisp highlight.
const enamel = (top, mid, low) => {
  const c = ramp([[0, top], [0.5, mid], [1, low]]);
  return (p) => {
    let v = c(p.v);
    const lit = p.nx * -0.5 + p.ny * -0.8;
    v = lit > 0 ? mix(v, [255, 255, 255], lit * 0.62) : mix(v, [4, 4, 16], -lit * 0.6);
    return v;
  };
};
const ivory = (tint = "fff3d8", low = "d8b884") => (p) => {
  const lit = p.nx * -0.5 + p.ny * -0.8;
  const v = mix(rgb(tint), rgb(low), 0.12 + p.v * 0.35);
  return lit > 0 ? mix(v, [255, 255, 255], lit) : mix(v, rgb("6b4320"), -lit * 0.75);
};

// draw(ctx) paints an opaque silhouette. The relief is composited on ctx at identity transform.
function relief(ctx, draw, o) {
  const W = ctx.canvas.width,
    H = ctx.canvas.height;
  const m = createCanvas(W, H),
    mc = m.getContext("2d");
  mc.setTransform(ctx.getTransform());
  mc.fillStyle = mc.strokeStyle = "#fff";
  draw(mc);
  const scale = ctx.getTransform().a || 1;
  const src = mc.getImageData(0, 0, W, H).data;
  let x0 = W, y0 = H, x1 = 0, y1 = 0;
  for (let y = 0; y < H; y++)
    for (let x = 0; x < W; x++)
      if (src[(y * W + x) * 4 + 3] > 8) {
        x0 = Math.min(x0, x); x1 = Math.max(x1, x);
        y0 = Math.min(y0, y); y1 = Math.max(y1, y);
      }
  if (x1 < x0) return;
  const ink = (o.ink ?? 5) * scale;
  const pad = Math.ceil(ink) + 3;
  x0 = Math.max(0, x0 - pad); y0 = Math.max(0, y0 - pad);
  x1 = Math.min(W - 1, x1 + pad); y1 = Math.min(H - 1, y1 + pad);
  const w = x1 - x0 + 1,
    h = y1 - y0 + 1;
  const mask = mc.getImageData(x0, y0, w, h).data;
  const d = distances(mask, w, h, true);
  const b = (o.bevel ?? 8) * scale;
  let z = new Float64Array(w * h);
  for (let i = 0; i < z.length; i++) {
    const t = Math.min(1, d[i] / b);
    z[i] = o.chisel ? t * b : Math.sin((t * Math.PI) / 2) * b;
  }
  const soft = Math.max(1, Math.round((o.soft ?? 0.8) * scale));
  for (let k = 0; k < 2; k++) z = blur(z, w, h, soft);
  const out = new Uint8ClampedArray(w * h * 4);
  const outer = ink > 0 ? distances(mask, w, h, false) : null;
  const inkc = rgb(o.inkColor || "0a0716");
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const i = y * w + x;
      const a = mask[i * 4 + 3] / 255;
      const e = outer ? clamp(ink + 0.5 - outer[i]) : 0;
      if (a <= 0 && e <= 0) continue;
      const nx = z[i - (x > 0)] - z[i + (x < w - 1)],
        ny = z[i - (y > 0 ? w : 0)] - z[i + (y < h - 1 ? w : 0)];
      const l = Math.hypot(nx, ny, 1.6);
      const c = o.fill({ nx: nx / l, ny: ny / l, nz: 1.6 / l, t: Math.min(1, d[i] / b), u: (x - pad) / (w - 2 * pad), v: (y - pad) / (h - 2 * pad), d: d[i] / scale });
      const al = Math.max(a, e);
      for (let k = 0; k < 3; k++) out[i * 4 + k] = inkc[k] + (c[k] - inkc[k]) * a;
      out[i * 4 + 3] = al * 255 * (o.alpha ?? 1);
    }
  const t = createCanvas(w, h);
  t.getContext("2d").putImageData(new ImageData(out, w, h), 0, 0);
  ctx.save();
  ctx.resetTransform();
  ctx.drawImage(t, x0, y0);
  ctx.restore();
}

function blur(z, w, h, r) {
  const go = (src, n, m, idx) => {
    const out = new Float64Array(src.length);
    for (let j = 0; j < m; j++) {
      let s = 0;
      const at = (i) => src[idx(clamp(i, 0, n - 1), j)];
      for (let i = -r; i <= r; i++) s += at(i);
      for (let i = 0; i < n; i++) {
        out[idx(i, j)] = s / (2 * r + 1);
        s += at(i + r + 1) - at(i - r);
      }
    }
    return out;
  };
  return go(go(z, w, h, (i, j) => j * w + i), h, w, (i, j) => i * w + j);
}

function glow(ctx, x, y, r, color, a = 1, mode = "lighter") {
  ctx.save();
  ctx.globalCompositeOperation = mode;
  const g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, hexa(color, a));
  g.addColorStop(0.35, hexa(color, a * 0.5));
  g.addColorStop(0.7, hexa(color, a * 0.12));
  g.addColorStop(1, hexa(color, 0));
  ctx.fillStyle = g;
  ctx.fillRect(x - r, y - r, 2 * r, 2 * r);
  ctx.restore();
}

function star(ctx, x, y, r, color = "#fff", pinch = 0.09) {
  ctx.save();
  ctx.fillStyle = color;
  ctx.beginPath();
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI) / 4,
      q = i % 2 ? r * pinch * 1.6 : r;
    ctx.lineTo(x + Math.sin(a) * q, y - Math.cos(a) * q);
  }
  ctx.fill();
  ctx.restore();
  glow(ctx, x, y, r * 0.75, "ffffff", 0.75);
}

// Faceted stone. pts run clockwise around the girdle.
function gem(ctx, pts, light, color, dark, o = {}) {
  const cx = pts.reduce((s, p) => s + p[0], 0) / pts.length,
    cy = pts.reduce((s, p) => s + p[1], 0) / pts.length;
  const inner = pts.map(([x, y]) => [cx + (x - cx) * (o.table ?? 0.5), cy + (y - cy) * (o.table ?? 0.5)]);
  const face = (list, c) => {
    ctx.fillStyle = ctx.strokeStyle = "rgb(" + c.map(Math.round).join(",") + ")";
    ctx.lineWidth = 0.7;
    ctx.beginPath();
    list.forEach((p) => ctx.lineTo(...p));
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
  };
  ctx.save();
  ctx.lineJoin = "round";
  ctx.strokeStyle = "#0a0716";
  ctx.lineWidth = 2 * (o.ink ?? 4);
  ctx.beginPath();
  pts.forEach((p) => ctx.lineTo(...p));
  ctx.closePath();
  ctx.stroke();
  const L = rgb(light), C = rgb(color), D = rgb(dark);
  pts.forEach((p, i) => {
    const q = pts[(i + 1) % pts.length],
      j = (i + 1) % pts.length;
    let nx = q[1] - p[1], ny = p[0] - q[0];
    const l = Math.hypot(nx, ny) || 1;
    const lit = (nx / l) * -0.5 + (ny / l) * -0.8;
    face([p, q, inner[j], inner[i]], lit > 0 ? mix(C, L, lit * 1.05 > 1 ? 1 : lit) : mix(C, D, -lit));
  });
  face(inner, mix(C, L, 0.25));
  ctx.beginPath();
  inner.forEach((p) => ctx.lineTo(...p));
  ctx.closePath();
  ctx.clip();
  const g = ctx.createLinearGradient(cx - 20, cy - 30, cx + 20, cy + 30);
  g.addColorStop(0, hexa(light, 0.9));
  g.addColorStop(0.5, hexa(light, 0));
  g.addColorStop(1, hexa(dark, 0.55));
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, ctx.canvas.width, ctx.canvas.height);
  ctx.restore();
}

module.exports = { createCanvas, relief, metal, enamel, ivory, glow, star, gem, ramp, ramps, rgb, mix, hexa, clamp };

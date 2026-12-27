// Dedicated relics for the awakened augments A159-A172 and collabs C051-C053.
// Club heirlooms: brass filigree, cloisonne enamel, blackened steel and heraldic fire.
const { createCanvas, loadImage, Path2D } = require("@napi-rs/canvas");
const fs = require("node:fs");
const R = require("./relief.cjs");
const { metal, enamel, ivory, glow, hexa } = R;
const S = 384, U = 256, TAU = Math.PI * 2, INK = "130d11";
const gold = metal("gold"), brass = metal("gold", 0.36), steel = metal("steel", 0.55), ink = metal("ink", 0.42);
// Jewel tones: light, body, shade.
const RUBY = ["e08a78", "a3202f", "3a0710"], SAPPHIRE = ["9cc4e6", "2a5aa6", "0a1840"], AMETHYST = ["d3b9ec", "6d42a8", "200f44"];
const EMERALD = ["a6dcbc", "1f7d55", "052c1c"], AMBER = ["fbe6ae", "cf8f2e", "552808"], LEATHER = ["4a3e49", "221c27", "0a070c"];
const VIOLET = ["1c0f36", "3f2172", "7049ab", "a987d6"], FLAME = ["430d10", "8c2618", "c96228", "ecb35e"], GILT = ["3e2008", "7d4d16", "b9832e", "e6bb62"];

const poly = (...p) => (c) => { c.beginPath(); p.forEach((q) => c.lineTo(...q)); c.closePath(); c.fill(); };
const disc = (x, y, r, hole) => (c) => { c.beginPath(); c.arc(x, y, r, 0, TAU); if (hole) c.arc(x, y, hole, 0, TAU, true); c.fill(); };
const box = (x, y, w, h, r) => (c) => { c.beginPath(); c.roundRect(x, y, w, h, r); c.fill(); };
const path = (d) => (c) => c.fill(new Path2D(d));
const line = (d, w) => (c) => { c.lineWidth = w; c.lineJoin = c.lineCap = "round"; c.stroke(new Path2D(d)); };
const turn = (x, y, deg, f, k = 1) => (c) => { c.save(); c.translate(x, y); c.rotate((deg * Math.PI) / 180); c.scale(k, k); f(c); c.restore(); };
const flip = (s, f) => (c) => { c.save(); c.translate(128, 0); c.scale(s, 1); f(c); c.restore(); };
function at(c, x, y, deg, k, f) { c.save(); c.translate(x, y); c.rotate((deg * Math.PI) / 180); c.scale(k, k); f(); c.restore(); }

// Thin outline and a soft cast shadow, as on the painted sheets.
function relief(c, draw, o) {
  c.save();
  c.shadowColor = "rgba(5,4,8,.6)"; c.shadowBlur = 9; c.shadowOffsetY = 4;
  R.relief(c, draw, { inkColor: INK, ink: 2, ...o });
  c.restore();
}
const gem = (c, pts, tones, o) => R.gem(c, pts, ...tones, { ink: 1.4, ...o });
const lozenge = (x, y, w, h) => [[x, y - h], [x + w, y], [x, y + h], [x - w, y]];
const star = (c, x, y, r) => R.star(c, x, y, r * 0.66, "#fff4d8", 0.07);
// Engraving: a dark cut with a lit lower lip.
function etch(c, d, w = 1.6, a = 1) {
  c.save(); c.lineCap = c.lineJoin = "round"; c.lineWidth = w;
  c.save(); c.translate(0.7, 1); c.strokeStyle = hexa("fff0c8", 0.34 * a); c.stroke(new Path2D(d)); c.restore();
  c.strokeStyle = hexa("160b06", 0.72 * a); c.stroke(new Path2D(d));
  c.restore();
}
function rays(c, x, y, r0, r1, n, color, a = 0.8, w = 0.4) {
  c.save(); c.translate(x, y);
  for (let i = 0; i < n; i++) {
    const q = (i / n) * TAU, len = r1 * (i % 2 ? 0.8 : 1), s = (Math.PI / n) * w;
    const g = c.createRadialGradient(0, 0, r0, 0, 0, len);
    g.addColorStop(0, hexa(color, a)); g.addColorStop(1, hexa(color, 0));
    c.fillStyle = g; c.beginPath();
    c.moveTo(Math.cos(q - s) * r0, Math.sin(q - s) * r0); c.lineTo(Math.cos(q) * len, Math.sin(q) * len); c.lineTo(Math.cos(q + s) * r0, Math.sin(q + s) * r0); c.fill();
  }
  c.restore();
}
// Fine instrument ring with graduations.
function dial(c, x, y, r, n, color, a = 0.7) {
  c.save(); c.strokeStyle = hexa(color, a); c.lineWidth = 1.7;
  c.beginPath(); c.arc(x, y, r, 0, TAU); c.stroke();
  c.lineWidth = 1.3; c.beginPath();
  for (let i = 0; i < n; i++) {
    const q = (i / n) * TAU, d = i % 6 ? 4 : 8;
    c.moveTo(x + Math.cos(q) * r, y + Math.sin(q) * r); c.lineTo(x + Math.cos(q) * (r - d), y + Math.sin(q) * (r - d));
  }
  c.stroke(); c.restore();
}
// Heraldic fire: leaf-shaped tongues fan out of one root, dark at the rim and light at the heart.
function fire(c, x, y, w, h, tones, seed = 1) {
  const rnd = (i) => { const v = Math.sin(i * 127.1 + seed * 311.7) * 43758.5453; return v - Math.floor(v); };
  const trace = (p) => { c.beginPath(); p.forEach((q) => c.lineTo(...q)); };
  const layer = (k) => {
    const s = [1, 0.84, 0.66, 0.46][k], n = [9, 7, 6, 4][k];
    return Array.from({ length: n }, (_, i) => {
      const id = k * 20 + i, u = ((i + 0.5) / n) * 2 - 1 + (rnd(id) - 0.5) * 0.12;
      const len = h * s * (0.4 + 0.6 * Math.cos(u * 1.25)) * (0.84 + 0.26 * rnd(id + 9)), wide = ((w * s) / n) * (0.8 + 0.4 * rnd(id + 7));
      const curl = (rnd(id + 3) < 0.5 ? -1 : 1) * w * (0.05 + 0.045 * rnd(id + 4)), phase = rnd(id + 5) * 0.9;
      const at = (t) => [x + u * w * 0.5 * s * (1 - Math.pow(1 - t, 2.1)) * (1 - 0.16 * t) + Math.sin(t * 4.6 + phase) * curl * Math.pow(t, 1.3), y - len * Math.pow(t, 1.22)];
      const L = [], M = [], Z = [];
      for (let j = 0; j <= 30; j++) {
        const t = j / 30, p = at(t), q = at(t + 0.01), dx = q[0] - p[0], dy = q[1] - p[1], l = Math.hypot(dx, dy) || 1;
        const half = wide * 2.15 * Math.pow(t + 0.02, 0.62) * Math.pow(1 - t, 1.4);
        L.push([p[0] + (dy / l) * half, p[1] - (dx / l) * half]); Z.push([p[0] - (dy / l) * half, p[1] + (dx / l) * half]); M.push(p);
      }
      return { u, len, shape: [...L, ...Z.reverse()], spine: M };
    }).sort((a, b) => Math.abs(b.u) - Math.abs(a.u));
  };
  c.save(); c.lineJoin = c.lineCap = "round";
  tones.forEach((tone, k) => {
    const list = layer(k), next = tones[k + 1] || tone;
    if (!k) for (const f of list) { trace(f.shape); c.closePath(); c.strokeStyle = "#" + INK; c.lineWidth = 4; c.stroke(); }
    for (const f of list) {
      const g = c.createLinearGradient(0, y, 0, y - f.len);
      g.addColorStop(0, "#" + tones[Math.max(0, k - 1)]); g.addColorStop(0.34, "#" + next); g.addColorStop(0.7, "#" + tone); g.addColorStop(1, "#" + tone);
      trace(f.shape); c.closePath(); c.fillStyle = g; c.fill();
      c.strokeStyle = hexa(k ? tones[k - 1] : INK, 0.6); c.lineWidth = 1.2; c.stroke();
      trace(f.spine.slice(8, 25)); c.strokeStyle = hexa(next, 0.55); c.lineWidth = 1.1; c.stroke();
    }
  });
  for (let i = 0; i < 7; i++) {
    const ex = x + (rnd(i + 90) - 0.5) * w * 0.8, ey = y - h * (0.66 + rnd(i + 100) * 0.34), r = 1.6 + rnd(i + 110) * 2.2;
    c.fillStyle = "#" + tones[2]; poly(...lozenge(ex, ey, r * 0.6, r * 1.5))(c);
  }
  c.restore();
}
// Polished cabochon, optionally in a brass setting.
function orb(c, x, y, r, [light, mid, dark], ring = 0) {
  if (ring) relief(c, disc(x, y, r + ring, r - 2), { fill: gold, bevel: ring * 0.6, chisel: true });
  c.save();
  if (!ring) { c.beginPath(); c.arc(x, y, r + 2, 0, TAU); c.fillStyle = "#" + INK; c.fill(); }
  let g = c.createRadialGradient(x - r * 0.3, y - r * 0.36, r * 0.04, x, y, r);
  g.addColorStop(0, "#" + light); g.addColorStop(0.42, "#" + mid); g.addColorStop(1, "#" + dark);
  c.beginPath(); c.arc(x, y, r, 0, TAU); c.fillStyle = g; c.fill(); c.clip();
  glow(c, x + r * 0.32, y + r * 0.5, r * 0.72, light, 0.55);
  c.save(); c.translate(x - r * 0.3, y - r * 0.46); c.rotate(-0.6);
  g = c.createLinearGradient(0, -r * 0.24, 0, r * 0.24); g.addColorStop(0, "rgba(255,252,244,.92)"); g.addColorStop(1, "rgba(255,252,244,.06)");
  c.fillStyle = g; c.beginPath(); c.ellipse(0, 0, r * 0.4, r * 0.22, 0, 0, TAU); c.fill(); c.restore();
  if (ring) { c.strokeStyle = "rgba(8,4,8,.6)"; c.lineWidth = 3; c.beginPath(); c.arc(x, y, r, 0, TAU); c.stroke(); }
  c.restore();
}
// Straight blade pointing up, centred on the guard.
function dagger(c, tones) {
  relief(c, path("M-10 2 L-14 -58 Q-12 -98 0 -126 Q12 -98 14 -58 L10 2Z"), { fill: steel, bevel: 12, chisel: true });
  c.fillStyle = hexa(tones[2], 0.9); poly([0, -100], [3.6, -62], [2.8, -6], [-2.8, -6], [-3.6, -62])(c);
  c.fillStyle = "#" + tones[0]; poly([0, -92], [1.3, -60], [1, -10], [-1, -10], [-1.3, -60])(c);
  relief(c, box(-7, 8, 14, 46, 4), { fill: enamel(...LEATHER), bevel: 6 });
  for (let i = 0; i < 4; i++) relief(c, turn(0, 17 + i * 10, 24, box(-8, -1.6, 16, 3.2, 1.4)), { fill: gold, bevel: 1.6, ink: 0.6 });
  relief(c, disc(0, 62, 11), { fill: gold, bevel: 6 });
  relief(c, path("M-38 -10 Q-30 -12 -20 -6 L20 -6 Q30 -12 38 -10 Q34 9 14 10 L-14 10 Q-34 9 -38 -10Z"), { fill: gold, bevel: 6, chisel: true });
  gem(c, lozenge(0, 2, 7, 9), tones); gem(c, lozenge(0, 62, 5.5, 6.5), tones);
}
// Curved blade pointing up, centred on the guard.
function katana(c, blade = 150, tones = RUBY) {
  relief(c, path(`M-8 0 L-9 ${-blade * 0.8} Q-8 ${-blade} 11 ${-blade - 16} Q13 ${-blade * 0.6} 8 0 Z`), { fill: steel, bevel: 9, chisel: true });
  c.strokeStyle = "rgba(20,18,26,.55)"; c.lineWidth = 1.3; c.beginPath(); c.moveTo(1.5, -8); c.quadraticCurveTo(1, -blade * 0.6, 6, -blade - 4); c.stroke();
  c.strokeStyle = "rgba(255,255,255,.85)"; c.lineWidth = 1.5; c.beginPath(); c.moveTo(-4.5, -8); c.lineTo(-4.5, -blade * 0.82); c.stroke();
  relief(c, box(-7.5, 8, 15, 58, 5), { fill: enamel(...tones), bevel: 6 });
  c.save(); c.beginPath(); c.rect(-7, 12, 14, 50); c.clip();
  for (let i = 0; i < 6; i++) { c.fillStyle = "#1a1016"; poly(...lozenge(0, 15 + i * 10, 3.4, 4.6))(c); c.strokeStyle = "rgba(247,226,176,.7)"; c.lineWidth = 1; c.stroke(); }
  c.restore();
  relief(c, box(-9, 63, 18, 10, 3), { fill: gold, bevel: 4 });
  relief(c, poly([-26, -4], [-17, -8], [17, -8], [26, -4], [26, 4], [17, 8], [-17, 8], [-26, 4]), { fill: gold, bevel: 4, chisel: true });
}
// Closed hand seen from the knuckles, carved as five masses with engraved joints.
function fist(c, fill, plate) {
  const lift = [6, -4, -2, 9], b = { fill, bevel: 13, chisel: plate };
  relief(c, path("M-55 -6 L56 -6 Q62 34 46 62 L-42 62 Q-60 34 -55 -6Z"), b);
  for (const i of [3, 0, 2, 1]) {
    const x = -57 + i * 28.5, y = -52 + lift[i];
    relief(c, path(`M${x + 1} ${y + 14} Q${x + 2} ${y} ${x + 14.5} ${y - 1} Q${x + 27} ${y} ${x + 28.5} ${y + 14} L${x + 27} ${y + 56} Q${x + 25} ${y + 70} ${x + 14.5} ${y + 70} Q${x + 4} ${y + 70} ${x + 2.5} ${y + 56}Z`), b);
    etch(c, `M${x + 4} ${y + 24} Q${x + 14.5} ${y + 30} ${x + 25} ${y + 24}`, 1.8);
    if (plate) { relief(c, box(x + 2, y + 27, 25, 6, 2), { fill: gold, bevel: 2.4, ink: 1 }); relief(c, disc(x + 14.5, y + 13, 4.6), { fill: gold, bevel: 4, ink: 1 }); }
  }
  relief(c, path("M58 2 Q66 20 52 36 Q36 52 4 52 L-28 53 Q-43 52 -43 38 Q-43 25 -28 24 L4 20 Q20 16 30 4 Q44 -8 58 2Z"), b);
  etch(c, "M2 24 Q8 36 3 48 M-34 32 Q-28 38 -34 45", 1.8);
  if (plate) relief(c, turn(4, 36, 4, box(-3, -17, 6, 34, 2)), { fill: gold, bevel: 2.4, ink: 1 });
}
// Brushed grain and slightly uneven light, so the drawn relics sit with the painted ones.
function patina(c) {
  const im = c.getImageData(0, 0, S, S), d = im.data;
  const hash = (x, y) => { const v = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return v - Math.floor(v); };
  const noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g); return (hash(i, j) * (1 - u) + hash(i + 1, j) * u) * (1 - v) + (hash(i, j + 1) * (1 - u) + hash(i + 1, j + 1) * u) * v; };
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const p = (y * S + x) * 4;
    if (!d[p + 3]) continue;
    const grain = noise((x + y) / 26, (x - y) / 3.2) * 0.6 + noise(x / 9 + 40, y / 9) * 0.4;
    const k = 0.86 + grain * 0.26 + (0.5 - y / S) * 0.08;
    const grey = d[p] * 0.3 + d[p + 1] * 0.59 + d[p + 2] * 0.11;
    for (let q = 0; q < 3; q++) d[p + q] = Math.max(0, Math.min(255, (grey + (d[p + q] - grey) * 1.1 - 104) * 1.13 * k + 104 * k));
  }
  c.putImageData(im, 0, 0);
}
const VIEW = "M42 128 Q84 80 128 80 Q172 80 214 128 Q172 176 128 176 Q84 176 42 128Z";

module.exports = async function legends(root) {
  const relics = await loadImage(root + "/relics.png");
  const old = (c, n, x, y, d) => { const q = relics.width / 4; c.drawImage(relics, ((n - 1) % 4) * q + 2, Math.floor((n - 1) / 4) * q + 2, q - 4, q - 4, x - d / 2, y - d / 2, d, d); };
  const icons = [
    // A159 night awakener: crossed daggers over violet fire
    (c) => {
      fire(c, 128, 224, 214, 214, VIOLET, 3.2);
      at(c, 86, 164, 43, 1.14, () => dagger(c, AMETHYST));
      at(c, 170, 164, -43, 1.14, () => dagger(c, AMETHYST));
      star(c, 186, 58, 22);
    },
    // A160 shadow draft: a horned helm
    (c) => {
      fire(c, 128, 228, 226, 206, VIOLET, 1.4);
      for (const s of [-1, 1]) {
        relief(c, flip(s, path("M42 104 Q96 92 92 18 Q120 74 96 118 Q78 146 46 140Z")), { fill: ivory("e9dcc0", "7a5c3c"), bevel: 13 });
        relief(c, flip(s, path("M44 100 L62 94 L68 136 L48 142Z")), { fill: gold, bevel: 6, chisel: true });
      }
      relief(c, path("M128 44 Q192 54 192 124 L186 178 L154 214 L128 224 L102 214 L70 178 L64 124 Q64 54 128 44Z"), { fill: ink, bevel: 22 });
      etch(c, "M80 104 Q84 72 112 60 M176 104 Q172 72 144 60 M78 172 L100 200 M178 172 L156 200", 1.6, 0.8);
      relief(c, path("M64 116 Q128 92 192 116 L191 128 Q128 104 65 128Z"), { fill: gold, bevel: 5, chisel: true });
      relief(c, path("M128 32 L141 60 L136 142 L128 156 L120 142 L115 60Z"), { fill: gold, bevel: 7, chisel: true });
      c.fillStyle = "#060408"; path("M76 128 L117 146 L117 162 L84 152Z")(c); path("M180 128 L139 146 L139 162 L172 152Z")(c);
      for (const s of [-1, 1]) { c.fillStyle = "#d9c0f4"; c.beginPath(); c.moveTo(128 + s * 44, 138); c.lineTo(128 + s * 16, 151); c.lineTo(128 + s * 19, 156); c.lineTo(128 + s * 40, 148); c.fill(); glow(c, 128 + s * 30, 147, 26, "9a5fe0", 0.8); }
      for (let i = -2; i <= 2; i++) relief(c, box(128 + i * 13 - 3, 172 + Math.abs(i) * -3, 6, 32, 3), { fill: gold, bevel: 3, ink: 1.4 });
      gem(c, lozenge(128, 66, 9, 15), AMETHYST);
      star(c, 100, 74, 18);
    },
    // A161 reversed technique: ruby and sapphire enamel turning inside a brass ring
    (c) => {
      rays(c, 128, 128, 70, 126, 32, "e2bd74", 0.6);
      relief(c, disc(128, 128, 94, 71), { fill: gold, bevel: 7, chisel: true });
      dial(c, 128, 128, 87, 48, "2a1608", 0.75);
      c.save(); c.beginPath(); c.arc(128, 128, 71, 0, TAU); c.clip();
      const half = (a, [l, m, d]) => {
        const g = c.createRadialGradient(18, -26, 4, 8, -8, 86); g.addColorStop(0, "#" + l); g.addColorStop(0.4, "#" + m); g.addColorStop(1, "#" + d);
        c.save(); c.translate(128, 128); c.rotate(a); c.fillStyle = g; c.beginPath(); c.arc(0, 0, 73, -Math.PI / 2, Math.PI / 2); c.arc(0, 36, 36, Math.PI / 2, -Math.PI / 2, true); c.arc(0, -36, 36, Math.PI / 2, -Math.PI / 2); c.fill();
        c.clip(); c.strokeStyle = hexa(l, 0.26); c.lineWidth = 1.2;
        for (let i = 1; i < 9; i++) { c.beginPath(); c.arc(0, -36, i * 11, 0, TAU); c.stroke(); }
        c.restore();
      };
      half(0.35, RUBY); half(0.35 + Math.PI, SAPPHIRE);
      c.restore();
      relief(c, turn(128, 128, 20, (m) => { m.lineWidth = 5; m.beginPath(); m.arc(0, -36, 36, -Math.PI / 2, Math.PI / 2, true); m.arc(0, 36, 36, -Math.PI / 2, Math.PI / 2); m.stroke(); }), { fill: gold, bevel: 2.5, ink: 0.8 });
      const ex = Math.sin(0.35) * 36, ey = Math.cos(0.35) * 36;
      orb(c, 128 + ex, 128 - ey, 11, SAPPHIRE, 4); orb(c, 128 - ex, 128 + ey, 11, RUBY, 4);
      for (const r of [0, 180]) relief(c, turn(128, 128, r, path("M72 -84 A110 110 0 0 1 105 32 L120 33 L95 68 L74 30 L89 31 A93 93 0 0 0 60 -72Z")), { fill: gold, bevel: 6, chisel: true });
      star(c, 76, 66, 22);
    },
    // A162 untouchable distance: infinity set inside an astrolabe
    (c) => {
      glow(c, 128, 128, 116, "3f78b8", 0.5);
      dial(c, 128, 128, 118, 72, "e2bd74", 0.85); dial(c, 128, 128, 96, 48, "e2bd74", 0.5); dial(c, 128, 128, 72, 36, "9cc4e6", 0.4);
      const inf = "M128 128 C104 84 46 76 34 118 C26 154 78 178 128 128 C178 78 230 102 222 138 C210 180 152 172 128 128Z";
      relief(c, line(inf, 33), { fill: gold, bevel: 9, chisel: true });
      relief(c, line(inf, 17), { fill: enamel(...SAPPHIRE), bevel: 8, ink: 1.4 });
      for (const [x, y, r] of [[45, 45, -45], [211, 211, 135], [211, 45, 45], [45, 211, -135]]) at(c, x, y, r, 1, () => gem(c, [[0, 17], [8, -3], [0, -19], [-8, -3]], SAPPHIRE));
      relief(c, poly(...lozenge(128, 128, 33, 37)), { fill: gold, bevel: 6, chisel: true });
      gem(c, lozenge(128, 128, 23, 27), ["eef6fc", "6fa6d6", "173a78"]);
      star(c, 82, 92, 20);
    },
    // A163 red and blue fusion: two comets wound round an amethyst
    (c) => {
      rays(c, 128, 128, 46, 126, 28, "b490dc", 0.7);
      for (const [a, tones] of [[0, RUBY], [Math.PI, SAPPHIRE]]) {
        const arm = (grow) => (m) => {
          const A = [], B = [];
          for (let i = 0; i <= 40; i++) {
            const t = i / 40, q = a - 0.35 + t * 2.75, r = 54 + 27 * t, h = 1 + 15 * Math.pow(t, 0.8) + grow;
            A.push([128 + Math.cos(q) * (r + h), 128 + Math.sin(q) * (r + h)]); B.push([128 + Math.cos(q) * (r - h * 0.8), 128 + Math.sin(q) * (r - h * 0.8)]);
          }
          poly(...A, ...B.reverse())(m);
        };
        relief(c, arm(3.5), { fill: gold, bevel: 4, chisel: true });
        relief(c, arm(-1), { fill: enamel(...tones), bevel: 9, ink: 1 });
        const q = a + 2.4; orb(c, 128 + Math.cos(q) * 82, 128 + Math.sin(q) * 82, 25, tones, 6);
      }
      orb(c, 128, 128, 40, AMETHYST, 9);
      dial(c, 128, 128, 47, 36, "2a1608", 0.7);
      glow(c, 128, 128, 56, "b98ae6", 0.4);
      star(c, 114, 108, 22);
    },
    // A164 domain: an eclipse sealed behind a gate
    (c) => {
      rays(c, 128, 114, 84, 128, 36, "e2bd74", 0.7);
      relief(c, disc(128, 114, 95, 81), { fill: gold, bevel: 6, chisel: true });
      c.save(); c.beginPath(); c.arc(128, 114, 81, 0, TAU); c.clip();
      const g = c.createLinearGradient(0, 34, 0, 194); g.addColorStop(0, "#120a1c"); g.addColorStop(0.55, "#3d1430"); g.addColorStop(1, "#b4502c"); c.fillStyle = g; c.fillRect(0, 0, 256, 256);
      for (let i = 0; i < 26; i++) { c.fillStyle = "rgba(255,236,208," + (0.25 + (i % 4) * 0.16) + ")"; c.beginPath(); c.arc(56 + (i * 53) % 146, 42 + (i * 31) % 76, 0.8 + (i % 3) * 0.4, 0, TAU); c.fill(); }
      glow(c, 128, 96, 56, "e8a654", 0.95); rays(c, 128, 96, 30, 56, 28, "f7dfa6", 0.8); c.fillStyle = "#0c0612"; c.beginPath(); c.arc(128, 96, 30, 0, TAU); c.fill();
      c.restore();
      const red = { fill: enamel("c9604c", "8f1f27", "360811"), bevel: 8 };
      relief(c, poly([70, 104], [89, 104], [84, 226], [59, 226]), red); relief(c, poly([186, 104], [167, 104], [172, 226], [197, 226]), red);
      relief(c, box(52, 122, 152, 13, 2), red);
      relief(c, path("M26 72 Q128 96 230 72 L222 102 Q128 116 34 102Z"), red);
      relief(c, path("M20 62 Q128 88 236 62 L232 78 Q128 101 24 78Z"), { fill: gold, bevel: 5, chisel: true });
      for (const x of [70, 186]) { relief(c, box(x - 18, 216, 36, 17, 3), { fill: gold, bevel: 5, chisel: true }); relief(c, box(x - 13, 140, 26, 7, 2), { fill: gold, bevel: 3, ink: 1.4 }); }
      relief(c, box(113, 97, 30, 39, 3), { fill: gold, bevel: 5, chisel: true });
      gem(c, lozenge(128, 116, 9, 13), RUBY);
      star(c, 58, 60, 18);
    },
    // A165 severing cut: a numbered piece opened along the blade
    (c) => {
      rays(c, 128, 128, 40, 126, 28, "e2bd74", 0.5);
      const half = (side) => {
        at(c, 128 + side * 15, 128 + side * 7, side * 2, 1, () => {
          c.save(); c.beginPath(); c.moveTo(-140, 62); c.lineTo(140, -62); c.lineTo(140, side * 200); c.lineTo(-140, side * 200); c.closePath(); c.clip();
          relief(c, box(-58, -68, 116, 150, 15), { fill: enamel("b98a4c", "7c5226", "3a220c"), bevel: 7 });
          relief(c, box(-58, -76, 116, 146, 15), { fill: ivory("fbf0d8", "d2b68a"), bevel: 8, ink: 1.2 });
          c.strokeStyle = hexa("a87c3c", 0.55); c.lineWidth = 1.4; c.beginPath(); c.roundRect(-50, -68, 100, 130, 10); c.stroke();
          c.fillStyle = "#9c1f2d"; c.font = "112px Mark"; c.textAlign = "center"; c.textBaseline = "alphabetic"; c.fillText("8", 0, 36);
          c.restore();
          c.strokeStyle = hexa("5a3412", 0.9); c.lineWidth = 2.4; c.beginPath(); c.moveTo(-60, 26.5); c.lineTo(60, -26.5); c.stroke();
        });
      };
      half(-1); half(1);
      glow(c, 150, 120, 84, "fff0c8", 0.34);
      at(c, 76, 152, 66, 1.02, () => katana(c, 146));
      star(c, 196, 98, 26);
    },
    // A166 reaper's notebook: black leather, brass corners and a quill
    (c) => {
      fire(c, 140, 226, 220, 196, VIOLET, 5.1);
      at(c, 116, 136, -8, 1, () => {
        relief(c, box(-58, -76, 134, 170, 6), { fill: ivory("f0e2c2", "a8844e"), bevel: 4 });
        c.strokeStyle = "rgba(80,50,20,.4)"; c.lineWidth = 1; for (let i = 0; i < 4; i++) { c.beginPath(); c.moveTo(67 + i * 2.4, -70); c.lineTo(67 + i * 2.4, 90); c.stroke(); }
        relief(c, box(-70, -88, 136, 172, 8), { fill: enamel(...LEATHER), bevel: 6 });
        for (const y of [-62, -8, 46]) relief(c, box(-73, y, 20, 13, 3), { fill: gold, bevel: 4, chisel: true, ink: 1.4 });
        c.strokeStyle = hexa("d9b267", 0.85); c.lineWidth = 1.6; c.strokeRect(-45, -78, 101, 152); c.lineWidth = 0.9; c.strokeRect(-41, -74, 93, 144);
        for (const [x, y, r] of [[66, -88, 0], [66, 84, 90]]) relief(c, turn(x, y, r, path("M0 0 L-34 0 Q-26 8 -20 8 Q-8 8 -8 20 Q-8 26 0 34Z")), { fill: gold, bevel: 5, chisel: true });
        relief(c, (m) => { m.beginPath(); m.ellipse(5, -2, 42, 50, 0, 0, TAU); m.ellipse(5, -2, 35, 43, 0, 0, TAU, true); m.fill(); }, { fill: gold, bevel: 3.5, chisel: true });
        relief(c, turn(5, -2, 0, path("M0 -31 Q27 -30 26 -4 Q25 8 16 13 L16 26 L-16 26 L-16 13 Q-25 8 -26 -4 Q-27 -30 0 -31Z")), { fill: ivory("efe3c8", "9c8258"), bevel: 10, ink: 1.4 });
        c.fillStyle = "#130a14"; for (const s of [-1, 1]) { c.beginPath(); c.ellipse(5 + s * 11, -5, 7.4, 8.6, s * 0.3, 0, TAU); c.fill(); glow(c, 5 + s * 11, -4, 7, "9a5fe0", 0.9); }
        poly([5, 5], [9, 13], [1, 13])(c); for (let i = -1; i < 2; i++) c.fillRect(4 + i * 8, 17, 1.8, 9);
      });
      const quill = "M236 10 Q188 26 168 92 Q156 134 152 176 L160 178 Q196 134 210 98 Q228 56 236 10Z";
      relief(c, path(quill), { fill: ivory("f6ecd6", "a58c78"), bevel: 11 });
      c.save(); c.clip(new Path2D(quill)); c.lineWidth = 1;
      for (let i = 0; i < 26; i++) { const t = i / 25, x = 234 - 76 * Math.pow(t, 0.72), y = 14 + 158 * t; c.strokeStyle = "rgba(90,66,56,.42)"; c.beginPath(); c.moveTo(x, y); c.lineTo(x - 34, y - 8); c.moveTo(x, y); c.lineTo(x + 30, y - 24); c.stroke(); }
      c.restore();
      relief(c, line("M236 10 Q190 66 162 160 L150 198", 3), { fill: gold, bevel: 1.5, ink: 0.8 });
      relief(c, path("M146 192 L156 196 L142 220Z"), { fill: gold, bevel: 3, chisel: true, ink: 1.4 });
      star(c, 74, 60, 18);
    },
    // A167 charged shot: a gathered sun within its rings
    (c) => {
      fire(c, 128, 232, 236, 226, GILT, 2.6);
      rays(c, 128, 138, 50, 122, 32, "fff0c0", 0.75);
      const hoop = (deg, a, b) => relief(c, turn(128, 138, deg, (m) => { m.lineWidth = 7; m.beginPath(); m.ellipse(0, 0, 88, 27, 0, a, b); m.stroke(); }), { fill: gold, bevel: 3, chisel: true, ink: 1.6 });
      hoop(-24, Math.PI, TAU); hoop(24, Math.PI, TAU);
      orb(c, 128, 138, 54, AMBER, 0);
      glow(c, 128, 138, 78, "ffe9ae", 0.55);
      hoop(-24, 0, Math.PI); hoop(24, 0, Math.PI);
      gem(c, lozenge(128, 163, 8, 11), RUBY);
      star(c, 108, 112, 26);
    },
    // A168 linked sword dance: a blade over a woodblock wave
    (c) => {
      rays(c, 128, 128, 90, 127, 36, "e2bd74", 0.6);
      relief(c, disc(128, 128, 103, 90), { fill: gold, bevel: 6, chisel: true });
      c.save(); c.beginPath(); c.arc(128, 128, 91, 0, TAU); c.clip();
      const sky = c.createLinearGradient(0, 38, 0, 200); sky.addColorStop(0, "#c9a468"); sky.addColorStop(1, "#ecdcb6"); c.fillStyle = sky; c.fillRect(30, 30, 200, 200);
      c.fillStyle = "#a3202f"; c.beginPath(); c.arc(158, 88, 25, 0, TAU); c.fill();
      // Scale pattern of the sea, back row first.
      for (let row = 0; row < 5; row++) for (let i = -1; i < 7; i++) {
        const x = 34 + i * 34 + (row % 2) * 17, y = 158 + row * 15;
        for (const [r, k] of [[19, "#efe6cc"], [17, "#173a5e"], [12.5, "#4f8fb4"], [11, "#173a5e"], [6.5, "#efe6cc"], [5, "#2b5f8c"]]) { c.fillStyle = k; c.beginPath(); c.arc(x, y, r, 0, TAU); c.fill(); }
      }
      // The breaker: a tapering body that curls over at the crest.
      const N = 120, spot = (i) => { const t = i / N, q = 0.75 + t * 4.7, r = 92 - 52 * Math.pow(t, 0.9); return [112 + Math.cos(q) * r, 126 + Math.sin(q) * r, q]; };
      const strand = (off, w, color) => {
        c.strokeStyle = color; c.lineCap = c.lineJoin = "round";
        for (let i = 0; i < N; i++) {
          const k = 1.35 - 1.05 * Math.pow(i / N, 0.9);
          c.lineWidth = Math.max(0.9, w * k); c.beginPath();
          for (const j of [i, i + 1]) { const p = spot(j); c.lineTo(p[0] + Math.cos(p[2]) * off * k, p[1] + Math.sin(p[2]) * off * k); }
          c.stroke();
        }
      };
      strand(0, 50, "#" + INK); strand(0, 46, "#efe6cc"); strand(1, 41, "#173a5e");
      for (const [o, w, k] of [[-15, 7, "#2b5f8c"], [-5, 7, "#4f8fb4"], [6, 7, "#2b5f8c"], [15, 6, "#4f8fb4"], [-10, 1.7, "#efe6cc"], [0.5, 2, "#efe6cc"], [10.5, 1.7, "#efe6cc"]]) strand(o, w, k);
      const foam = [];
      for (let i = 62; i <= N; i += 6) { const p = spot(i), k = 1.35 - 1.05 * Math.pow(i / N, 0.9), side = -23 * k; foam.push([p[0] + Math.cos(p[2]) * side, p[1] + Math.sin(p[2]) * side, 7.5 - ((i / 6) % 2) * 2.2]); }
      const tip = spot(N); foam.push([tip[0] + 4, tip[1] + 6, 8], [tip[0] - 3, tip[1] + 15, 6], [tip[0] + 10, tip[1] + 15, 4.5], [tip[0] + 3, tip[1] + 25, 3.4], [tip[0] - 9, tip[1] + 24, 2.6]);
      for (const [x, y, r] of foam) { c.fillStyle = "#" + INK; c.beginPath(); c.arc(x, y, r + 1.6, 0, TAU); c.fill(); }
      for (const [x, y, r] of foam) { c.fillStyle = "#f4edd8"; c.beginPath(); c.arc(x, y, r, 0, TAU); c.fill(); c.strokeStyle = "rgba(43,95,140,.7)"; c.lineWidth = 1.1; c.beginPath(); c.arc(x, y, r * 0.5, 0.2, 4.6); c.stroke(); }
      const rim = c.createRadialGradient(128, 128, 62, 128, 128, 92); rim.addColorStop(0, "rgba(20,10,6,0)"); rim.addColorStop(1, "rgba(20,10,6,.5)"); c.fillStyle = rim; c.fillRect(30, 30, 200, 200);
      c.restore();
      at(c, 84, 178, 44, 1.16, () => katana(c, 146, RUBY));
      star(c, 208, 56, 22);
    },
    // A169 stretching fist: a gauntlet on a telescoping arm
    (c) => {
      rays(c, 178, 84, 40, 122, 28, "e2bd74", 0.75);
      at(c, 124, 138, 46, 1.08, () => {
        const tube = (y, h, w) => relief(c, box(-w / 2, y, w, h, 3), { fill: brass, bevel: w / 2 });
        const ring = (y, w, h = 13) => { relief(c, box(-w / 2, y, w, h, 4), { fill: gold, bevel: 5 }); etch(c, `M${-w / 2 + 3} ${y + h / 2} L${w / 2 - 3} ${y + h / 2}`, 1.2); };
        tube(74, 58, 48); tube(24, 54, 37); tube(-20, 50, 27);
        ring(126, 58, 14); ring(68, 56); ring(18, 45); ring(-22, 36);
        relief(c, poly([-26, -48], [26, -48], [33, -16], [-33, -16]), { fill: steel, bevel: 8, chisel: true });
        relief(c, box(-37, -24, 74, 10, 3), { fill: gold, bevel: 4 });
        at(c, 0, -84, 0, 0.8, () => fist(c, steel, true));
      });
      star(c, 206, 42, 24);
    },
    // A170 one casual punch: a kid glove and the crack it leaves
    (c) => {
      rays(c, 128, 120, 60, 128, 40, "e2bd74", 0.9, 0.5);
      relief(c, disc(128, 120, 97, 86), { fill: gold, bevel: 5, chisel: true });
      c.save(); c.beginPath(); c.arc(128, 120, 86, 0, TAU); c.clip();
      let g = c.createRadialGradient(128, 120, 20, 128, 120, 90); g.addColorStop(0, "#5b5148"); g.addColorStop(1, "#1c1a1e"); c.fillStyle = g; c.fillRect(0, 0, 256, 256);
      for (let i = 0; i < 13; i++) {
        let q = (i / 13) * TAU + 0.2, x = 128 + Math.cos(q) * 44, y = 120 + Math.sin(q) * 44; const pts = [[x, y]];
        for (let k = 0; k < 4; k++) { q += (((i * 7 + k * 5) % 9) - 4) * 0.06; x += Math.cos(q) * 13; y += Math.sin(q) * 13; pts.push([x, y]); }
        for (const [dx, w, k] of [[1.2, 3.4, "rgba(255,236,196,.35)"], [0, 3, "#0a0709"]]) { c.strokeStyle = k; c.lineWidth = w; c.lineJoin = "miter"; c.beginPath(); pts.forEach((p) => c.lineTo(p[0] + dx, p[1] + dx)); c.stroke(); }
      }
      c.restore();
      at(c, 128, 118, 0, 1.16, () => {
        relief(c, poly([-40, 46], [40, 46], [47, 84], [-47, 84]), { fill: enamel(...RUBY), bevel: 9 });
        fist(c, enamel(...RUBY));
        relief(c, box(-52, 74, 104, 15, 4), { fill: gold, bevel: 5, chisel: true });
        c.setLineDash([4, 3]); c.strokeStyle = "rgba(246,214,170,.7)"; c.lineWidth = 1.3; c.beginPath(); c.moveTo(-39, 66); c.lineTo(39, 66); c.stroke(); c.setLineDash([]);
      });
      star(c, 78, 74, 20);
    },
    // A171 rage awakening: an oni mask
    (c) => {
      fire(c, 128, 228, 238, 220, FLAME, 4.4);
      for (const s of [-1, 1]) {
        relief(c, flip(s, path("M24 86 Q54 64 54 14 Q88 56 66 104Z")), { fill: ivory("f3e6c8", "94693a"), bevel: 11 });
        etch(c, s > 0 ? "M160 70 Q182 62 194 62 M170 52 Q184 48 194 48" : "M96 70 Q74 62 62 62 M86 52 Q72 48 62 48", 1.4);
        relief(c, flip(s, path("M22 88 L38 72 L70 88 L64 106Z")), { fill: gold, bevel: 5, chisel: true });
      }
      relief(c, path("M128 70 Q190 66 196 118 Q198 172 164 210 L128 228 L92 210 Q58 172 60 118 Q66 66 128 70Z"), { fill: enamel("c9604c", "8f1a26", "30060d"), bevel: 24 });
      for (const s of [-1, 1]) {
        const f = (d) => flip(s, path(d));
        relief(c, f("M8 116 Q34 90 66 90 L59 112 Q34 110 12 130Z"), { fill: gold, bevel: 6, chisel: true });
        c.fillStyle = "#170307"; f("M14 134 Q36 114 56 118 Q50 142 22 146Z")(c);
        c.fillStyle = "#f3d892"; f("M22 137 Q38 122 50 124 Q44 139 26 143Z")(c); c.fillStyle = "#170307"; f("M36 128 L41 126 L39 139 L35 140Z")(c); glow(c, 128 + s * 37, 132, 20, "e9a23c", 0.7);
        relief(c, f("M30 176 L42 172 L36 208Z"), { fill: ivory("f8eed8", "b89668"), bevel: 4, ink: 1.4 });
      }
      etch(c, "M117 140 Q109 156 119 160 M139 140 Q147 156 137 160 M80 156 Q92 166 88 184 M176 156 Q164 166 168 184 M116 78 Q118 90 112 100 M140 78 Q138 90 144 100", 1.8);
      c.fillStyle = "#170307"; path("M88 180 Q128 164 168 180 Q160 208 128 208 Q96 208 88 180Z")(c);
      for (let i = -2; i <= 2; i++) relief(c, box(128 + i * 12 - 5, 177, 10, 13, 3), { fill: ivory("f8eed8", "b89668"), bevel: 3, ink: 1 });
      for (const s of [-1, 1]) relief(c, flip(s, path("M22 204 L36 204 L31 168Z")), { fill: ivory("f8eed8", "b89668"), bevel: 4, ink: 1.2 });
      gem(c, lozenge(128, 98, 10, 16), AMBER);
      star(c, 92, 92, 16);
    },
    // A172 clone commotion: a throwing star, its echoes and scroll clouds
    (c) => {
      const shur = () => {
        for (let i = 0; i < 4; i++) { relief(c, turn(0, 0, i * 90, path("M-8 -12 L-20 -44 Q-10 -80 20 -98 Q12 -62 26 -34 L12 -8Z")), { fill: i % 2 ? steel : metal("steel", 0.48), bevel: 12, chisel: true }); }
        for (let i = 0; i < 4; i++) at(c, 0, 0, i * 90, 1, () => etch(c, "M0 -26 Q-6 -52 8 -78", 1.5));
        relief(c, disc(0, 0, 28), { fill: gold, bevel: 7, chisel: true });
        dial(c, 0, 0, 23, 24, "2a1608", 0.7);
      };
      for (const [x, y, a] of [[62, 70, 0.5], [198, 188, 0.5]]) { c.save(); c.globalAlpha = a; at(c, x, y, 20, 0.62, shur); c.restore(); }
      const cloud = (x, y, k) => at(c, x, y, 0, k, () => {
        const mass = (grow) => (m) => { for (const [a, b, r] of [[-34, 6, 19], [-8, -8, 25], [24, 2, 21], [46, 12, 13]]) disc(a, b, r + grow)(m); box(-52 - grow, 8 - grow, 110 + grow * 2, 17 + grow * 2, 8 + grow)(m); };
        relief(c, mass(4), { fill: gold, bevel: 4, chisel: true });
        relief(c, mass(0), { fill: enamel("8ea3b6", "46596e", "18222f"), bevel: 8, ink: 1 });
        c.strokeStyle = hexa("ecd59c", 0.9); c.lineWidth = 2; c.lineCap = "round";
        c.stroke(new Path2D("M-43 8 a9 9 0 1 1 9 9 a13 13 0 0 1 -13 -13 M-17 -6 a11 11 0 1 1 11 11 a16 16 0 0 1 -16 -16 M15 4 a9 9 0 1 1 9 9 a13 13 0 0 1 -13 -13 M40 14 a6 6 0 1 1 6 6"));
      });
      at(c, 128, 128, 0, 1.06, () => { shur(); gem(c, lozenge(0, 0, 13, 15), EMERALD); });
      cloud(74, 206, 0.92); cloud(184, 44, 0.74);
      star(c, 160, 82, 20);
    },
    // C051 peerless under heaven: a sapphire eye among needles
    (c) => {
      rays(c, 128, 128, 56, 128, 48, "e2bd74", 0.85, 0.5);
      for (let i = 0; i < 12; i++) at(c, 128, 128, i * 30, 1, () => { if (i % 2) relief(c, poly([0, -104], [6, -74], [0, -56], [-6, -74]), { fill: gold, bevel: 4, chisel: true, ink: 1.4 }); else gem(c, [[0, -122], [11, -84], [0, -52], [-11, -84]], SAPPHIRE); });
      relief(c, path("M14 128 Q70 62 128 62 Q186 62 242 128 Q186 194 128 194 Q70 194 14 128Z"), { fill: gold, bevel: 7, chisel: true });
      etch(c, "M28 128 Q78 72 128 72 Q178 72 228 128 Q178 184 128 184 Q78 184 28 128Z", 1.6);
      relief(c, path(VIEW), { fill: ivory("f7f0de", "a59a92"), bevel: 14, ink: 1.6 });
      c.save(); c.clip(new Path2D(VIEW));
      let g = c.createLinearGradient(0, 78, 0, 116); g.addColorStop(0, "rgba(30,18,24,.6)"); g.addColorStop(1, "rgba(30,18,24,0)"); c.fillStyle = g; c.fillRect(30, 76, 200, 44);
      orb(c, 128, 128, 43, SAPPHIRE);
      for (let i = 0; i < 48; i++) { c.save(); c.translate(128, 128); c.rotate((i * TAU) / 48); c.strokeStyle = hexa(i % 2 ? "cfe2f2" : "0a1840", 0.55); c.lineWidth = 1; c.beginPath(); c.moveTo(0, -18); c.lineTo(0, i % 3 ? -36 : -41); c.stroke(); c.restore(); }
      c.restore();
      relief(c, disc(128, 128, 46, 42), { fill: gold, bevel: 2, ink: 0.8 });
      c.fillStyle = "#070a18"; c.beginPath(); c.arc(128, 128, 17, 0, TAU); c.fill(); c.fillStyle = "rgba(255,250,236,.92)"; c.beginPath(); c.ellipse(117, 113, 9, 6, -0.6, 0, TAU); c.fill(); c.fillStyle = "rgba(255,250,236,.5)"; c.beginPath(); c.arc(139, 141, 3.4, 0, TAU); c.fill();
      star(c, 198, 86, 18);
    },
    // C052 commander of shadows
    (c) => {
      fire(c, 128, 232, 240, 226, VIOLET, 7.7);
      for (const s of [-1, 1]) at(c, 128 + s * 12, 164, s * 42, 0.98, () => katana(c, 122, AMETHYST));
      glow(c, 128, 130, 92, "7d55b8", 0.4);
      old(c, 13, 128, 118, 172);
      relief(c, poly(...lozenge(128, 200, 25, 31)), { fill: gold, bevel: 5, chisel: true });
      gem(c, lozenge(128, 200, 17, 22), AMETHYST);
      star(c, 176, 84, 20);
    },
    // C053 limit break: a crystal rising out of broken chain
    (c) => {
      fire(c, 128, 234, 240, 232, GILT, 6.3);
      glow(c, 128, 130, 108, "ffe9ae", 0.4);
      const link = (x, y, r, k = 1) => relief(c, turn(x, y, r, (m) => { m.lineWidth = 9; m.beginPath(); m.roundRect(-12, -20, 24, 40, 12); m.stroke(); }, k), { fill: steel, bevel: 4.5 });
      for (const s of [-1, 1]) {
        link(128 + s * 98, 214, s * 62); link(128 + s * 80, 188, s * -18);
        relief(c, turn(128 + s * 66, 160, s * 12, (m) => { m.lineWidth = 9; m.lineCap = "butt"; m.beginPath(); m.arc(0, 0, 13, s > 0 ? -0.6 : 0.5, s > 0 ? 2.6 : 3.7); m.stroke(); }), { fill: steel, bevel: 4.5 });
      }
      relief(c, path("M128 10 L194 92 L163 92 L163 160 L128 194 L93 160 L93 92 L62 92Z"), { fill: gold, bevel: 11, chisel: true });
      gem(c, [[128, 38], [166, 84], [147, 88], [147, 150], [128, 169], [109, 150], [109, 88], [90, 84]], ["e6f1f8", "4c86c0", "0f2c62"], { table: 0.55 });
      star(c, 108, 58, 24);
    },
    // Three utility marks for the lobby: music, sound, help
    (c) => {
      relief(c, path("M92 60 L204 34 L204 172 A32 26 -14 1 1 182 150 L182 88 L114 104 L114 196 A32 26 -14 1 1 92 174Z"), { fill: gold, bevel: 11, chisel: true });
      gem(c, lozenge(148, 71, 13, 13), EMERALD);
      star(c, 196, 48, 20);
    },
    (c) => {
      relief(c, path("M34 98 L78 98 L134 48 L134 208 L78 158 L34 158Z"), { fill: gold, bevel: 13, chisel: true });
      for (const r of [34, 66]) relief(c, (m) => { m.lineWidth = 14; m.lineCap = "round"; m.beginPath(); m.arc(146, 128, r, -0.85, 0.85); m.stroke(); }, { fill: enamel(...EMERALD), bevel: 7 });
      star(c, 112, 78, 18);
    },
    (c) => {
      relief(c, path("M76 96 Q74 34 132 34 Q192 36 190 92 Q188 124 158 140 Q146 147 146 164 L112 164 Q110 128 136 114 Q154 104 154 90 Q154 68 132 68 Q110 68 110 96Z"), { fill: gold, bevel: 11, chisel: true });
      gem(c, lozenge(129, 200, 24, 25), SAPPHIRE, { ink: 2 });
      star(c, 98, 60, 18);
    },
  ];
  const out = createCanvas(S * 4, S * 5), oc = out.getContext("2d");
  icons.forEach((draw, i) => {
    const im = createCanvas(S, S), c = im.getContext("2d");
    c.scale(S / U, S / U);
    // Leave the same breathing room as the painted sheets.
    c.translate(U * 0.05, U * 0.05); c.scale(0.9, 0.9);
    draw(c);
    patina(c);
    oc.drawImage(im, (i % 4) * S, Math.floor(i / 4) * S);
  });
  return out;
};

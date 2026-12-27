// Lettering syllables, combat effects and the trophy. Effects are white so that they take any tint.
const R = require("./relief.cjs");
const { list } = require("./pack.cjs");
const { relief, metal, enamel, glow, star, gem, hexa, rgb } = R;
const TAU = Math.PI * 2;
const { items, add } = list();
const rr = (x, y, w, h, r) => (c) => { c.beginPath(); c.roundRect(x, y, w, h, r); c.fill(); };
const grad = (c, x0, y0, x1, y1, ...stops) => { const g = c.createLinearGradient(x0, y0, x1, y1); stops.forEach(([t, col]) => g.addColorStop(t, col)); return g; };
const poly = (...p) => (c) => { c.beginPath(); p.forEach((q) => c.lineTo(...q)); c.closePath(); c.fill(); };

// ---- Lettering. One cell per syllable; words are set at run time and pop in letter by letter.
// Turn calls, praise, wins, collabs and the counters above a seat.
const LETTERS = "내차례한번더좋은수멋진대단놀라운전설의콜보완성발동초월판승리최종우잭팟방어반사추가턴변환특규칙손기술중복패조커장+0123456789G";
const EM = 98, PAD = 8;
const letters = list();
for (const ch of new Set(LETTERS)) {
  const probe = R.createCanvas(8, 8).getContext("2d");
  probe.font = EM + "px Hero";
  const adv = probe.measureText(ch).width;
  const w = Math.ceil(adv + 2 * PAD);
  // The serif is thickened a little so that its hairlines survive on a phone.
  const write = (dy) => (q) => { q.font = EM + "px Hero"; q.textAlign = "center"; q.textBaseline = "alphabetic"; q.lineWidth = 3.2; q.lineJoin = "round"; q.fillText(ch, w / 2, 90 + dy); q.strokeText(ch, w / 2, 90 + dy); };
  letters.add(ch, w, 116, null, (c) => {
    c.save(); c.shadowColor = "rgba(5,6,10,.8)"; c.shadowBlur = 5 * 3; c.shadowOffsetY = 3 * 3; c.fillStyle = c.strokeStyle = "#0b0a0c"; write(1)(c); c.restore();
    for (let k = 3; k > 0; k -= 1) relief(c, write(k), { fill: () => rgb("1d1712"), bevel: 1, ink: 2.6, inkColor: "0e0b0a" });
    relief(c, write(0), { fill: (p) => { const lit = p.nx * -0.45 + p.ny * -0.85; const v = 0.94 - p.v * 0.1 + (lit > 0 ? lit * 0.16 : lit * 0.4); return [255 * v, 255 * v, 255 * v]; }, bevel: 4.5, chisel: true, ink: 2.4, inkColor: "16110e" });
  }, Math.round(adv));
}

// ---- Effects
add("slash", 340, 132, null, (c) => {
  const blade = (k, a) => { c.fillStyle = a; c.beginPath(); c.moveTo(4, 118); c.bezierCurveTo(60, 60 - 62 * k, 250, 12 - 26 * k, 336, 60); c.bezierCurveTo(250, 40 + 10 * k, 90, 70 + 16 * k, 4, 118); c.fill(); };
  c.save(); c.shadowColor = "#fff"; c.shadowBlur = 40; blade(0.55, "rgba(255,255,255,.55)"); c.restore();
  blade(0.4, "rgba(255,255,255,.75)"); blade(0.05, "#fff");
  for (let i = 0; i < 9; i++) { c.fillStyle = "rgba(255,255,255," + (0.35 + (i % 3) * 0.2) + ")"; c.beginPath(); c.ellipse(70 + i * 30, 84 - Math.sin(i * 0.5) * 40 + (i % 4) * 9, 12 + (i % 3) * 7, 1.4, -0.22 + i * 0.05, 0, TAU); c.fill(); }
});
// Engraved sunburst: fine needles of uneven length rather than a comic star.
add("impact", 230, 230, null, (c) => {
  c.translate(115, 115);
  const needles = (r, n, wide, o, col) => { c.fillStyle = col; for (let i = 0; i < n; i++) { const a = (i / n) * TAU + o, l = r * (0.62 + 0.38 * Math.abs(Math.sin(i * 2.7))); c.beginPath(); c.moveTo(Math.cos(a - wide) * 20, Math.sin(a - wide) * 20); c.lineTo(Math.cos(a) * l, Math.sin(a) * l); c.lineTo(Math.cos(a + wide) * 20, Math.sin(a + wide) * 20); c.closePath(); c.fill(); } };
  c.save(); c.shadowColor = "#fff"; c.shadowBlur = 24; needles(110, 22, 0.14, 0.1, "rgba(255,255,255,.5)"); c.restore();
  needles(113, 30, 0.1, 0, "rgba(255,255,255,.7)"); needles(84, 24, 0.13, 0.13, "#fff");
  glow(c, 0, 0, 78, "ffffff", 1); glow(c, 0, 0, 40, "ffffff", 1);
});
add("smoke", 132, 132, null, (c) => {
  for (let i = 0; i < 9; i++) { const a = (i / 9) * TAU, r = i ? 30 : 0, x = 66 + Math.cos(a) * r, y = 66 + Math.sin(a) * r, d = 25 + (i * 7) % 9; const g = c.createRadialGradient(x - 6, y - 8, 1, x, y, d); g.addColorStop(0, "rgba(255,255,255,.95)"); g.addColorStop(0.55, "rgba(226,228,240,.75)"); g.addColorStop(1, "rgba(170,174,196,0)"); c.fillStyle = g; c.beginPath(); c.arc(x, y, d, 0, TAU); c.fill(); }
});
add("bolt", 110, 280, null, (c) => {
  const pts = [[62, 2], [40, 62], [66, 78], [30, 148], [60, 160], [22, 226], [46, 236], [28, 278]];
  c.lineJoin = "miter"; c.lineCap = "round";
  const run = (w, col, p = pts) => { c.strokeStyle = col; c.lineWidth = w; c.beginPath(); p.forEach((q) => c.lineTo(...q)); c.stroke(); };
  c.save(); c.shadowColor = "#fff"; c.shadowBlur = 36; run(13, "rgba(255,255,255,.55)"); c.restore();
  run(9, "rgba(255,255,255,.8)"); run(4, "#fff");
  for (const b of [[[66, 78], [88, 104], [80, 112], [100, 142]], [[30, 148], [12, 170], [20, 178], [6, 200]], [[40, 62], [22, 80], [28, 88], [14, 106]]]) { run(5, "rgba(255,255,255,.5)", b); run(2, "#fff", b); }
});
// A drawn blaze: curling tongues around a bright heart, with loose sparks above.
add("flame", 150, 190, null, (c) => {
  const lick = (x, y, w, h, lean) => {
    c.beginPath();
    c.moveTo(x - w / 2, y);
    c.bezierCurveTo(x - w * 0.86, y - h * 0.34, x - w * 0.1 - lean * 0.5, y - h * 0.46, x + lean, y - h);
    c.bezierCurveTo(x + lean * 0.2 + w * 0.06, y - h * 0.66, x + w * 0.92, y - h * 0.44, x + w / 2, y);
    c.closePath();
    c.fill();
  };
  const blaze = (k, tone, blur) => {
    c.save();
    c.fillStyle = tone;
    c.shadowColor = tone;
    c.shadowBlur = blur * 3;
    const b = 182, m = 75;
    lick(m - 38 * k, b, 40 * k, 84 * k, -12 * k);
    lick(m + 40 * k, b, 38 * k, 98 * k, 13 * k);
    lick(m - 17 * k, b, 48 * k, 132 * k, -7 * k);
    lick(m + 19 * k, b, 50 * k, 118 * k, 10 * k);
    lick(m + 1 * k, b, 62 * k, 174 * k, 6 * k);
    c.beginPath(); c.ellipse(m, b - 6 * k, 60 * k, 13 * k, 0, 0, TAU); c.fill();
    c.restore();
  };
  blaze(1, "rgba(255,255,255,.42)", 9);
  blaze(0.93, "rgb(176,176,182)", 2);
  blaze(0.72, "rgb(226,226,230)", 3);
  blaze(0.46, "rgb(255,255,255)", 5);
  c.fillStyle = "rgba(255,255,255,.9)";
  for (const [x, y, r] of [[40, 58, 5], [112, 40, 4.5], [58, 24, 3.4], [100, 12, 2.6], [30, 88, 3]]) { c.beginPath(); c.moveTo(x, y - r * 2.4); c.quadraticCurveTo(x + r * 1.5, y, x, y + r); c.quadraticCurveTo(x - r * 1.5, y, x, y - r * 2.4); c.fill(); }
  // Let the root melt into whatever burns.
  c.globalCompositeOperation = "destination-in";
  c.fillStyle = grad(c, 0, 0, 0, 190, [0, "#000"], [0.84, "#000"], [1, "rgba(0,0,0,0)"]);
  c.fillRect(0, 0, 150, 190);
});
// Title card behind a headline: satin ground between double rules. Multiplied by the theme colour.
add("band", 512, 150, null, (c) => {
  c.fillStyle = grad(c, 0, 12, 0, 138, [0, "rgb(84,84,90)"], [0.2, "rgb(50,50,57)"], [0.5, "rgb(36,36,42)"], [0.8, "rgb(46,46,53)"], [1, "rgb(84,84,90)"]); c.fillRect(0, 12, 512, 126);
  for (let i = 0; i < 26; i++) { const y = 26 + ((i * 47) % 98), l = 160 + ((i * 83) % 230), x = (i * 131) % 512 - 100; const g = c.createLinearGradient(x, 0, x + l, 0); g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(0.5, "rgba(255,255,255," + (0.03 + (i % 4) * 0.018) + ")"); g.addColorStop(1, "rgba(255,255,255,0)"); c.fillStyle = g; c.fillRect(x, y, l, 1); }
  for (const [y, h] of [[8, 3.4], [15, 1.4], [138.6, 3.4], [133.6, 1.4]]) { c.fillStyle = "rgb(236,236,238)"; c.fillRect(0, y, 512, h); }
  c.globalCompositeOperation = "destination-in";
  c.fillStyle = grad(c, 0, 0, 512, 0, [0, "rgba(0,0,0,0)"], [0.08, "rgba(0,0,0,.85)"], [0.16, "#000"], [0.84, "#000"], [0.92, "rgba(0,0,0,.85)"], [1, "rgba(0,0,0,0)"]); c.fillRect(0, 0, 512, 150);
});
add("vignette", 128, 128, null, (c) => { const g = c.createRadialGradient(64, 64, 18, 64, 64, 90); g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(0.45, "rgba(255,255,255,.35)"); g.addColorStop(1, "rgba(255,255,255,1)"); c.fillStyle = g; c.fillRect(0, 0, 128, 128); });
// Rank mark: a cut brass lozenge, as inlaid on old card boxes.
add("grade", 52, 52, null, (c) => {
  relief(c, poly([26, 3], [43, 26], [26, 49], [9, 26]), { fill: metal("gold", 0.56), bevel: 9, chisel: true, ink: 2 });
  relief(c, poly([26, 16], [33.5, 26], [26, 36], [18.5, 26]), { fill: metal("gold", 0.74), bevel: 5, chisel: true, ink: 0.9 });
});

// ---- Trophy for the winner
add("trophy", 400, 388, null, (c) => {
  c.scale(400 / 340, 400 / 340);
  const g = metal("gold", 0.52);
  // Laurel
  for (const s of [-1, 1]) for (let i = 0; i < 9; i++) {
    const a = 0.42 + i * 0.27, x = 170 + s * Math.sin(a) * 126, y = 164 + Math.cos(a) * 132;
    for (const side of [0, 1]) relief(c, (m) => { m.save(); m.translate(x, y); m.rotate(s * (-a + (side ? 1.15 : -0.25)) + (s < 0 ? 0 : 0)); m.beginPath(); m.moveTo(0, 0); m.quadraticCurveTo(s * 17, -13, s * 40, 0); m.quadraticCurveTo(s * 17, 13, 0, 0); m.fill(); m.restore(); }, { fill: metal("gold", side ? 0.5 : 0.42), bevel: 7, chisel: true, ink: 1.4 });
  }
  // Handles
  for (const s of [-1, 1]) relief(c, (m) => { m.lineWidth = 15; m.lineCap = "round"; m.beginPath(); m.moveTo(170 + s * 62, 88); m.bezierCurveTo(170 + s * 136, 70, 170 + s * 122, 168, 170 + s * 42, 172); m.stroke(); }, { fill: g, bevel: 6, ink: 2 });
  // Foot
  relief(c, poly([112, 306], [120, 268], [220, 268], [228, 306]), { fill: enamel("4f7d69", "1d4a39", "0a2219"), bevel: 8, chisel: true, ink: 2 });
  relief(c, rr(104, 300, 132, 18, 6), { fill: g, bevel: 6, chisel: true, ink: 2 });
  relief(c, poly([150, 212], [190, 212], [198, 252], [216, 270], [124, 270], [142, 252]), { fill: g, bevel: 9, chisel: true, ink: 2 });
  // Bowl with deco fan
  relief(c, (m) => { m.beginPath(); m.moveTo(92, 58); m.lineTo(248, 58); m.bezierCurveTo(248, 150, 226, 196, 184, 218); m.lineTo(156, 218); m.bezierCurveTo(114, 196, 92, 150, 92, 58); m.fill(); }, { fill: g, bevel: 16, ink: 2.2 });
  c.save(); c.beginPath(); c.moveTo(106, 76); c.lineTo(234, 76); c.bezierCurveTo(232, 146, 214, 186, 180, 204); c.lineTo(160, 204); c.bezierCurveTo(126, 186, 108, 146, 106, 76); c.clip();
  for (let i = 0; i < 9; i++) { const a = -Math.PI / 2 + (i - 4) * 0.25; c.fillStyle = i % 2 ? "rgba(24,78,60,.96)" : "rgba(240,216,156,.26)"; c.beginPath(); c.moveTo(170, 212); c.lineTo(170 + Math.cos(a - 0.115) * 190, 212 + Math.sin(a - 0.115) * 190); c.lineTo(170 + Math.cos(a + 0.115) * 190, 212 + Math.sin(a + 0.115) * 190); c.fill(); }
  c.fillStyle = grad(c, 100, 0, 240, 0, [0, "rgba(255,255,255,.42)"], [0.22, "rgba(255,255,255,0)"], [0.7, "rgba(0,0,0,0)"], [1, "rgba(20,4,0,.55)"]); c.fillRect(80, 60, 180, 160); c.restore();
  relief(c, rr(82, 44, 176, 24, 10), { fill: metal("gold", 0.6), bevel: 8, ink: 2 });
  gem(c, [[170, 92], [200, 126], [170, 166], [140, 126]], "e9c0b4", "9c2f34", "470f14", { ink: 2 });
  // Crowning star
  relief(c, (m) => { m.beginPath(); for (let i = 0; i < 10; i++) { const a = (i * Math.PI) / 5, d = i % 2 ? 13 : 30; m.lineTo(170 + Math.sin(a) * d, 32 - Math.cos(a) * d); } m.closePath(); m.fill(); }, { fill: metal("gold", 0.66), bevel: 12, chisel: true, ink: 2 });
  star(c, 118, 66, 20);
});

module.exports = { items, letters: letters.items };

// Interface chrome: slices, plates, tiles, lights and the wordmark. Two texture pixels per layout unit.
const R = require("./relief.cjs");
const { createCanvas, relief, metal, enamel, ivory, glow, star, gem, hexa, rgb, mix, ramp } = R;
const { list } = require("./pack.cjs");
const TAU = Math.PI * 2, K = 3; // supersampling, see pack.cjs
const rr = (x, y, w, h, r) => (c) => { c.beginPath(); c.roundRect(x, y, w, h, r); c.fill(); };
const ring = (x, y, w, h, r, t) => (c) => { c.beginPath(); c.roundRect(x, y, w, h, r); c.roundRect(x + t, y + t, w - 2 * t, h - 2 * t, Math.max(1, r - t)); c.fill("evenodd"); };
// Stepped deco corners instead of plain rounding.
const deco = (x, y, w, h, s) => (c) => {
  const p = [[0, 2 * s], [s * 0.6, 2 * s], [s * 0.6, s * 0.6], [2 * s, s * 0.6], [2 * s, 0]];
  c.beginPath();
  p.forEach(([a, b]) => c.lineTo(x + a, y + b));
  p.slice().reverse().forEach(([a, b]) => c.lineTo(x + w - a, y + b));
  p.forEach(([a, b]) => c.lineTo(x + w - a, y + h - b));
  p.slice().reverse().forEach(([a, b]) => c.lineTo(x + a, y + h - b));
  c.closePath();
};
const hollow = (outer, inner) => (c) => { outer(c); c.fill(); c.save(); c.globalCompositeOperation = "destination-out"; inner(c); c.fill(); c.restore(); };
const grad = (c, x0, y0, x1, y1, ...stops) => { const g = c.createLinearGradient(x0, y0, x1, y1); stops.forEach(([t, col]) => g.addColorStop(t, col)); return g; };
const shadow = (c, f, blur, dy, a = 0.6) => { c.save(); c.shadowColor = "rgba(2,3,12," + a + ")"; c.shadowBlur = blur * K; c.shadowOffsetY = dy * K; c.fillStyle = "#05060e"; f(c); c.restore(); };

const { items, add } = list();

// ---- Buttons: gilded bezel, cut enamel face, bright upper facet, real thickness.
const tones = {
  primary: ["fff0a0", "ffc22e", "c9750a", "gold", "7a3c04"],
  go: ["a6ff9a", "26c65a", "067038", "gold", "043c22"],
  rune: ["8dfff0", "14b8a8", "075a62", "gold", "04343c"],
  ability: ["9adcff", "2a7dfa", "0c359e", "gold", "071c5c"],
  secondary: ["7f93d8", "3a4c93", "1a2456", "gold", "0c1230"],
  quiet: ["4b5a8c", "26315c", "141a38", "silver", "090c1e"],
  off: ["333b58", "232942", "181c30", "steel", "0b0d1a"],
  red: ["ff9c96", "e5304b", "850c30", "gold", "48041c"],
  split: ["f3b0ff", "b23fe6", "561394", "gold", "2c0754"],
};
for (const [name, [hi, mid, low, rim, wall]] of Object.entries(tones))
  add("btn_" + name, 104, 104, [34, 30, 34, 42], (c) => {
    const dull = name === "off";
    shadow(c, rr(5, 8, 94, 90, 21), 5, 2, 0.55);
    relief(c, rr(4, 10, 96, 89, 22), { fill: metal(rim, dull ? 0.24 : 0.3), bevel: 6, ink: 1.6 });
    c.fillStyle = "#" + wall; rr(8, 16, 88, 78, 18)(c);
    relief(c, rr(4, 3, 96, 87, 22), { fill: metal(rim, dull ? 0.36 : 0.56), bevel: 5, chisel: true, ink: 1.6 });
    c.fillStyle = "#" + wall; rr(10, 9, 84, 75, 17)(c);
    c.save(); rr(11.5, 10.5, 81, 72, 16)(c); c.beginPath(); c.roundRect(11.5, 10.5, 81, 72, 16); c.clip();
    c.fillStyle = grad(c, 0, 10, 0, 83, [0, "#" + mid], [0.45, "#" + mid], [1, "#" + low]); c.fillRect(0, 0, 104, 104);
    // Soft pool of light above, thin reflected light at the foot.
    c.fillStyle = grad(c, 0, 10, 0, 50, [0, hexa(hi, dull ? 0.25 : 0.95)], [0.55, hexa(hi, dull ? 0.08 : 0.34)], [1, hexa(hi, 0)]); c.fillRect(0, 0, 104, 104);
    c.fillStyle = grad(c, 0, 66, 0, 84, [0, hexa(hi, 0)], [1, hexa(hi, dull ? 0.05 : 0.38)]); c.fillRect(0, 60, 104, 30);
    c.restore();
    c.strokeStyle = grad(c, 0, 11, 0, 82, [0, dull ? "rgba(255,255,255,.18)" : "rgba(255,255,255,.95)"], [0.35, "rgba(255,255,255,.12)"], [1, "rgba(255,255,255,.22)"]);
    c.lineWidth = 1.5; c.beginPath(); c.roundRect(12.6, 11.6, 78.8, 69.8, 15); c.stroke();
  });

// ---- Panels
const lacquer = (c, x, y, w, h, a, b, f) => {
  c.save(); f(c); c.clip();
  c.fillStyle = grad(c, x, y, x, y + h, [0, a], [1, b]); c.fillRect(x, y, w, h);
  c.restore();
};
add("panel", 208, 208, [70, 70, 70, 70], (c) => {
  shadow(c, (q) => { deco(8, 8, 192, 192, 13)(q); q.fill(); }, 8, 3, 0.7);
  lacquer(c, 8, 8, 192, 192, "rgba(22,33,72,.985)", "rgba(8,12,32,.985)", deco(8, 8, 192, 192, 13));
  c.save(); deco(8, 8, 192, 192, 13)(c); c.clip(); glow(c, 104, 8, 120, "4c79ff", 0.3); c.restore();
  relief(c, hollow(deco(5, 5, 198, 198, 14), deco(10.5, 10.5, 187, 187, 12.5)), { fill: metal("gold", 0.55), bevel: 3, chisel: true, ink: 1.8 });
  c.strokeStyle = "rgba(255,214,120,.36)"; c.lineWidth = 1.2; deco(17, 17, 174, 174, 11)(c); c.stroke();
  // Fan ornament in every corner.
  for (const [x, y, s, t] of [[0, 0, 1, 1], [208, 0, -1, 1], [0, 208, 1, -1], [208, 208, -1, -1]]) {
    c.save(); c.translate(x, y); c.scale(s, t);
    for (let i = 0; i < 5; i++) { const a = (i + 0.5) * Math.PI / 10; c.strokeStyle = "rgba(255,214,120," + (i === 2 ? 0.75 : 0.42) + ")"; c.lineWidth = i === 2 ? 2 : 1.2; c.beginPath(); c.moveTo(26 + Math.cos(a) * 7, 26 + Math.sin(a) * 7); c.lineTo(26 + Math.cos(a) * (i === 2 ? 28 : 22), 26 + Math.sin(a) * (i === 2 ? 28 : 22)); c.stroke(); }
    c.restore();
    gem(c, [[0, -9], [9, 0], [0, 9], [-9, 0]].map(([a, b]) => [x + s * 17 + a, y + t * 17 + b]), "d8fff2", "18c79a", "04523f", { ink: 2 });
  }
});
add("well", 88, 88, [30, 30, 30, 30], (c) => {
  c.fillStyle = grad(c, 0, 2, 0, 86, [0, "rgba(4,6,20,.82)"], [1, "rgba(18,27,60,.74)"]); rr(3, 3, 82, 82, 18)(c);
  c.strokeStyle = grad(c, 0, 3, 0, 85, [0, "rgba(0,0,0,.85)"], [1, "rgba(150,180,255,.42)"]); c.lineWidth = 2; c.beginPath(); c.roundRect(3, 3, 82, 82, 18); c.stroke();
});
// Bright rim with a light bloom, tinted at run time for grades, targets and hot states.
add("rim", 112, 112, [44, 44, 44, 44], (c) => {
  c.save(); c.shadowColor = "#fff"; c.shadowBlur = 11 * K; c.fillStyle = "rgba(255,255,255,.9)"; ring(14, 14, 84, 84, 20, 3)(c); c.restore();
  c.fillStyle = "#fff"; ring(14, 14, 84, 84, 20, 3.4)(c);
});
// ---- Scoreboard plates
for (const [name, a, b, rim, light] of [["seat", "2c3b72", "0f1634", "silver", "7fa8ff"], ["seat_mine", "2a78d8", "0b2768", "silver", "9fe4ff"], ["seat_live", "f08a1c", "7c2408", "gold", "fff0a0"], ["seat_turn", "1fae5e", "064a34", "gold", "b8ffc8"]])
  add(name, 112, 112, [40, 40, 40, 40], (c) => {
    shadow(c, rr(6, 6, 100, 98, 20), 5, 2, 0.6);
    relief(c, rr(4, 4, 104, 102, 22), { fill: metal(rim, 0.5), bevel: 4, chisel: true, ink: 1.6 });
    c.fillStyle = grad(c, 0, 8, 0, 102, [0, "#" + a], [1, "#" + b]); rr(9, 9, 94, 92, 17)(c);
    c.save(); c.beginPath(); c.roundRect(9, 9, 94, 92, 17); c.clip(); glow(c, 56, 4, 70, light, 0.42); c.restore();
    c.strokeStyle = "rgba(255,255,255,.28)"; c.lineWidth = 1.3; c.beginPath(); c.roundRect(10.5, 10.5, 91, 89, 16); c.stroke();
  });
add("medal", 112, 112, null, (c) => {
  c.fillStyle = "#070a1c"; c.beginPath(); c.arc(56, 56, 46, 0, TAU); c.fill();
  relief(c, (q) => { q.beginPath(); q.arc(56, 56, 53, 0, TAU); q.arc(56, 56, 44, 0, TAU, true); q.fill(); }, { fill: metal("gold", 0.52), bevel: 4.5, ink: 1.5 });
  for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2 + Math.PI / 4, x = 56 + Math.cos(a) * 48.5, y = 56 + Math.sin(a) * 48.5; gem(c, [[x, y - 6], [x + 6, y], [x, y + 6], [x - 6, y]], "d8fff2", "18c79a", "04523f", { ink: 1.2 }); }
});
// ---- Table rim. The centre keeps the player's own felt colour.
add("table", 256, 256, [92, 92, 92, 92], (c) => {
  const inner = rr(17, 17, 222, 222, 20);
  c.save(); c.beginPath(); c.roundRect(14, 14, 228, 228, 24); c.clip();
  for (let i = 0; i < 16; i++) { c.strokeStyle = "rgba(0,3,14,.075)"; c.lineWidth = 6 + i * 5; c.beginPath(); c.roundRect(14, 14, 228, 228, 24); c.stroke(); }
  c.fillStyle = grad(c, 0, 14, 0, 64, [0, "rgba(0,2,12,.55)"], [1, "rgba(0,2,12,0)"]); c.fillRect(0, 0, 256, 70);
  c.restore();
  relief(c, ring(3, 3, 250, 250, 31, 13), { fill: (p) => { const wood = mix(rgb("3a1a12"), rgb("8a4526"), 0.5 + 0.35 * Math.sin(p.v * 60 + Math.sin(p.u * 9) * 2) * 0.4 + (p.ny * -0.5 + p.nx * -0.3)); return p.t > 0.96 ? wood : mix(wood, p.ny < 0 || p.nx < 0 ? [255, 214, 160] : [12, 4, 8], 0.35); }, bevel: 5, ink: 2 });
  relief(c, ring(14, 14, 228, 228, 22, 4.5), { fill: metal("gold", 0.55), bevel: 2.4, chisel: true, ink: 1 });
  c.strokeStyle = "rgba(255,220,140,.42)"; c.lineWidth = 1.3; deco(29, 29, 198, 198, 13)(c); c.stroke();
  for (const [x, y] of [[23, 23], [233, 23], [23, 233], [233, 233]]) {
    const s = x < 128 ? 1 : -1, t = y < 128 ? 1 : -1;
    c.save(); c.translate(x, y); c.scale(s, t);
    for (let i = 0; i < 7; i++) { const a = (i + 0.5) * Math.PI / 14; c.fillStyle = "rgba(255,216,130," + (0.6 - Math.abs(i - 3) * 0.1) + ")"; c.beginPath(); c.moveTo(Math.cos(a) * 14, Math.sin(a) * 14); c.lineTo(Math.cos(a - 0.05) * (52 - Math.abs(i - 3) * 5), Math.sin(a - 0.05) * (52 - Math.abs(i - 3) * 5)); c.lineTo(Math.cos(a + 0.05) * (52 - Math.abs(i - 3) * 5), Math.sin(a + 0.05) * (52 - Math.abs(i - 3) * 5)); c.fill(); }
    c.restore();
    relief(c, (q) => { q.beginPath(); q.arc(x, y, 13, 0, TAU); q.fill(); }, { fill: metal("gold", 0.5), bevel: 6, ink: 1.5 });
    gem(c, [[x, y - 9], [x + 9, y], [x, y + 9], [x - 9, y]], "ffd0c8", "f0304a", "6a0620", { ink: 1.4 });
  }
});
// ---- Augment cards: silver, gold, prismatic and transcendent
const cards = [["silver", "24427c", "0a1230", "78b8ff", ["f0faff", "4aa8ff", "123a90"]], ["gold", "54270c", "160704", "ffc64a", ["fff2b8", "ffae1f", "8a4204"]], ["prism", "3c1d80", "0e0628", "d68cff", ["ffe4ff", "c65cff", "4c0fa0"]], ["molten", "640e2b", "160208", "ff6a4a", ["ffe0b8", "ff4a2a", "7a0618"]]];
cards.forEach(([rim, a, b, light, stone], i) => {
  add("card_" + (i + 1), 224, 224, [80, 80, 80, 80], (c) => {
    const s = 12 + i;
    shadow(c, (q) => { deco(9, 11, 206, 202, s)(q); q.fill(); }, 8, 3, 0.7);
    lacquer(c, 9, 9, 206, 206, "#" + a, "#" + b, deco(9, 9, 206, 206, s));
    c.save(); deco(9, 9, 206, 206, s)(c); c.clip(); glow(c, 112, 60, 140, light, 0.36); glow(c, 112, 224, 90, light, 0.16); c.restore();
    relief(c, hollow(deco(5, 5, 214, 214, s + 1), deco(14, 14, 196, 196, s - 1)), { fill: metal(rim, 0.55), bevel: 4.6, chisel: true, ink: 1.8 });
    c.strokeStyle = hexa(light, 0.5); c.lineWidth = 1.4; deco(20, 20, 184, 184, s - 2)(c); c.stroke();
    for (const [x, y, sx, sy] of [[0, 0, 1, 1], [224, 0, -1, 1], [0, 224, 1, -1], [224, 224, -1, -1]]) {
      const plate = (q) => { q.save(); q.translate(x, y); q.scale(sx, sy); q.beginPath(); [[9, 9], [52 + i * 5, 9], [40 + i * 3, 20], [30, 20], [20, 30], [20, 40 + i * 3], [9, 52 + i * 5]].forEach((p) => q.lineTo(...p)); q.closePath(); q.fill(); q.restore(); };
      relief(c, plate, { fill: metal(rim, 0.5), bevel: 5, chisel: true, ink: 1.6 });
      const gx = x + sx * 20, gy = y + sy * 20, d = 8 + i;
      gem(c, [[gx, gy - d], [gx + d, gy], [gx, gy + d], [gx - d, gy]], ...stone, { ink: 1.6 });
    }
  });
  add("crest_" + (i + 1), 132, 56, null, (c) => {
    for (const s of [-1, 1]) for (let k = 0; k < 3; k++) relief(c, (q) => { q.beginPath(); [[0, 14 + k * 8], [62 - k * 14, 20 + k * 7], [52 - k * 14, 27 + k * 7], [0, 26 + k * 8]].forEach(([x, y]) => q.lineTo(66 + s * x, y)); q.closePath(); q.fill(); }, { fill: metal(rim, 0.52), bevel: 3.5, chisel: true, ink: 1.6 });
    const n = i === 0 ? 4 : i === 1 ? 6 : 8;
    const pts = Array.from({ length: n }, (_, k) => { const q = (k / n) * TAU - Math.PI / 2; return [66 + Math.cos(q) * 20, 28 + Math.sin(q) * 23]; });
    relief(c, (q) => { q.beginPath(); pts.forEach(([x, y]) => q.lineTo(66 + (x - 66) * 1.22, 28 + (y - 28) * 1.16)); q.closePath(); q.fill(); }, { fill: metal(rim, 0.55), bevel: 4, chisel: true, ink: 1.4 });
    gem(c, pts.map(([x, y]) => [66 + (x - 66) * 0.9, 28 + (y - 28) * 0.88]), ...stone, { ink: 1.5 });
    star(c, 58, 18, 11);
  });
});
// ---- Ivory pieces. The face and the side wall are tinted by the chosen skin.
add("tile_side", 112, 144, null, (c) => {
  shadow(c, rr(7, 12, 98, 124, 18), 5, 3, 0.75);
  relief(c, rr(5, 8, 102, 129, 19), { fill: (p) => { const v = 0.93 - p.v * 0.4 + (p.nx * -0.25 + p.ny * -0.2); return [255 * v, 255 * v, 255 * v]; }, bevel: 8, ink: 1.4, inkColor: "1a1020" });
});
add("tile_face", 112, 144, null, (c) => {
  relief(c, rr(5, 4, 102, 124, 19), { fill: (p) => { const lit = p.nx * -0.45 + p.ny * -0.85; let v = 0.985 - p.v * 0.09 + (lit > 0 ? lit * 0.06 : lit * 0.34); v += p.t < 1 ? 0.01 : 0; return [255 * v, 253 * v, 250 * v]; }, bevel: 9, soft: 1.4, ink: 0 });
  // Shallow thumb rest, the classic mark of a real rack tile.
  c.save(); c.beginPath(); c.ellipse(56, 97, 21, 19, 0, 0, TAU); c.clip();
  c.fillStyle = grad(c, 0, 78, 0, 116, [0, "rgba(70,48,40,.30)"], [0.5, "rgba(120,96,80,.07)"], [1, "rgba(255,255,255,.95)"]); c.fillRect(20, 70, 72, 50); c.restore();
  c.fillStyle = grad(c, 0, 5, 0, 44, [0, "rgba(255,255,255,.95)"], [1, "rgba(255,255,255,0)"]); rr(12, 9, 88, 36, 13)(c);
});
// ---- Light and scenery parts, white so that they take any tint.
add("glow", 128, 128, null, (c) => { const g = c.createRadialGradient(64, 64, 0, 64, 64, 64); for (let i = 0; i <= 10; i++) g.addColorStop(i / 10, "rgba(255,255,255," + Math.pow(1 - i / 10, 2.2) + ")"); c.fillStyle = g; c.fillRect(0, 0, 128, 128); });
add("rays", 256, 256, null, (c) => {
  c.translate(128, 128);
  for (let i = 0; i < 24; i++) { const a = (i / 24) * TAU, w = i % 2 ? 0.045 : 0.085, l = i % 2 ? 104 : 127; const g = c.createRadialGradient(0, 0, 16, 0, 0, l); g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(0.25, "rgba(255,255,255,.85)"); g.addColorStop(1, "rgba(255,255,255,0)"); c.fillStyle = g; c.beginPath(); c.moveTo(0, 0); c.lineTo(Math.cos(a - w) * l, Math.sin(a - w) * l); c.lineTo(Math.cos(a + w) * l, Math.sin(a + w) * l); c.fill(); }
});
add("sigil", 256, 256, null, (c) => {
  c.translate(128, 128); c.strokeStyle = c.fillStyle = "#fff";
  for (const [r, w] of [[124, 2.4], [117, 1], [96, 1.4], [70, 1], [66, 2]]) { c.lineWidth = w; c.beginPath(); c.arc(0, 0, r, 0, TAU); c.stroke(); }
  for (let i = 0; i < 72; i++) { c.save(); c.rotate((i / 72) * TAU); c.fillRect(-0.7, -116, 1.4, i % 6 ? 6 : 13); c.restore(); }
  c.lineWidth = 1.6; for (let k = 0; k < 3; k++) { c.save(); c.rotate((k * TAU) / 12); c.strokeRect(-68, -68, 136, 136); c.restore(); }
  for (let i = 0; i < 12; i++) { c.save(); c.rotate((i / 12) * TAU); c.beginPath(); c.moveTo(0, -112); c.lineTo(5, -104); c.lineTo(0, -92); c.lineTo(-5, -104); c.fill(); c.lineWidth = 1.2; c.beginPath(); c.arc(0, -82, 8, 0, TAU); c.stroke(); c.restore(); }
});
add("wave", 192, 192, null, (c) => { const g = c.createRadialGradient(96, 96, 52, 96, 96, 96); g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(0.62, "rgba(255,255,255,.28)"); g.addColorStop(0.84, "rgba(255,255,255,1)"); g.addColorStop(0.9, "rgba(255,255,255,.75)"); g.addColorStop(1, "rgba(255,255,255,0)"); c.fillStyle = g; c.fillRect(0, 0, 192, 192); });
add("flare", 128, 128, null, (c) => { star(c, 64, 64, 60, "#fff", 0.055); glow(c, 64, 64, 34, "ffffff", 0.9); });
add("streak", 256, 32, null, (c) => { c.save(); c.scale(1, 0.125); const g = c.createRadialGradient(150, 128, 0, 150, 128, 128); g.addColorStop(0, "#fff"); g.addColorStop(0.3, "rgba(255,255,255,.8)"); g.addColorStop(1, "rgba(255,255,255,0)"); c.fillStyle = g; c.beginPath(); c.moveTo(0, 128); c.quadraticCurveTo(150, -40, 256, 128); c.quadraticCurveTo(150, 296, 0, 128); c.fill(); c.restore(); });
add("shard", 64, 96, null, (c) => { gem(c, [[32, 4], [56, 40], [38, 92], [8, 52]], "ffffff", "c8d4ec", "6f7fae", { ink: 1.5 }); });
add("coin", 72, 72, null, (c) => { relief(c, (q) => { q.beginPath(); q.arc(36, 36, 33, 0, TAU); q.fill(); }, { fill: metal("gold", 0.5), bevel: 7, ink: 1.8 }); relief(c, (q) => { q.beginPath(); q.arc(36, 36, 23, 0, TAU); q.arc(36, 36, 20, 0, TAU, true); q.fill(); }, { fill: metal("gold", 0.6), bevel: 1.6, ink: 0 }); gem(c, [[36, 22], [47, 36], [36, 50], [25, 36]], "d8fff2", "18c79a", "04523f", { ink: 1.2 }); star(c, 22, 18, 12); });
// ---- Small furniture
// Augment chip: smoked glass in a bright rim, tinted by grade.
add("chip", 96, 84, [30, 30, 30, 34], (c) => {
  shadow(c, rr(6, 6, 84, 71, 14), 4, 2, 0.6);
  relief(c, rr(4, 4, 88, 74, 15), { fill: metal("silver", 0.62), bevel: 4, chisel: true, ink: 1.6 });
  c.fillStyle = grad(c, 0, 8, 0, 74, [0, "rgb(74,76,92)"], [0.5, "rgb(38,38,50)"], [1, "rgb(24,24,34)"]); rr(8.5, 8.5, 79, 65, 10.5)(c);
  c.fillStyle = grad(c, 0, 9, 0, 40, [0, "rgba(255,255,255,.34)"], [1, "rgba(255,255,255,0)"]); rr(11, 10.5, 74, 26, 8)(c);
});
for (const [name, hi, mid, low] of [["orb_red", "ffb0a8", "f02a48", "7c0424"], ["orb_blue", "a9d4ff", "2f6bea", "0a1f74"], ["orb_gold", "fff0a8", "ffb61e", "a65a04"]])
  add(name, 60, 60, null, (c) => {
    shadow(c, rr(5, 5, 50, 50, 25), 4, 2, 0.7);
    relief(c, rr(3, 3, 54, 54, 27), { fill: metal("gold", 0.56), bevel: 4.5, ink: 1.6 });
    relief(c, rr(8, 8, 44, 44, 22), { fill: enamel(hi, mid, low), bevel: 9, ink: 1.2 });
  });
// Race markers: an empty socket and a lit topaz.
add("pip_off", 44, 32, null, (c) => {
  c.fillStyle = "rgba(4,6,18,.8)"; rr(3, 5, 38, 22, 10)(c);
  c.strokeStyle = "rgba(190,210,255,.38)"; c.lineWidth = 1.6; c.beginPath(); c.roundRect(3.5, 5.5, 37, 21, 10); c.stroke();
});
add("pip_on", 44, 32, null, (c) => {
  glow(c, 22, 16, 22, "ffc23a", 0.7);
  relief(c, rr(3, 5, 38, 22, 11), { fill: enamel("fff6b8", "ffb81e", "b85c02"), bevel: 7, ink: 1.8 });
});
// Timer rail and its liquid. The liquid is white so that urgency can recolour it.
add("rail", 64, 28, [14, 12, 14, 12], (c) => {
  c.fillStyle = "rgba(3,5,16,.85)"; rr(2, 3, 60, 22, 11)(c);
  c.strokeStyle = grad(c, 0, 3, 0, 25, [0, "rgba(0,0,0,.9)"], [1, "rgba(200,220,255,.55)"]); c.lineWidth = 1.8; c.beginPath(); c.roundRect(2.5, 3.5, 59, 21, 10.5); c.stroke();
});
add("liquid", 48, 24, [12, 10, 12, 10], (c) => {
  relief(c, rr(1, 1, 46, 22, 11), { fill: (p) => { const v = 1.02 - p.v * 0.34 + (p.ny * -0.22); return [255 * v, 255 * v, 255 * v]; }, bevel: 6, ink: 0 });
  c.fillStyle = "rgba(255,255,255,.85)"; rr(6, 4, 36, 5, 2.5)(c);
});
// Small ribbon behind words that pop from a seat.
add("tag", 128, 60, [44, 26, 44, 30], (c) => {
  const f = (q) => { q.beginPath(); [[14, 5], [114, 5], [124, 28], [114, 51], [14, 51], [4, 28]].forEach((p) => q.lineTo(...p)); q.closePath(); q.fill(); };
  shadow(c, f, 5, 2, 0.7);
  relief(c, f, { fill: metal("silver", 0.62), bevel: 4, chisel: true, ink: 1.8 });
  const g = (q) => { q.beginPath(); [[17, 9.5], [111, 9.5], [119, 28], [111, 46.5], [17, 46.5], [9, 28]].forEach((p) => q.lineTo(...p)); q.closePath(); q.fill(); };
  c.fillStyle = grad(c, 0, 9, 0, 47, [0, "rgb(236,236,240)"], [0.5, "rgb(170,170,180)"], [1, "rgb(104,104,118)"]); g(c);
  c.fillStyle = grad(c, 0, 9, 0, 28, [0, "rgba(255,255,255,.75)"], [1, "rgba(255,255,255,0)"]); c.beginPath(); [[19, 11], [109, 11], [114, 24], [14, 24]].forEach((p) => c.lineTo(...p)); c.fill();
});
// Hollow metal border laid over coloured cards.
add("frame", 72, 72, [24, 24, 24, 24], (c) => {
  relief(c, (q) => { q.beginPath(); q.roundRect(3, 3, 66, 66, 13); q.roundRect(7.4, 7.4, 57.2, 57.2, 9); q.fill("evenodd"); }, { fill: metal("silver", 0.66), bevel: 4, chisel: true, ink: 1.6 });
  c.strokeStyle = "rgba(4,6,18,.5)"; c.lineWidth = 1.4; c.beginPath(); c.roundRect(8.4, 8.4, 55.2, 55.2, 8.4); c.stroke();
});
// ---- Wordmark
const logo = (c) => {
  const word = (t, x, y, size, sk) => (q) => { q.save(); q.translate(x, y); q.transform(1, sk, -0.09, 1, 0, 0); q.font = size + "px Lilita"; q.textAlign = "center"; q.fillText(t, 0, 0); q.restore(); };
  c.save(); c.translate(256, 122); c.scale(1, 0.55); for (let i = 0; i < 20; i++) { const a = (i / 20) * TAU; const g = c.createRadialGradient(0, 0, 30, 0, 0, 250); g.addColorStop(0, "rgba(255,190,70,.7)"); g.addColorStop(1, "rgba(255,150,40,0)"); c.fillStyle = g; c.beginPath(); c.moveTo(0, 0); c.lineTo(Math.cos(a - 0.07) * 250, Math.sin(a - 0.07) * 250); c.lineTo(Math.cos(a + 0.07) * 250, Math.sin(a + 0.07) * 250); c.fill(); } c.restore();
  const one = word("RUMMY", 240, 112, 128, -0.055), two = word("CHAOS", 268, 220, 138, -0.055);
  for (const [w, f, base] of [["R", one, "ivory"], ["C", two, "gold"]]) {
    // Thick extruded body first, then a gilded lip and the polished face.
    for (let k = 9; k > 0; k--) { c.save(); c.translate(0, k); c.lineJoin = "round"; c.restore(); relief(c, (q) => { q.translate(0, k); f(q); }, { fill: () => rgb(k > 8 ? "0a0716" : base === "gold" ? "8a2a08" : "7c4a1c"), bevel: 1, ink: k === 9 ? 8 : 4, inkColor: "0c0a20" }); }
    relief(c, f, { fill: metal("gold", 0.5), bevel: 4, chisel: true, ink: 3.2, inkColor: "4a1c04" });
    if (base === "ivory") relief(c, f, { fill: (p) => { const r = clampRow(p.v); return p.d < 3.2 ? metal("gold", 0.58)(p) : mix(rgb("ffffff"), rgb("cfdcff"), r); }, bevel: 8, ink: 0 });
    else relief(c, f, { fill: (p) => { const r = clampRow(p.v); return p.d < 3.2 ? metal("gold", 0.75)(p) : mix(r < 0.5 ? rgb("ffef8a") : rgb("ffb01e"), rgb("ff5a2a"), Math.max(0, r - 0.55) * 1.7); }, bevel: 8, ink: 0 });
  }
  gem(c, [[452, 22], [474, 48], [452, 78], [430, 48]], "ffd0c8", "f0304a", "6a0620", { ink: 3 });
  gem(c, [[42, 172], [60, 194], [42, 220], [24, 194]], "c9f6ff", "2f8bff", "0a1f7c", { ink: 3 });
  star(c, 86, 40, 24); star(c, 436, 142, 26); star(c, 300, 128, 15);
};
function clampRow(v) { return Math.min(1, Math.max(0, v)); }

module.exports = { items, logo };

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
// Label frame with bitten corners, as on old playing cards and tins.
const ticket = (c, x, y, w, h, r) => {
  c.beginPath();
  c.arc(x, y, r, Math.PI / 2, 0, true);
  c.arc(x + w, y, r, Math.PI, Math.PI / 2, true);
  c.arc(x + w, y + h, r, -Math.PI / 2, Math.PI, true);
  c.arc(x, y + h, r, 0, -Math.PI / 2, true);
  c.closePath();
};
const hollow = (outer, inner) => (c) => { outer(c); c.fill(); c.save(); c.globalCompositeOperation = "destination-out"; inner(c); c.fill(); c.restore(); };
const grad = (c, x0, y0, x1, y1, ...stops) => { const g = c.createLinearGradient(x0, y0, x1, y1); stops.forEach(([t, col]) => g.addColorStop(t, col)); return g; };
const shadow = (c, f, blur, dy, a = 0.6) => { c.save(); c.shadowColor = "rgba(2,3,12," + a + ")"; c.shadowBlur = blur * K; c.shadowOffsetY = dy * K; c.fillStyle = "#05060e"; f(c); c.restore(); };

const { items, add } = list();

// ---- Buttons: slim brass bezel, satin lacquer and a hairline label frame.
// light, body, foot, rim, wall, hairline
const tones = {
  primary: ["f6e6b8", "d0a65a", "9a7231", "gold", "35230c", "4a3110"],
  go: ["7fae93", "2c6648", "15402c", "gold", "0a1f15", "e3c88a"],
  rune: ["86aeb2", "2b5d66", "14353c", "gold", "091b20", "e3c88a"],
  ability: ["8fa6c4", "33537c", "182c48", "gold", "0a1626", "e3c88a"],
  secondary: ["8d97a8", "363f50", "1d2330", "gold", "0b0e15", "d9c08a"],
  quiet: ["7c8494", "272e3b", "161a24", "silver", "090b11", "9aa2b0"],
  off: ["4a505d", "242934", "191d26", "steel", "0a0c12", null],
  red: ["c48a82", "7d2a2e", "471317", "gold", "210709", "e8c391"],
  split: ["a68fb2", "563a64", "2f1d3a", "gold", "170c1e", "e3c88a"],
};
for (const [name, [hi, mid, low, rim, wall, line]] of Object.entries(tones))
  add("btn_" + name, 104, 104, [34, 30, 34, 42], (c) => {
    const dull = name === "off";
    shadow(c, rr(5, 8, 94, 90, 13), 5, 2, 0.5);
    relief(c, rr(4, 9, 96, 90, 14), { fill: metal(rim, dull ? 0.16 : 0.24), bevel: 3, ink: 1.4 });
    relief(c, rr(4, 3, 96, 89, 14), { fill: metal(rim, dull ? 0.3 : 0.54), bevel: 3, chisel: true, ink: 1.4 });
    c.fillStyle = "#" + wall; rr(7.6, 6.6, 88.8, 81.8, 11)(c);
    c.save(); c.beginPath(); c.roundRect(9, 8, 86, 79, 10); c.clip();
    c.fillStyle = grad(c, 0, 8, 0, 87, [0, "#" + mid], [0.4, "#" + mid], [1, "#" + low]); c.fillRect(0, 0, 104, 104);
    c.fillStyle = grad(c, 0, 8, 0, 60, [0, hexa(hi, dull ? 0.1 : 0.34)], [1, hexa(hi, 0)]); c.fillRect(0, 0, 104, 104);
    c.restore();
    c.strokeStyle = grad(c, 0, 8, 0, 40, [0, hexa(hi, dull ? 0.2 : 0.75)], [1, hexa(hi, 0)]);
    c.lineWidth = 1.2; c.beginPath(); c.roundRect(9.8, 8.8, 84.4, 77.4, 9.4); c.stroke();
    if (line) { c.strokeStyle = hexa(line, name === "primary" ? 0.5 : 0.46); c.lineWidth = 1.3; ticket(c, 14.5, 13.5, 75, 68, 6); c.stroke(); }
  });

// ---- Panels
// Diamond-cut brass stud.
const stud = (c, x, y, r) => relief(c, (q) => { q.beginPath(); [[0, -r], [r, 0], [0, r], [-r, 0]].forEach(([a, b]) => q.lineTo(x + a, y + b)); q.closePath(); q.fill(); }, { fill: metal("gold", 0.56), bevel: r * 0.7, chisel: true, ink: 1.4 });
const lacquer = (c, x, y, w, h, a, b, f) => {
  c.save(); f(c); c.clip();
  c.fillStyle = grad(c, x, y, x, y + h, [0, a], [1, b]); c.fillRect(x, y, w, h);
  c.restore();
};
add("panel", 208, 208, [70, 70, 70, 70], (c) => {
  shadow(c, (q) => { deco(8, 8, 192, 192, 13)(q); q.fill(); }, 8, 3, 0.7);
  lacquer(c, 8, 8, 192, 192, "rgba(28,34,47,.985)", "rgba(11,14,21,.985)", deco(8, 8, 192, 192, 13));
  c.save(); deco(8, 8, 192, 192, 13)(c); c.clip(); glow(c, 104, 0, 120, "c8a878", 0.1); c.restore();
  relief(c, hollow(deco(5, 5, 198, 198, 14), deco(10.5, 10.5, 187, 187, 12.5)), { fill: metal("gold", 0.55), bevel: 3, chisel: true, ink: 1.8 });
  c.strokeStyle = "rgba(222,192,132,.38)"; c.lineWidth = 1.2; deco(17, 17, 174, 174, 11)(c); c.stroke();
  // Fan ornament in every corner.
  for (const [x, y, s, t] of [[0, 0, 1, 1], [208, 0, -1, 1], [0, 208, 1, -1], [208, 208, -1, -1]]) {
    c.save(); c.translate(x, y); c.scale(s, t);
    for (let i = 0; i < 5; i++) { const a = (i + 0.5) * Math.PI / 10; c.strokeStyle = "rgba(222,192,132," + (i === 2 ? 0.62 : 0.34) + ")"; c.lineWidth = i === 2 ? 1.8 : 1.1; c.beginPath(); c.moveTo(26 + Math.cos(a) * 7, 26 + Math.sin(a) * 7); c.lineTo(26 + Math.cos(a) * (i === 2 ? 28 : 22), 26 + Math.sin(a) * (i === 2 ? 28 : 22)); c.stroke(); }
    c.restore();
    stud(c, x + s * 17, y + t * 17, 6.5);
  }
});
add("well", 88, 88, [30, 30, 30, 30], (c) => {
  c.fillStyle = grad(c, 0, 2, 0, 86, [0, "rgba(5,7,11,.80)"], [1, "rgba(24,29,40,.72)"]); rr(3, 3, 82, 82, 12)(c);
  c.strokeStyle = grad(c, 0, 3, 0, 85, [0, "rgba(0,0,0,.85)"], [1, "rgba(214,192,148,.34)"]); c.lineWidth = 1.8; c.beginPath(); c.roundRect(3, 3, 82, 82, 12); c.stroke();
});
// Bright rim with a light bloom, tinted at run time for grades, targets and hot states.
add("rim", 112, 112, [44, 44, 44, 44], (c) => {
  c.save(); c.shadowColor = "#fff"; c.shadowBlur = 11 * K; c.fillStyle = "rgba(255,255,255,.9)"; ring(14, 14, 84, 84, 20, 3)(c); c.restore();
  c.fillStyle = "#fff"; ring(14, 14, 84, 84, 20, 3.4)(c);
});
// ---- Scoreboard plates
for (const [name, a, b, rim, light] of [["seat", "2b323f", "12151c", "silver", "a3adbd"], ["seat_mine", "2c4459", "111e2a", "gold", "a9c0d2"], ["seat_live", "7b5726", "2b1a0a", "gold", "f2d79b"], ["seat_turn", "2f6a4c", "103224", "gold", "bfe0cc"]])
  add(name, 112, 112, [40, 40, 40, 40], (c) => {
    shadow(c, rr(6, 6, 100, 98, 13), 5, 2, 0.55);
    relief(c, rr(4, 4, 104, 102, 14), { fill: metal(rim, name === "seat" ? 0.36 : 0.52), bevel: 3, chisel: true, ink: 1.4 });
    c.fillStyle = grad(c, 0, 8, 0, 102, [0, "#" + a], [1, "#" + b]); rr(7.8, 7.8, 96.4, 94.4, 11)(c);
    c.save(); c.beginPath(); c.roundRect(7.8, 7.8, 96.4, 94.4, 11); c.clip(); glow(c, 56, 0, 70, light, name === "seat_live" ? 0.3 : 0.16); c.restore();
    c.strokeStyle = hexa(light, 0.3); c.lineWidth = 1.2; c.beginPath(); c.roundRect(8.8, 8.8, 94.4, 92.4, 10); c.stroke();
  });
add("medal", 112, 112, null, (c) => {
  c.fillStyle = "#0a0c12"; c.beginPath(); c.arc(56, 56, 46, 0, TAU); c.fill();
  relief(c, (q) => { q.beginPath(); q.arc(56, 56, 53, 0, TAU); q.arc(56, 56, 44, 0, TAU, true); q.fill(); }, { fill: metal("gold", 0.52), bevel: 4.5, ink: 1.5 });
  for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2 + Math.PI / 4, x = 56 + Math.cos(a) * 48.5, y = 56 + Math.sin(a) * 48.5; stud(c, x, y, 5); }
});
// ---- Table rim. The centre keeps the player's own felt colour.
add("table", 256, 256, [92, 92, 92, 92], (c) => {
  const inner = rr(17, 17, 222, 222, 20);
  c.save(); c.beginPath(); c.roundRect(14, 14, 228, 228, 24); c.clip();
  for (let i = 0; i < 16; i++) { c.strokeStyle = "rgba(0,3,14,.075)"; c.lineWidth = 6 + i * 5; c.beginPath(); c.roundRect(14, 14, 228, 228, 24); c.stroke(); }
  c.fillStyle = grad(c, 0, 14, 0, 64, [0, "rgba(0,2,12,.55)"], [1, "rgba(0,2,12,0)"]); c.fillRect(0, 0, 256, 70);
  c.restore();
  relief(c, ring(3, 3, 250, 250, 31, 13), { fill: (p) => { const wood = mix(rgb("2a1410"), rgb("6b3720"), 0.5 + 0.35 * Math.sin(p.v * 60 + Math.sin(p.u * 9) * 2) * 0.4 + (p.ny * -0.5 + p.nx * -0.3)); return p.t > 0.96 ? wood : mix(wood, p.ny < 0 || p.nx < 0 ? [226, 190, 142] : [10, 5, 5], 0.35); }, bevel: 5, ink: 2 });
  relief(c, ring(14, 14, 228, 228, 22, 4.5), { fill: metal("gold", 0.55), bevel: 2.4, chisel: true, ink: 1 });
  c.strokeStyle = "rgba(226,198,140,.40)"; c.lineWidth = 1.3; deco(29, 29, 198, 198, 13)(c); c.stroke();
  for (const [x, y] of [[23, 23], [233, 23], [23, 233], [233, 233]]) {
    const s = x < 128 ? 1 : -1, t = y < 128 ? 1 : -1;
    c.save(); c.translate(x, y); c.scale(s, t);
    for (let i = 0; i < 7; i++) { const a = (i + 0.5) * Math.PI / 14; c.fillStyle = "rgba(226,196,134," + (0.52 - Math.abs(i - 3) * 0.09) + ")"; c.beginPath(); c.moveTo(Math.cos(a) * 14, Math.sin(a) * 14); c.lineTo(Math.cos(a - 0.05) * (52 - Math.abs(i - 3) * 5), Math.sin(a - 0.05) * (52 - Math.abs(i - 3) * 5)); c.lineTo(Math.cos(a + 0.05) * (52 - Math.abs(i - 3) * 5), Math.sin(a + 0.05) * (52 - Math.abs(i - 3) * 5)); c.fill(); }
    c.restore();
    relief(c, (q) => { q.beginPath(); q.arc(x, y, 13, 0, TAU); q.fill(); }, { fill: metal("gold", 0.5), bevel: 6, ink: 1.5 });
    relief(c, (q) => { q.beginPath(); q.arc(x, y, 7, 0, TAU); q.fill(); }, { fill: enamel("6f8f80", "1f4636", "0b2018"), bevel: 5, ink: 1.2 });
  }
});
// ---- Augment cards: silver, gold, prismatic and transcendent
const cards = [["silver", "323a47", "11141b", "aab8ca", ["eef2f6", "8c9cb0", "37424f"]], ["gold", "4b321b", "150c06", "dcb468", ["faecc6", "cc9640", "6a4412"]], ["prism", "3d2f50", "120c1a", "b49cce", ["efe4f6", "92709f", "3c2450"]], ["molten", "571c1e", "160606", "d98a66", ["f8dcc4", "b2433a", "561412"]]];
cards.forEach(([rim, a, b, light, stone], i) => {
  add("card_" + (i + 1), 224, 224, [80, 80, 80, 80], (c) => {
    const s = 12 + i;
    shadow(c, (q) => { deco(9, 11, 206, 202, s)(q); q.fill(); }, 8, 3, 0.7);
    lacquer(c, 9, 9, 206, 206, "#" + a, "#" + b, deco(9, 9, 206, 206, s));
    c.save(); deco(9, 9, 206, 206, s)(c); c.clip(); glow(c, 112, 50, 140, light, 0.2); glow(c, 112, 224, 90, light, 0.08); c.restore();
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
  c.fillStyle = grad(c, 0, 5, 0, 44, [0, "rgba(255,255,255,.6)"], [1, "rgba(255,255,255,0)"]); rr(11, 8, 90, 36, 13)(c);
});
// Numerals of the pieces in two sizes, white so that every suit can ink them.
for (const [key, tall] of [["n", 56], ["s", 29]])
  for (const mark of [..."123456789", "10", "11", "12", "13", "J"]) {
    const probe = createCanvas(8, 8).getContext("2d"), set = (q, em) => (q.font = em + "px Mark");
    set(probe, 100);
    const em = (tall * 100) / probe.measureText("8").actualBoundingBoxAscent;
    set(probe, em);
    const m = probe.measureText(mark), left = m.actualBoundingBoxLeft, wide = left + m.actualBoundingBoxRight;
    add(key + mark, Math.ceil(wide) + 6, tall + 6, null, (c) => {
      set(c, em); c.textAlign = "left"; c.fillStyle = c.strokeStyle = "#fff"; c.lineJoin = "round"; c.lineWidth = em * 0.022;
      const x = 3 + left + (Math.ceil(wide) - wide) / 2;
      c.fillText(mark, x, tall + 2.5); c.strokeText(mark, x, tall + 2.5);
    });
  }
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
add("coin", 72, 72, null, (c) => { relief(c, (q) => { q.beginPath(); q.arc(36, 36, 33, 0, TAU); q.fill(); }, { fill: metal("gold", 0.5), bevel: 7, ink: 1.8 }); relief(c, (q) => { q.beginPath(); q.arc(36, 36, 23, 0, TAU); q.arc(36, 36, 20, 0, TAU, true); q.fill(); }, { fill: metal("gold", 0.6), bevel: 1.6, ink: 0 }); relief(c, (q) => { q.beginPath(); [[36, 23], [46, 36], [36, 49], [26, 36]].forEach((p) => q.lineTo(...p)); q.closePath(); q.fill(); }, { fill: metal("gold", 0.5), bevel: 6, chisel: true, ink: 1 }); });
// ---- Small furniture
// Augment chip: smoked glass in a bright rim, tinted by grade.
add("chip", 96, 84, [30, 30, 30, 34], (c) => {
  shadow(c, rr(6, 6, 84, 71, 10), 4, 2, 0.55);
  relief(c, rr(4, 4, 88, 74, 11), { fill: metal("silver", 0.62), bevel: 3, chisel: true, ink: 1.4 });
  c.fillStyle = grad(c, 0, 8, 0, 74, [0, "rgb(58,59,66)"], [0.5, "rgb(38,39,45)"], [1, "rgb(26,27,32)"]); rr(7.6, 7.6, 80.8, 66.8, 8)(c);
  c.strokeStyle = grad(c, 0, 8, 0, 34, [0, "rgba(255,255,255,.26)"], [1, "rgba(255,255,255,0)"]); c.lineWidth = 1.2; c.beginPath(); c.roundRect(8.6, 8.6, 78.8, 64.8, 7.4); c.stroke();
});
for (const [name, hi, mid, low] of [["orb_red", "c07a72", "8c2c31", "4a1116"], ["orb_blue", "8aa2bf", "34557d", "16283f"], ["orb_gold", "e6cc90", "b3863c", "624414"]])
  add(name, 60, 60, null, (c) => {
    shadow(c, rr(5, 5, 50, 50, 25), 4, 2, 0.7);
    relief(c, rr(3, 3, 54, 54, 27), { fill: metal("gold", 0.54), bevel: 3.4, chisel: true, ink: 1.4 });
    relief(c, rr(7.5, 7.5, 45, 45, 22.5), { fill: enamel(hi, mid, low), bevel: 3, ink: 1.2 });
  });
// Race markers: an empty socket and a lit topaz.
add("pip_off", 44, 32, null, (c) => {
  c.fillStyle = "rgba(6,8,12,.8)"; rr(3, 7, 38, 18, 5)(c);
  c.strokeStyle = "rgba(208,200,182,.36)"; c.lineWidth = 1.4; c.beginPath(); c.roundRect(3.5, 7.5, 37, 17, 5); c.stroke();
});
add("pip_on", 44, 32, null, (c) => {
  glow(c, 22, 16, 21, "e0b866", 0.4);
  relief(c, rr(3, 7, 38, 18, 5), { fill: metal("gold", 0.62), bevel: 4, chisel: true, ink: 1.4 });
});
// Timer rail and its liquid. The liquid is white so that urgency can recolour it.
add("rail", 64, 28, [14, 12, 14, 12], (c) => {
  c.fillStyle = "rgba(5,7,11,.85)"; rr(2, 3, 60, 22, 11)(c);
  c.strokeStyle = grad(c, 0, 3, 0, 25, [0, "rgba(0,0,0,.9)"], [1, "rgba(222,204,166,.46)"]); c.lineWidth = 1.6; c.beginPath(); c.roundRect(2.5, 3.5, 59, 21, 10.5); c.stroke();
});
add("liquid", 48, 24, [12, 10, 12, 10], (c) => {
  relief(c, rr(1, 1, 46, 22, 11), { fill: (p) => { const v = 1.02 - p.v * 0.34 + (p.ny * -0.22); return [255 * v, 255 * v, 255 * v]; }, bevel: 6, ink: 0 });
  c.fillStyle = "rgba(255,255,255,.4)"; rr(6, 4, 36, 4, 2)(c);
});
// Small ribbon behind words that pop from a seat.
add("tag", 128, 60, [44, 26, 44, 30], (c) => {
  const f = (q) => { q.beginPath(); [[14, 5], [114, 5], [124, 28], [114, 51], [14, 51], [4, 28]].forEach((p) => q.lineTo(...p)); q.closePath(); q.fill(); };
  shadow(c, f, 5, 2, 0.7);
  relief(c, f, { fill: metal("silver", 0.62), bevel: 3, chisel: true, ink: 1.5 });
  const g = (q) => { q.beginPath(); [[17, 9.5], [111, 9.5], [119, 28], [111, 46.5], [17, 46.5], [9, 28]].forEach((p) => q.lineTo(...p)); q.closePath(); q.fill(); };
  c.fillStyle = grad(c, 0, 9, 0, 47, [0, "rgb(196,196,200)"], [0.5, "rgb(158,158,164)"], [1, "rgb(112,112,120)"]); g(c);
  c.strokeStyle = "rgba(255,255,255,.34)"; c.lineWidth = 1.1; c.beginPath(); [[20, 12.5], [108, 12.5], [114.5, 28], [108, 43.5], [20, 43.5], [13.5, 28]].forEach((p) => c.lineTo(...p)); c.closePath(); c.stroke();
});
// Hollow metal border laid over coloured cards.
add("frame", 72, 72, [24, 24, 24, 24], (c) => {
  relief(c, (q) => { q.beginPath(); q.roundRect(3, 3, 66, 66, 9); q.roundRect(7, 7, 58, 58, 6); q.fill("evenodd"); }, { fill: metal("silver", 0.64), bevel: 3.4, chisel: true, ink: 1.4 });
  c.strokeStyle = "rgba(6,8,12,.5)"; c.lineWidth = 1.4; c.beginPath(); c.roundRect(8.4, 8.4, 55.2, 55.2, 6); c.stroke();
});
// ---- Wordmark: two level lines of engraved capitals between brass rules, like a club sign.
const logo = (c) => {
  const span = 436;
  const word = (t, y, size) => {
    c.font = size + "px Mark";
    const adv = [...t].map((ch) => c.measureText(ch).width);
    const gap = (span - adv.reduce((a, b) => a + b, 0)) / (t.length - 1);
    return (q) => {
      q.font = size + "px Mark";
      q.textAlign = "left";
      q.lineWidth = 1.6; q.lineJoin = "round";
      let x = 256 - span / 2;
      [...t].forEach((ch, k) => { q.fillText(ch, x, y); q.strokeText(ch, x, y); x += adv[k] + gap; });
    };
  };
  const rule = (y) => (q) => {
    for (const s of [-1, 1]) {
      q.beginPath(); [[26, y - 1.7], [204, y - 1.7], [212, y], [204, y + 1.7], [26, y + 1.7]].forEach(([a, b]) => q.lineTo(256 + s * a, b)); q.closePath(); q.fill();
      q.beginPath(); [[0, y - 3.4], [3.4, y], [0, y + 3.4], [-3.4, y]].forEach(([a, b]) => q.lineTo(256 + s * 17 + a, b)); q.closePath(); q.fill();
    }
    q.beginPath(); [[0, y - 8], [8, y], [0, y + 8], [-8, y]].forEach(([a, b]) => q.lineTo(256 + a, b)); q.closePath(); q.fill();
  };
  const lines = [[word("RUMMY", 118, 116), "ivory"], [word("CHAOS", 219, 116), "gold"]];
  const all = (q) => { lines.forEach(([f]) => f(q)); };
  // A soft shade keeps the sign legible on any part of the painting.
  c.save(); c.shadowColor = "rgba(4,5,9,.85)"; c.shadowBlur = 40; c.shadowOffsetY = 6; c.fillStyle = c.strokeStyle = "#07080d"; all(c); rule(13)(c); rule(239)(c); c.restore();
  for (const y of [13, 239]) relief(c, rule(y), { fill: metal("gold", 0.58), bevel: 3, chisel: true, ink: 1.6, inkColor: "120b05" });
  for (const [f, base] of lines) {
    for (let k = 5; k > 0; k--) relief(c, (q) => { q.translate(0, k); f(q); }, { fill: () => rgb(k > 4 ? "0d0805" : "4a3012"), bevel: 1, ink: k === 5 ? 3.4 : 2, inkColor: "0d0805" });
    relief(c, f, { fill: metal("gold", 0.5), bevel: 3, chisel: true, ink: 2, inkColor: "1d1207" });
    if (base === "ivory") relief(c, f, { fill: (p) => p.d < 1.7 ? metal("gold", 0.6)(p) : mix(mix(rgb("fffaf0"), rgb("dfcfa9"), clampRow(p.v)), p.nx + p.ny < 0 ? [255, 255, 255] : rgb("a58c5c"), p.t < 1 ? 0.3 : 0), bevel: 5, chisel: true, ink: 0 });
    else relief(c, f, { fill: (p) => p.d < 1.7 ? metal("gold", 0.78)(p) : metal("gold", 0.66 - clampRow(p.v) * 0.1)(p), bevel: 5, chisel: true, ink: 0 });
  }
};
function clampRow(v) { return Math.min(1, Math.max(0, v)); }

module.exports = { items, logo };

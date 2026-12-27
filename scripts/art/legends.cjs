// Dedicated relics for the awakened augments A159-A172 and collabs C051-C053.
const { loadImage } = require("@napi-rs/canvas");
const fs = require("node:fs");
const R = require("./relief.cjs");
const { createCanvas, relief, metal, enamel, ivory, glow, star, gem, hexa } = R;
const S = 384, U = 256;
const gold = metal("gold"), steel = metal("steel", 0.55), ink = metal("ink", 0.42);
const TAU = Math.PI * 2;
const poly = (...p) => (c) => { c.beginPath(); p.forEach((q) => c.lineTo(...q)); c.closePath(); c.fill(); };
const disc = (x, y, r, hole) => (c) => { c.beginPath(); c.arc(x, y, r, 0, TAU); if (hole) c.arc(x, y, hole, 0, TAU, true); c.fill(); };
const path = (d) => (c) => c.fill(new (require("@napi-rs/canvas").Path2D)(d));
const turn = (x, y, deg, f, k = 1) => (c) => { c.save(); c.translate(x, y); c.rotate((deg * Math.PI) / 180); c.scale(k, k); f(c); c.restore(); };
function at(c, x, y, deg, k, f) { c.save(); c.translate(x, y); c.rotate((deg * Math.PI) / 180); c.scale(k, k); f(); c.restore(); }

// Layered cel flame: every tongue is shared by three shrinking colour bands.
function flame(c, x, y, w, h, colors, seed = 1, lean = 0) {
  const n = 5;
  const shape = (k) => {
    const ww = w * k, hh = h * (0.35 + 0.65 * k);
    c.beginPath();
    c.moveTo(x - ww * 0.36, y);
    c.bezierCurveTo(x - ww * 0.62, y - hh * 0.2, x - ww * 0.56, y - hh * 0.36, x - ww * 0.5, y - hh * 0.48);
    for (let i = 0; i < n; i++) {
      const f = i / (n - 1), px = x + (f - 0.5) * ww;
      const tall = hh * (0.62 + 0.38 * Math.sin(Math.PI * f) + 0.13 * Math.sin(seed * 7 + i * 2.6));
      const tip = px + lean * tall + Math.sin(seed * 3 + i * 1.9) * ww * 0.06;
      c.quadraticCurveTo(px - ww * 0.07, y - tall * 0.72, tip, y - tall);
      if (i < n - 1) c.quadraticCurveTo(px + ww * 0.02, y - tall * 0.6, px + ww * 0.12, y - hh * 0.44);
    }
    c.bezierCurveTo(x + ww * 0.6, y - hh * 0.36, x + ww * 0.6, y - hh * 0.18, x + ww * 0.36, y);
    c.quadraticCurveTo(x, y + hh * 0.13, x - ww * 0.36, y);
    c.closePath();
  };
  c.save();
  c.lineJoin = "round";
  c.strokeStyle = "#0a0716";
  c.lineWidth = 9;
  shape(1);
  c.stroke();
  colors.forEach((col, i) => {
    shape(1 - i * 0.2);
    const g = c.createLinearGradient(0, y - h, 0, y);
    g.addColorStop(0, "#" + col);
    g.addColorStop(1, "#" + (colors[i + 1] || col));
    c.fillStyle = g;
    c.fill();
  });
  c.restore();
}
function orb(c, x, y, r, light, mid, dark, ring) {
  c.save();
  c.beginPath(); c.arc(x, y, r + 4.5, 0, TAU); c.fillStyle = "#0a0716"; c.fill();
  const g = c.createRadialGradient(x - r * 0.32, y - r * 0.38, r * 0.05, x, y, r);
  g.addColorStop(0, "#ffffff"); g.addColorStop(0.18, "#" + light); g.addColorStop(0.55, "#" + mid); g.addColorStop(1, "#" + dark);
  c.beginPath(); c.arc(x, y, r, 0, TAU); c.fillStyle = g; c.fill(); c.clip();
  // Inner swirl
  c.lineCap = "round";
  for (let i = 0; i < 6; i++) {
    c.strokeStyle = hexa(i % 2 ? light : "ffffff", 0.34);
    c.lineWidth = r * (0.1 - i * 0.01);
    c.beginPath();
    c.arc(x, y, r * (0.86 - i * 0.12), i * 1.1, i * 1.1 + 1.5);
    c.stroke();
  }
  glow(c, x + r * 0.35, y + r * 0.5, r * 0.8, light, 0.6);
  c.restore();
}
function bolt(c, pts, w, color) {
  c.save(); c.lineJoin = "miter"; c.lineCap = "round";
  for (const [k, s] of [[w + 8, "#0a0716"], [w + 2, "#" + color], [w * 0.45, "#ffffff"]]) {
    c.strokeStyle = s; c.lineWidth = k; c.beginPath(); pts.forEach((p) => c.lineTo(...p)); c.stroke();
  }
  c.restore();
}
// Katana pointing up, centred on the guard.
function katana(c, k = 1, blade = 150, gem1 = ["ff9aa8", "e02848", "5a0820"]) {
  relief(c, path(`M-9 0 L-9 ${-blade * 0.8} Q-8 ${-blade} 12 ${-blade - 14} Q12 ${-blade * 0.6} 9 0 Z`), { fill: steel, bevel: 8, chisel: true, ink: 4.5 });
  c.strokeStyle = "rgba(255,255,255,.8)"; c.lineWidth = 2; c.beginPath(); c.moveTo(-4, -8); c.lineTo(-3, -blade * 0.82); c.stroke();
  relief(c, (m) => { m.beginPath(); m.roundRect(-7.5, 8, 15, 54, 5); m.fill(); }, { fill: enamel("c22a45", "7c1230", "3b0718"), bevel: 5, ink: 4.5 });
  for (let i = 0; i < 4; i++) relief(c, turn(0, 18 + i * 11, 38, (m) => m.fillRect(-9, -2, 18, 4)), { fill: gold, bevel: 2, ink: 0 });
  relief(c, (m) => { m.beginPath(); m.roundRect(-9, 60, 18, 9, 4); m.fill(); }, { fill: gold, bevel: 4, ink: 4.5 });
  relief(c, poly([-30, -2], [-18, -9], [18, -9], [30, -2], [18, 9], [-18, 9]), { fill: gold, bevel: 6, chisel: true, ink: 4.5 });
  gem(c, [[0, -8], [8, 0], [0, 8], [-8, 0]], ...gem1, { ink: 2 });
}
function tileHalf(c, pts) {
  relief(c, poly(...pts), { fill: ivory(), bevel: 7, ink: 4.5 });
}
function fist(c, col) {
  const g = enamel(...col);
  const o = { fill: g, bevel: 15, ink: 5 };
  relief(c, (m) => { m.beginPath(); m.roundRect(-52, -8, 104, 66, 26); m.fill(); }, o);
  for (let i = 0; i < 4; i++) relief(c, (m) => { m.beginPath(); m.roundRect(-56 + i * 28, -52 + (i === 1 ? -5 : i === 3 ? 6 : 0), 28, 70, 13); m.fill(); }, o);
  relief(c, turn(-6, 26, -12, (m) => { m.beginPath(); m.roundRect(-46, -14, 84, 29, 14); m.fill(); }), o);
}
function rays(c, x, y, r0, r1, n, color, a = 0.8, w = 0.5) {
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

const VIO = ["3a129c", "6a2ae0", "a35cff", "dcb0ff"], FIRE = ["9c0c28", "e8361c", "ff8a1f", "ffd452"], KI = ["b85a06", "f09a12", "ffce3a", "fff2a0"], BLUE = ["1440c8", "2f9bff", "9fe8ff", "ffffff"];
module.exports = async function legends(root) {
  const sheet = {};
  for (const k of ["relics", "arsenal", "arcana"]) sheet[k] = await loadImage(root + "/" + k + ".png");
  const old = (c, key, n, x, y, d, rot = 0) => {
    const im = sheet[key], q = im.width / 4;
    c.save(); c.translate(x, y); c.rotate((rot * Math.PI) / 180);
    c.drawImage(im, ((n - 1) % 4) * q + 2, Math.floor((n - 1) / 4) * q + 2, q - 4, q - 4, -d / 2, -d / 2, d, d); c.restore();
  };
  const icons = [
    // A159 night awakener: twin-edged dagger wreathed in violet fire
    (c) => {
      flame(c, 128, 222, 176, 196, VIO, 1.2);
      at(c, 128, 138, 180, 1, () => {
        relief(c, poly([0, -104], [19, -72], [15, -6], [-15, -6], [-19, -72]), { fill: ink, bevel: 17, chisel: true, ink: 5 });
        c.fillStyle = "#c993ff"; c.beginPath(); c.moveTo(0, -88); c.lineTo(4, -60); c.lineTo(0, -12); c.lineTo(-4, -60); c.fill();
        relief(c, path("M-52 -16 Q-30 -2 0 -12 Q30 -2 52 -16 Q42 10 14 8 L-14 8 Q-42 10 -52 -16Z"), { fill: gold, bevel: 7, chisel: true, ink: 5 });
        relief(c, (m) => { m.beginPath(); m.roundRect(-8, 8, 16, 48, 5); m.fill(); }, { fill: enamel("7a3df0", "431a9c", "1c0a4a"), bevel: 6 });
        relief(c, disc(0, 64, 13), { fill: gold, bevel: 8 });
        gem(c, [[0, -13], [12, -1], [0, 11], [-12, -1]], "f3d9ff", "a24bff", "2d0a6b", { ink: 2.5 });
      });
      glow(c, 128, 150, 90, "b566ff", 0.45);
      star(c, 180, 70, 26); star(c, 74, 100, 14);
    },
    // A160 shadow draft: horned helm with burning eyes
    (c) => {
      flame(c, 128, 226, 206, 204, ["2a0f7a", "5a2be0", "9d7bff"], 2.1);
      for (const s of [-1, 1]) relief(c, (m) => { m.save(); m.translate(128, 0); m.scale(s, 1); path("M42 104 Q92 88 86 26 Q112 74 92 116 Q76 144 46 140Z")(m); m.restore(); }, { fill: gold, bevel: 11, chisel: true });
      relief(c, path("M128 48 Q190 56 190 126 L184 178 L152 214 L128 222 L104 214 L72 178 L66 126 Q66 56 128 48Z"), { fill: ink, bevel: 20 });
      relief(c, path("M128 38 L142 62 L136 140 L128 152 L120 140 L114 62Z"), { fill: gold, bevel: 7, chisel: true });
      c.fillStyle = "#060410"; path("M76 122 L118 140 L118 158 L84 148Z")(c); path("M180 122 L138 140 L138 158 L172 148Z")(c);
      for (const s of [-1, 1]) { c.fillStyle = "#e9ceff"; c.beginPath(); c.moveTo(128 + s * 46, 131); c.lineTo(128 + s * 15, 146); c.lineTo(128 + s * 19, 153); c.lineTo(128 + s * 42, 144); c.fill(); glow(c, 128 + s * 30, 142, 38, "b45cff", 1); }
      for (let i = -2; i <= 2; i++) relief(c, (m) => { m.beginPath(); m.roundRect(128 + i * 13 - 3.5, 168 + Math.abs(i) * -3, 7, 34, 3); m.fill(); }, { fill: gold, bevel: 3, ink: 2 });
      gem(c, [[128, 52], [138, 68], [128, 86], [118, 68]], "f3d9ff", "a24bff", "2d0a6b", { ink: 2.5 });
      star(c, 96, 76, 20);
    },
    // A161 reversed technique: two colours circling inside a clockwork ring
    (c) => {
      rays(c, 128, 128, 60, 124, 16, "c58bff", 0.55);
      relief(c, disc(128, 128, 92, 72), { fill: gold, bevel: 8, chisel: true });
      c.save(); c.beginPath(); c.arc(128, 128, 70, 0, TAU); c.clip();
      const half = (a, l, m, d) => { const g = c.createRadialGradient(20, -30, 4, 10, -10, 84); g.addColorStop(0, "#fff"); g.addColorStop(0.22, "#" + l); g.addColorStop(0.62, "#" + m); g.addColorStop(1, "#" + d); c.fillStyle = g; c.save(); c.translate(128, 128); c.rotate(a); c.beginPath(); c.arc(0, 0, 72, -Math.PI / 2, Math.PI / 2); c.arc(0, 36, 36, Math.PI / 2, -Math.PI / 2, true); c.arc(0, -36, 36, Math.PI / 2, -Math.PI / 2); c.fill(); c.restore(); };
      half(0.35, "ff9a9a", "ff2d4c", "7a0626"); half(0.35 + Math.PI, "a9e7ff", "2482ff", "0a1f7c");
      c.restore();
      const ex = Math.sin(0.35) * 36, ey = Math.cos(0.35) * 36;
      orb(c, 128 + ex, 128 - ey, 13, "a9e7ff", "2482ff", "0a1f7c"); orb(c, 128 - ex, 128 + ey, 13, "ffb0b0", "ff2d4c", "7a0626");
      for (const r of [0, 180]) relief(c, turn(128, 128, r, path("M70 -84 A110 110 0 0 1 104 34 L118 36 L93 68 L74 30 L88 32 A92 92 0 0 0 58 -72Z")), { fill: gold, bevel: 7, chisel: true });
      star(c, 74, 66, 26); star(c, 190, 188, 15);
    },
    // A162 untouchable distance: infinity caught in rippling ice
    (c) => {
      for (let i = 3; i > 0; i--) { c.strokeStyle = hexa("6fd8ff", 0.2 + (3 - i) * 0.2); c.lineWidth = 5; c.beginPath(); c.arc(128, 128, 56 + i * 20, 0, TAU); c.stroke(); }
      glow(c, 128, 128, 118, "2a8dff", 0.75);
      const inf = "M128 128 C104 86 48 78 36 118 C28 152 78 176 128 128 C178 80 228 104 220 138 C208 178 152 170 128 128Z";
      const P = require("@napi-rs/canvas").Path2D;
      const st = (w) => (m) => { m.lineWidth = w; m.lineJoin = "round"; m.stroke(new P(inf)); };
      relief(c, st(38), { fill: gold, bevel: 9, chisel: true });
      relief(c, st(21), { fill: enamel("c9f6ff", "2f9bff", "0d2f9a"), bevel: 9, ink: 2.5 });
      gem(c, [[128, 98], [154, 128], [128, 158], [102, 128]], "f0ffff", "4cc4ff", "0b3aa0");
      for (const [x, y, r] of [[52, 56, -45], [206, 200, 135], [204, 54, 45], [52, 202, -135]]) at(c, x, y, r, 1, () => gem(c, [[0, 18], [9, -4], [0, -20], [-9, -4]], "ffffff", "7fdcff", "1b57c9", { ink: 3 }));
      star(c, 80, 96, 24); star(c, 186, 160, 18);
    },
    // A163 red and blue fusion cannon
    (c) => {
      rays(c, 128, 118, 20, 126, 14, "b86bff", 0.9, 0.7);
      for (const [turnBy, l, col, d] of [[0, "ffb0a0", "ff2d4c", "6e0622"], [180, "a9e7ff", "2482ff", "0a1f7c"]]) at(c, 128, 128, turnBy, 1, () => {
        c.lineCap = "round";
        for (const [w, k] of [[46, "0a0716"], [37, col], [18, l], [6, "ffffff"]]) { c.strokeStyle = "#" + k; c.lineWidth = w; c.beginPath(); c.moveTo(-74, -58); c.bezierCurveTo(-112, 24, -62, 70, -8, 30); c.stroke(); }
        orb(c, -70, -66, 36, l, col, d);
      });
      orb(c, 128, 128, 50, "f3c9ff", "b03bff", "3a0a94");
      glow(c, 128, 128, 74, "d9a0ff", 0.6);
      bolt(c, [[150, 88], [172, 66], [166, 54], [194, 30]], 5, "e7a8ff"); bolt(c, [[106, 168], [84, 190], [90, 202], [62, 226]], 5, "e7a8ff");
      star(c, 112, 106, 26); star(c, 216, 92, 16);
    },
    // A164 domain: an eclipse sealed behind a gate
    (c) => {
      rays(c, 128, 116, 70, 128, 24, "ff7a5a", 0.6, 0.5);
      relief(c, disc(128, 116, 94, 80), { fill: gold, bevel: 6, chisel: true });
      c.save(); c.beginPath(); c.arc(128, 116, 78, 0, TAU); c.clip();
      const g = c.createLinearGradient(0, 38, 0, 196); g.addColorStop(0, "#14062e"); g.addColorStop(0.6, "#5a0f4a"); g.addColorStop(1, "#ff5a3a"); c.fillStyle = g; c.fillRect(0, 0, 256, 256);
      for (let i = 0; i < 26; i++) { c.fillStyle = "rgba(255,235,220," + (0.3 + (i % 4) * 0.2) + ")"; c.fillRect(56 + (i * 53) % 146, 42 + (i * 31) % 76, 2 + i % 2, 2 + i % 2); }
      glow(c, 128, 100, 62, "ffb45a", 0.95); c.fillStyle = "#0a0418"; c.beginPath(); c.arc(128, 100, 31, 0, TAU); c.fill();
      c.restore();
      const red = { fill: enamel("ff6a5a", "d0203a", "5e0820"), bevel: 7, chisel: true };
      relief(c, poly([70, 104], [88, 104], [82, 226], [58, 226]), red); relief(c, poly([186, 104], [168, 104], [174, 226], [198, 226]), red);
      relief(c, (m) => m.fillRect(54, 122, 148, 14), red);
      relief(c, path("M26 72 Q128 96 230 72 L222 102 Q128 116 34 102Z"), red);
      relief(c, path("M22 64 Q128 88 234 64 L231 78 Q128 100 25 78Z"), { fill: gold, bevel: 5, chisel: true });
      for (const x of [70, 186]) relief(c, (m) => { m.beginPath(); m.roundRect(x - 18, 218, 36, 16, 4); m.fill(); }, { fill: gold, bevel: 5, chisel: true });
      relief(c, (m) => { m.beginPath(); m.roundRect(114, 98, 28, 36, 4); m.fill(); }, { fill: gold, bevel: 5, chisel: true });
      gem(c, [[128, 103], [138, 116], [128, 129], [118, 116]], "ffd0c0", "ff3a4a", "6a0620", { ink: 2 });
      star(c, 60, 58, 22);
    },
    // A165 severing cut: a tile split by one clean stroke
    (c) => {
      at(c, 128, 134, 10, 1, () => {
        tileHalf(c, [[-58, -78], [38, -84], [30, -30], [-60, 22]]);
        at(c, 12, 14, 7, 1, () => tileHalf(c, [[-60, 34], [40, -24], [48, 74], [-54, 82]]));
        c.save(); c.font = "900 84px Lilita"; c.textAlign = "center"; c.fillStyle = "#d8213f";
        c.beginPath(); c.moveTo(-70, 20); c.lineTo(60, -47); c.lineTo(60, -120); c.lineTo(-70, -120); c.clip(); c.fillText("8", -10, 6); c.restore();
        gem(c, [[-4, 34], [13, 52], [-2, 70], [-19, 52]], "ffb0b0", "ff2d4c", "6e0622", { ink: 2.5 });
      });
      c.save(); c.translate(128, 128); c.rotate(-0.5);
      const g = c.createLinearGradient(-124, 0, 124, 0); g.addColorStop(0, "rgba(120,230,255,0)"); g.addColorStop(0.5, "#9ff0ff"); g.addColorStop(1, "#ffffff");
      c.fillStyle = "#0a0716"; c.beginPath(); c.moveTo(-126, 6); c.quadraticCurveTo(0, -20, 126, -2); c.quadraticCurveTo(0, 20, -126, 6); c.fill();
      c.fillStyle = g; c.beginPath(); c.moveTo(-122, 5); c.quadraticCurveTo(0, -12, 122, -2); c.quadraticCurveTo(0, 12, -122, 5); c.fill(); c.restore();
      at(c, 182, 88, 52, 0.86, () => katana(c, 1, 84));
      glow(c, 128, 128, 80, "7fe8ff", 0.4); star(c, 38, 178, 24); star(c, 150, 116, 30);
    },
    // A166 reaper's notebook
    (c) => {
      flame(c, 150, 220, 170, 196, ["3a0a5e", "7a1fc0", "c77bff"], 0.4);
      at(c, 118, 138, -9, 1, () => {
        relief(c, (m) => { m.beginPath(); m.roundRect(-66, -80, 140, 170, 9); m.fill(); }, { fill: ivory("fff3d8", "b98c50"), bevel: 5 });
        for (let i = 0; i < 6; i++) { c.fillStyle = "rgba(90,50,20,.45)"; c.fillRect(66, -70 + i * 26, 6, 16); }
        relief(c, (m) => { m.beginPath(); m.roundRect(-72, -88, 136, 170, 10); m.fill(); }, { fill: enamel("37304f", "181428", "08060f"), bevel: 7 });
        relief(c, (m) => { m.lineWidth = 5; m.strokeRect(-46, -74, 96, 142); m.fillRect(-72, -88, 14, 170); }, { fill: gold, bevel: 3, chisel: true, ink: 2 });
        relief(c, path("M2 -50 Q40 -48 38 -10 Q36 8 24 14 L24 32 L-20 32 L-20 14 Q-34 8 -34 -10 Q-36 -48 2 -50Z"), { fill: ivory(), bevel: 13 });
        c.fillStyle = "#12061e"; for (const s of [-1, 1]) { c.beginPath(); c.ellipse(2 + s * 16, -8, 10, 12, s * 0.3, 0, TAU); c.fill(); glow(c, 2 + s * 16, -7, 13, "ff3a5c", 1); }
        poly([2, 4], [8, 16], [-4, 16])(c); for (let i = -1; i < 2; i++) c.fillRect(1 + i * 11, 20, 2.5, 13);
      });
      relief(c, path("M226 20 Q176 40 164 120 L150 186 L160 190 L178 128 Q222 98 226 20Z"), { fill: enamel("ff8a9a", "d01f45", "4e0622"), bevel: 10 });
      relief(c, path("M150 184 L162 188 L146 214Z"), { fill: gold, bevel: 4, chisel: true, ink: 4 });
      star(c, 70, 58, 22); star(c, 206, 54, 16);
    },
    // A167 charged shot
    (c) => {
      flame(c, 128, 236, 226, 228, KI, 1.7);
      rays(c, 128, 142, 44, 122, 18, "ffffff", 0.65, 0.4);
      orb(c, 128, 146, 58, "fff6b8", "ffb21f", "b04a00");
      glow(c, 128, 146, 70, "fff2a0", 0.75);
      relief(c, turn(128, 146, -20, (m) => { m.lineWidth = 9; m.beginPath(); m.ellipse(0, 0, 90, 26, 0, 0.1, Math.PI - 0.1); m.stroke(); }), { fill: gold, bevel: 4, chisel: true, ink: 4.5 });
      bolt(c, [[58, 92], [44, 118], [58, 124], [34, 156]], 6, "8fe8ff"); bolt(c, [[198, 84], [214, 108], [202, 118], [224, 146]], 6, "8fe8ff");
      star(c, 108, 124, 30);
    },
    // A168 linked sword dance: a blade inside a water ribbon
    (c) => {
      const rib = (w, col) => { c.strokeStyle = col; c.lineWidth = w; c.lineCap = "round"; c.beginPath(); c.moveTo(24, 178); c.bezierCurveTo(60, 246, 210, 234, 216, 150); c.bezierCurveTo(222, 78, 70, 116, 78, 54); c.bezierCurveTo(84, 18, 150, 14, 176, 34); c.stroke(); };
      rib(45, "#0a0716"); rib(36, "#1550d8"); rib(24, "#39a8ff"); rib(11, "#b9f2ff"); 
      at(c, 116, 150, 40, 1.02, () => katana(c, 1, 122, ["c9f6ff", "2f9bff", "0a1f7c"]));
      c.save(); c.beginPath(); c.rect(0, 150, 256, 106); c.clip(); c.restore();
      c.strokeStyle = "#0a0716"; c.lineWidth = 27; c.beginPath(); c.moveTo(196, 108); c.bezierCurveTo(160, 92, 120, 104, 92, 88); c.stroke();
      c.strokeStyle = "#39a8ff"; c.lineWidth = 19; c.stroke(); c.strokeStyle = "#e4fbff"; c.lineWidth = 7; c.stroke();
      for (const [x, y, r] of [[24, 178, 13], [44, 152, 8], [186, 26, 13], [206, 44, 8], [226, 118, 7], [14, 204, 7]]) orb(c, x, y, r, "dffaff", "5cc4ff", "1550d8");
      star(c, 188, 72, 26); star(c, 66, 210, 16);
    },
    // A169 stretching fist
    (c) => {
      rays(c, 176, 92, 40, 124, 16, "ffb35a", 0.6, 0.6);
      const arm = (w, col) => { c.strokeStyle = col; c.lineWidth = w; c.lineCap = "butt"; c.beginPath(); c.moveTo(20, 238); c.bezierCurveTo(28, 150, 84, 222, 98, 164); c.quadraticCurveTo(104, 140, 142, 122); c.stroke(); };
      arm(52, "#0a0716"); arm(42, "#c25a22"); arm(34, "#ff9e5a"); c.save(); c.translate(-6, -6); arm(9, "rgba(255,240,210,.75)"); c.restore();
      at(c, 176, 88, 52, 1.05, () => {
        fist(c, ["ff8a80", "e0283f", "6e0a26"]);
        relief(c, (m) => { m.beginPath(); m.roundRect(-46, 54, 92, 22, 6); m.fill(); }, { fill: gold, bevel: 6, chisel: true });
      });
      c.strokeStyle = "#fff"; c.lineWidth = 5; c.lineCap = "round"; for (const [a, b, d, e] of [[34, 116, 82, 84], [28, 78, 62, 54], [120, 222, 160, 196], [168, 230, 194, 208]]) { c.beginPath(); c.moveTo(a, b); c.lineTo(d, e); c.stroke(); }
      star(c, 224, 44, 26);
    },
    // A170 one casual punch
    (c) => {
      const burst = (r, r2, n, col, o) => { c.fillStyle = col; c.beginPath(); for (let i = 0; i < n * 2; i++) { const a = (i / n) * Math.PI + o, q = (i % 2 ? r2 : r) * (1 + 0.1 * Math.sin(i * 5)); c.lineTo(128 + Math.cos(a) * q, 128 + Math.sin(a) * q); } c.closePath(); c.fill(); };
      burst(122, 76, 13, "#0a0716", 0); burst(114, 71, 13, "#ff3a2a", 0); burst(100, 64, 13, "#ffae1f", 0); burst(84, 58, 13, "#fff3b0", 0);
      at(c, 128, 126, 0, 1.12, () => { fist(c, ["fff0b0", "ffc02e", "a85a06"]); });
      relief(c, (m) => { m.beginPath(); m.roundRect(74, 190, 108, 24, 7); m.fill(); }, { fill: enamel("ff7a70", "d8213f", "5e0820"), bevel: 7 });
      c.strokeStyle = "#0a0716"; c.lineWidth = 4; c.lineJoin = "miter";
      star(c, 78, 72, 28); star(c, 196, 98, 16);
    },
    // A171 rage awakening: oni mask in flames
    (c) => {
      flame(c, 128, 226, 226, 222, FIRE, 0.9);
      for (const s of [-1, 1]) relief(c, (m) => { m.save(); m.translate(128, 0); m.scale(s, 1); path("M26 84 Q52 62 50 20 Q82 56 64 102Z")(m); m.restore(); }, { fill: ivory("fff3d8", "c8964a"), bevel: 11, chisel: true });
      relief(c, path("M128 70 Q188 66 194 118 Q196 172 162 210 L128 226 L94 210 Q60 172 62 118 Q68 66 128 70Z"), { fill: enamel("ff6a50", "c8142e", "4a0418"), bevel: 22 });
      for (const s of [-1, 1]) {
        const f = (d) => (m) => { m.save(); m.translate(128, 0); m.scale(s, 1); path(d)(m); m.restore(); };
        relief(c, f("M8 116 Q34 92 64 92 L58 112 Q34 110 12 130Z"), { fill: gold, bevel: 6, chisel: true, ink: 4 });
        c.fillStyle = "#1a0208"; f("M14 134 Q36 114 56 118 Q50 142 22 146Z")(c);
        c.fillStyle = "#fff2a0"; f("M22 136 Q38 122 50 123 Q44 138 26 142Z")(c); glow(c, 128 + s * 37, 132, 26, "ffd23a", 1);
        relief(c, f("M30 176 L42 172 L36 206Z"), { fill: ivory(), bevel: 4, ink: 3.5 }); 
      }
      c.fillStyle = "#1a0208"; path("M88 180 Q128 164 168 180 Q160 208 128 208 Q96 208 88 180Z")(c);
      for (let i = -2; i <= 2; i++) relief(c, (m) => { m.beginPath(); m.roundRect(128 + i * 12 - 5, 177, 10, 13, 3); m.fill(); }, { fill: ivory(), bevel: 3, ink: 1.5 });
      for (const s of [-1, 1]) relief(c, (m) => { m.save(); m.translate(128, 0); m.scale(s, 1); path("M22 204 L36 204 L31 168Z")(m); m.restore(); }, { fill: ivory(), bevel: 4, ink: 3 });
      gem(c, [[128, 82], [139, 98], [128, 116], [117, 98]], "ffe9a0", "ffae1f", "8a3a00", { ink: 3 });
      star(c, 88, 96, 20);
    },
    // A172 clone commotion: a throwing star and its copies
    (c) => {
      const shur = (alpha) => {
        for (let i = 0; i < 4; i++) relief(c, turn(0, 0, i * 90, path("M-8 -12 L-20 -44 Q-10 -80 20 -98 Q12 -62 26 -34 L12 -8Z")), { fill: i % 2 ? steel : metal("steel", 0.48), bevel: 11, chisel: true, ink: 4.5, alpha });
        relief(c, disc(0, 0, 27, 0), { fill: gold, bevel: 8, chisel: true, alpha });
      };
      for (const [x, y, k, a, t] of [[66, 74, 0.6, 0.55, "6fd8ff"], [196, 182, 0.6, 0.55, "6fd8ff"]]) { glow(c, x, y, 70, t, 0.8); at(c, x, y, 20, k, () => shur(a)); }
      for (const [x, y, r] of [[52, 196, 24], [78, 212, 28], [108, 220, 22], [206, 62, 22], [184, 44, 26], [156, 34, 18]]) { orb(c, x, y, r, "ffffff", "d6e6ff", "7d95cf"); }
      at(c, 128, 128, 0, 1, () => { shur(1); gem(c, [[0, -16], [15, 0], [0, 16], [-15, 0]], "c9ffe2", "1fd07a", "06502e", { ink: 2.5 }); });
      star(c, 160, 78, 26); star(c, 84, 150, 16);
    },
    // C051 peerless under heaven: a six-rayed azure eye
    (c) => {
      rays(c, 128, 128, 40, 128, 24, "7fdcff", 0.85, 0.6);
      for (let i = 0; i < 12; i++) at(c, 128, 128, i * 30, 1, () => gem(c, i % 2 ? [[0, -98], [9, -74], [0, -56], [-9, -74]] : [[0, -120], [13, -82], [0, -52], [-13, -82]], "ffffff", i % 2 ? "b06bff" : "3fb4ff", "0c2aa0", { ink: 4 }));
      relief(c, path("M18 128 Q72 62 128 62 Q184 62 238 128 Q184 194 128 194 Q72 194 18 128Z"), { fill: gold, bevel: 9, chisel: true });
      relief(c, path("M42 128 Q84 80 128 80 Q172 80 214 128 Q172 176 128 176 Q84 176 42 128Z"), { fill: ivory("ffffff", "b9d2f5"), bevel: 8, ink: 3 });
      orb(c, 128, 128, 42, "c9f6ff", "1f8dff", "081a78");
      for (let i = 0; i < 12; i++) { c.save(); c.translate(128, 128); c.rotate(i * TAU / 12); c.fillStyle = "rgba(230,252,255,.75)"; c.beginPath(); c.moveTo(-2.5, -18); c.lineTo(0, -38); c.lineTo(2.5, -18); c.fill(); c.restore(); }
      c.fillStyle = "#040a2a"; c.beginPath(); c.arc(128, 128, 15, 0, TAU); c.fill(); star(c, 128, 128, 13); star(c, 112, 108, 22); star(c, 200, 84, 22);
    },
    // C052 commander of shadows
    (c) => {
      flame(c, 128, 230, 236, 226, VIO, 2.8);
      for (const s of [-1, 1]) at(c, 128 + s * 14, 158, s * 42, 0.94, () => { c.save(); c.scale(s, 1); c.restore(); katana(c, 1, 116, ["f3d9ff", "a24bff", "2d0a6b"]); });
      glow(c, 128, 130, 104, "a24bff", 0.6);
      old(c, "relics", 13, 128, 118, 168);
      gem(c, [[128, 172], [150, 194], [128, 226], [106, 194]], "f3d9ff", "a24bff", "2d0a6b");
      star(c, 176, 84, 26);
    },
    // C053 limit break
    (c) => {
      flame(c, 128, 238, 238, 236, KI, 0.2);
      glow(c, 128, 130, 120, "fff2a0", 0.55);
      for (const s of [-1, 1]) at(c, 128 + s * 78, 176, s * 28, 1, () => { relief(c, (m) => { m.lineWidth = 13; m.beginPath(); m.roundRect(-15, -26, 30, 46, 15); m.stroke(); }, { fill: steel, bevel: 6, chisel: true }); relief(c, (m) => { m.lineWidth = 13; m.beginPath(); m.arc(0, 40, 17, 0.2, 2.6); m.stroke(); }, { fill: steel, bevel: 6, chisel: true }); });
      relief(c, path("M128 14 L190 92 L160 92 L160 158 L128 190 L96 158 L96 92 L66 92Z"), { fill: gold, bevel: 13, chisel: true });
      gem(c, [[128, 44], [160, 84], [144, 90], [144, 148], [128, 166], [112, 148], [112, 90], [96, 84]], "ffffff", "4cd8ff", "0b4ab8", { ink: 2.5, table: 0.55 });
      bolt(c, [[46, 60], [66, 84], [50, 94], [74, 122]], 6, "8fe8ff"); bolt(c, [[212, 54], [192, 80], [208, 90], [184, 120]], 6, "8fe8ff");
      star(c, 108, 60, 30); star(c, 164, 142, 18);
    },
    // Three utility marks for the lobby: music, sound, help
    (c) => {
      relief(c, path("M92 60 L204 34 L204 172 A32 26 -14 1 1 182 150 L182 88 L114 104 L114 196 A32 26 -14 1 1 92 174Z"), { fill: gold, bevel: 11, chisel: true });
      gem(c, [[148, 58], [162, 70], [148, 84], [134, 70]], "d8fff2", "18c79a", "04523f", { ink: 2.5 });
      star(c, 196, 48, 26);
    },
    (c) => {
      relief(c, path("M34 98 L78 98 L134 48 L134 208 L78 158 L34 158Z"), { fill: gold, bevel: 13, chisel: true });
      for (const [r, w] of [[34, 15], [66, 15]]) relief(c, (m) => { m.lineWidth = w; m.lineCap = "round"; m.beginPath(); m.arc(146, 128, r, -0.85, 0.85); m.stroke(); }, { fill: enamel("d8fff2", "2fd6c4", "0a7a80"), bevel: 7 });
      star(c, 112, 78, 24);
    },
    (c) => {
      relief(c, path("M76 96 Q74 34 132 34 Q192 36 190 92 Q188 124 158 140 Q146 147 146 164 L112 164 Q110 128 136 114 Q154 104 154 90 Q154 68 132 68 Q110 68 110 96Z"), { fill: gold, bevel: 11, chisel: true });
      gem(c, [[129, 176], [152, 199], [129, 224], [106, 199]], "c9f6ff", "2f8bff", "0a1f7c", { ink: 5 });
      star(c, 98, 60, 24);
    },
  ];
  const out = createCanvas(S * 4, S * 5), oc = out.getContext("2d");
  icons.forEach((draw, i) => {
    const im = createCanvas(S, S), c = im.getContext("2d");
    c.scale(S / U, S / U);
    // Leave the same breathing room as the painted sheets.
    c.translate(U * 0.05, U * 0.05); c.scale(0.9, 0.9);
    draw(c);
    oc.drawImage(im, (i % 4) * S, Math.floor(i / 4) * S);
  });
  return out;
};

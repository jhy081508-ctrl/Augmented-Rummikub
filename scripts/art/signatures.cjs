// Original emblem and motion layers. One atlas, sixteen isolated 256px cells.
// No external captures, fonts or anime footage. Keep seeded strokes reproducible.
const fs = require("node:fs");
const { createCanvas, Path2D } = require("@napi-rs/canvas");
const page = createCanvas(1024, 1024);
const dst = page.getContext("2d"),
  tau = Math.PI * 2;
let g,
  seed = 110909;
function r(lo = 0, hi = 1) {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
  return lo + ((hi - lo) * seed) / 4294967296;
}
function cell(n, draw) {
  const b = createCanvas(768, 768);
  g = b.getContext("2d");
  g.scale(3, 3);
  g.translate(128, 128);
  g.lineJoin = "round";
  g.lineCap = "round";
  g.save();
  g.beginPath();
  g.rect(-124, -124, 248, 248);
  g.clip();
  draw();
  g.restore();
  dst.imageSmoothingQuality = "high";
  dst.drawImage(b, ((n - 1) % 4) * 256, Math.floor((n - 1) / 4) * 256, 256, 256);
}
function path(s, fill, line, w = 1) {
  const p = new Path2D(s);
  if (fill) {
    g.fillStyle = fill;
    g.fill(p);
  }
  if (line) {
    g.strokeStyle = line;
    g.lineWidth = w;
    g.stroke(p);
  }
}
function line(pts, color, w = 1, fill) {
  g.beginPath();
  for (const [i, [x, y]] of pts.entries()) i ? g.lineTo(x, y) : g.moveTo(x, y);
  if (fill) {
    g.closePath();
    g.fillStyle = fill;
    g.fill();
  }
  if (color) {
    g.strokeStyle = color;
    g.lineWidth = w;
    g.stroke();
  }
}
function arc(x, y, radius, color, width = 1, a = 0, b = tau) {
  g.beginPath();
  g.arc(x, y, radius, a, b);
  g.strokeStyle = color;
  g.lineWidth = width;
  g.stroke();
}
function dot(x, y, d, color) {
  g.beginPath();
  g.arc(x, y, d, 0, tau);
  g.fillStyle = color;
  g.fill();
}
function stops(gr, pairs) {
  for (let i = 0; i < pairs.length; i++) gr.addColorStop(i / (pairs.length - 1), pairs[i]);
  return gr;
}
const grad = (x0, y0, x1, y1, ...cols) => stops(g.createLinearGradient(x0, y0, x1, y1), cols);
const haze = (x, y, radius, ...cols) =>
  dot(x, y, radius, stops(g.createRadialGradient(x, y, 0, x, y, radius), cols));
const polar = (a, d) => [Math.cos(a) * d, Math.sin(a) * d];
const ivory = "#FFF3D1",
  white = "#FFFFFF",
  dark = "#151020",
  red = "#F92743";
function gleam(x, y, d, c) {
  line(
    [
      [x - d, y],
      [x - 0.12 * d, y - 0.1 * d],
      [x, y - 1.55 * d],
      [x + 0.12 * d, y - 0.1 * d],
      [x + d, y],
      [x + 0.15 * d, y + 0.15 * d],
      [x, y + 1.55 * d],
      [x - 0.15 * d, y + 0.15 * d],
    ],
    null,
    1,
    c,
  );
}
// 1. A deep, light-bent aperture with broken trails and a dark centre.
cell(1, () => {
  haze(0, 0, 124, "#020211", "#070925", "#074699E8", "#5EE6FFAF", "#9D83FF36", "#00336600");
  for (let i = 0; i < 470; i++) {
    const a = r(0, tau),
      h = r(49, 116);
    const [x, y] = polar(a, h);
    dot(x, y, r(0.2, 1.2), i % 4 ? "#d1fbff91" : "#97adff");
    if (i % 6 === 0)
      line([[x, y], polar(a + r(0.09, 0.36), h - r(4, 19))], i % 5 ? "#b5f4ff90" : "#ffffff", r(0.3, 1.1));
  }
  for (let i = 0; i < 82; i++) {
    const a = r(0, tau);
    arc(0, 0, r(50, 72), i % 4 ? "#b0dfff80" : white, r(0.25, 1.3), a, a + r(0.03, 1.1));
  }
  dot(0, 0, 52, "#000313");
  arc(0, 0, 53, "#dffcff", 2);
  arc(0, 0, 49, "#7579ff");
  g.rotate(-0.3);
  g.scale(1, 0.14);
  arc(0, 0, 110, "#a3dfff", 2);
  arc(0, 0, 93, white, 5, 0, Math.PI);
  arc(0, 0, 98, "#98afff", 2.6, 0, Math.PI);
});
// 2. Radial glass fracture. Jagged ruled sectors, interrupted spokes, hairlines.
cell(2, () => {
  const spokes = [];
  let angle = 0.04;
  for (let i = 0; i < 17; i++) {
    const p = [[0, 0]],
      a = angle;
    angle += tau / 17 + r(-0.09, 0.09);
    for (let j = 1; j <= 7; j++) p.push(polar(a + r(-0.095, 0.095), j * 16 + r(-4, 4)));
    spokes.push(p);
  }
  spokes.forEach((p, i) => {
    const q = spokes[(i + 1) % spokes.length];
    for (let j = 1; j <= 6; j++) {
      if (j % 2 === i % 2 || r() < 0.45) {
        const z = q[j + (i % 3 === 0 ? 1 : 0)];
        line(
          [p[j], [(p[j][0] + z[0]) / 2 + r(-5, 5), (p[j][1] + z[1]) / 2 + r(-5, 5)], z],
          "#ceefffa0",
          r(0.35, 1.35),
        );
        if (j % 2) line([p[j], z, p[j + 1]], null, 0, grad(...p[j], ...z, "#dffbff6a", "#567abb0a"));
      }
    }
    line(p, "#96cfff66", 3);
    line(p, white, i % 4 === 2 ? 1.8 : 0.87);
    const a = p[5];
    line([a, [a[0] * 1.17 + 6, a[1] * 1.17 + 7]], "#ecfeffb8", 0.55);
  });
});
// 3. Ceremonial standard. Six spears lift an onyx crown in the empty sky.
cell(3, () => {
  haze(0, -5, 119, "#ddbbffce", "#5625caa1", "#36079900");
  for (const flip of [1, -1]) {
    g.save();
    g.scale(flip, 1);
    for (let i = 0; i < 3; i++) {
      g.save();
      g.translate(13 + i * 13, 72);
      g.rotate(0.23 + i * 0.18);
      path("M0 5 L-2 -117 L-8 -106 L0 -162 L9 -106 L3 -115 L2 5Z", "#100d32", "#a996ff", 1);
      path("M0 -161 L0 -121 L-7 -107Z", "#e7dcff");
      g.restore();
    }
    const metal = grad(0, -73, 66, 62, "#8d6dff", "#2e1968", "#100d29", "#724afa", "#e4bcff");
    path("M0 -77 L24 -32 L44 -44 L44 -16 L96 -63 L67 16 L45 31 L40 57 L0 76Z", metal, "#c6a3ff", 2.2);
    path("M0 -75 L0 57 L16 12 L10 -21 L24 -32Z", "#ebd1ff91");
    path("M44 -16 L91 -57 L43 9 L15 20Z", "#cdadff99");
    path("M0 45 L55 24 L43 52 L0 77Z", "#070421", "#9664ff", 1.5);
    path("M0 58 L44 37 L38 46 L0 67Z", "#855aff");
    path("M13 26 L90 -17 L63 9Z", "#090637", "#b282ff", 1.1);
    path("M15 27 L93 -20 L66 -2Z", "#c482ff");
    line(
      [
        [8, 75],
        [39, 57],
        [96, 12],
      ],
      "#ca86ff",
      1.3,
    );
    g.restore();
  }
  line(
    [
      [0, -35],
      [14, 10],
      [0, 43],
      [-14, 10],
    ],
    "#fff5ff",
    2,
    grad(-6, -19, 5, 36, white, "#964bff", "#251453"),
  );
  gleam(0, -75, 13, white);
});
// 4. Silver convection. Separate thin blue wisps and a white central flame.
cell(4, () => {
  haze(0, 12, 107, "#eefeff", "#559dff86", "#765aff30", "#486eff00");
  for (let i = 0; i < 58; i++) {
    let x = r(-84, 84),
      y = r(61, 98) - Math.abs(x) * 0.25,
      h = r(76, 188) - Math.abs(x) * 0.52;
    let q = r(9, 30) * (i % 2 ? 1 : -1);
    g.save();
    g.translate(x, y);
    path(
      `M0 0 Q${q} ${-0.23 * h} ${-q * 0.24} ${-0.46 * h} Q${-q} ${-0.71 * h} ${q * 0.34} ${-h} Q${-q * 0.6} ${-0.67 * h} ${q * 0.11} ${-0.51 * h} Q${q * 1.3} ${-0.18 * h} 0 0`,
      grad(0, 0, 0, -h, "#64c6ff00", i % 3 ? "#72cdffcd" : "#bca3ffed", white, "#8bd6ff00"),
    );
    g.restore();
  }
  for (let i = 0; i < 44; i++) gleam(r(-98, 98), r(-109, 85), r(1, 3), white);
});
// 5. Calligraphic cuts. Two ragged ribbons and a white-hot blade.
cell(5, () => {
  for (let i = 0; i < 64; i++) {
    const x = r(-103, 70),
      y = r(-15, 16) * r(0.3, 1),
      l = r(14, 76);
    line(
      [
        [x, y],
        [x + l * 0.34, y - r(0.3, 2)],
        [Math.min(123, x + l), y - 0.7],
      ],
      null,
      0.5,
      i % 3 ? "#ffffff99" : "#797979",
    );
  }
  path("M-124 -1 L-61 -9 L-88 -4 L-14 -12 L-47 -5 L124 -3 L61 1 L112 1 L-21 7 L-15 4 L-107 11 L-64 5Z", "#E9E9E9");
  path("M-124 1 L-27 -4 L117 -3 L70 0 L124 0 L-38 3Z", "#FAFAFA");
  path("M-124 2 L-54 -1 L124 -2 L0 2Z", white);
});
// 6. A mended ivory tile and an iron lock.
cell(6, () => {
  const paper = grad(-40, -101, 58, 88, "#fff9d8", "#f6c98d", "#a75e47");
  path(
    "M-68 -72 Q-68 -98 -46 -98 H46 Q68 -98 68 -72 V78 Q68 103 43 103 H-43 Q-68 103 -68 78Z",
    "#542234",
    "#ffe3b5",
    2.5,
  );
  path("M-64 -76 Q-64 -96 -46 -96 H46 Q64 -96 64 -76 V67 Q64 89 44 89 H-44 Q-64 89 -64 67Z", paper, ivory, 2);
  path("M-55 -73 Q-55 -85 -42 -85 H42 Q55 -85 55 -73 V60 Q55 78 41 78 H-41 Q-55 78 -55 60Z", null, "#8c4a3c", 1.7);
  for (const a of [-0.47, 0.64]) {
    g.save();
    g.rotate(a);
    line(
      [
        [-86, -1],
        [12, -7],
        [91, 0],
        [-27, 5],
      ],
      "#ffb893",
      1,
      "#76112c",
    );
    line(
      [
        [-75, 0],
        [75, -2],
      ],
      red,
      3,
    );
    g.restore();
  }
  arc(0, -19, 20, "#331623", 13, Math.PI, 2 * Math.PI);
  arc(0, -19, 20, "#ffd398", 5, Math.PI, 2 * Math.PI);
  path("M-32 -18 L32 -18 V26 L0 43 L-32 26Z", "#391423", "#ffce82", 3);
  dot(0, 0, 8, ivory);
  line(
    [
      [-2, 2],
      [2, 2],
      [6, 21],
      [-6, 21],
    ],
    null,
    0,
    ivory,
  );
  for (const i of [-1, 1]) gleam(i * 47, -65, 5, "#83383a");
});
// 7. Ledger. Rivets and ruled paper leave the number concealed until impact.
cell(7, () => {
  for (const d of [-1, 1]) {
    g.save();
    g.scale(d, 1);
    path("M0 -71 Q43 -86 114 -79 L123 77 Q52 65 0 87Z", "#16151b", "#fceaaf", 2);
    for (let i = 5; i >= 0; i--) {
      g.save();
      g.translate(i * 0.8, i * 1.3);
      path(
        "M0 -67 Q46 -88 105 -75 L111 61 Q64 54 0 77Z",
        grad(0, 0, 103, 0, "#76574a", "#eacfa8", "#fff7d1", "#e9d2b6"),
        "#6b4b40",
        0.85,
      );
      g.restore();
    }
    for (let j = 0; j < 13; j++)
      path(`M9 ${-57 + j * 9.8} Q53 ${-70 + j * 9.5} 97 ${-64 + j * 9.4}`, null, "#6047407a", 0.63);
    path("M83 -70 L89 57", null, "#a02c3278", 1.4);
    g.restore();
  }
  path("M-6 -64 Q10 -80 20 -84 L15 78 L7 71 L-1 87Z", "#b80d32", "#e49658", 1);
});
// 8. Uneven wet ink seal with unbroken negative space for a numeral.
cell(8, () => {
  for (let i = 0; i < 140; i++) {
    let a = r(0, tau),
      h = r(48, 119),
      [x, y] = polar(a, h);
    dot(x, y, r(0.35, 3.1) * (h > 90 ? 0.65 : 1), i % 3 ? "#9e0924" : "#de3725");
    if (i % 6 === 0) line([polar(a, 59), polar(a + 0.014, 55), [x, y]], red, 0.6, "#a00825");
  }
  for (let i = 0; i < 39; i++) {
    let a = r(0, tau);
    arc(0, 0, r(62, 73), "#9c001fee", r(1.2, 5), a, a + r(0.4, 2.6));
  }
  arc(0, 0, 57, "#a20a24", 2);
  arc(0, 0, 78, "#89051b", 0.9);
  for (let i = 0; i < 4; i++) {
    let [x, y] = polar((i * Math.PI) / 2, 68);
    gleam(x, y, 6, ivory);
  }
});
// 9. A bent brush of flame. Keep the thick edge, sparks and tips separate.
cell(9, () => {
  for (let i = 0; i < 59; i++) {
    let a = r(-3.46, 1.21),
      radius = r(64, 91),
      x = Math.cos(a) * radius,
      y = Math.sin(a) * radius;
    g.save();
    g.translate(x, y);
    g.rotate(a + Math.PI / 2);
    let len = r(33, 87),
      h = r(8, 24),
      q = i % 3;
    path(
      `M0 1 Q${len * 0.17} ${-h} ${len * 0.53} ${-h * 0.63} Q${len * 0.79} ${-h * 0.36} ${len} ${-h * 1.25} Q${len * 0.73} ${h * 0.07} ${len * 0.46} ${-h * 0.12} Q${len * 0.2} ${h} 0 1`,
      grad(0, 0, len, 0, "#fffa93", q ? "#ff8e0b" : "#ffbd21", "#e92309", "#e6190000"),
    );
    g.restore();
  }
  for (let i = 0; i < 5; i++)
    arc(0, 0, 71 + i * 2.8, i === 2 ? "#ffffc5" : "#ff9a11", i === 2 ? 4 : 3, -3.7, 1.43 - i * 0.03);
  for (let i = 0; i < 54; i++) dot(...polar(r(0, tau), r(85, 118)), r(0.5, 1.9), "#ffe674");
});
// 10. A loaded spring, lit on alternating coils.
cell(10, () => {
  for (let i = 0; i < 7; i++) {
    g.save();
    g.translate(-94 + i * 30, 0);
    g.transform(1, -0.24, 0, 1, 0, 0);
    g.scale(0.49, 1);
    arc(0, 0, 52, "#390f25", 21);
    arc(0, 0, 52, "#e9371c", 16);
    arc(0, 0, 52, "#ff9425", 8, 0.1, 3.75);
    arc(0, 0, 53, ivory, 3, 0.36, 3.34);
    g.restore();
  }
});
// 11. High-contrast impact. Black dry-brush marks alternate with paper.
cell(11, () => {
  for (let i = 0; i < 3; i++)
    for (let j = 0; j < 84; j++) {
      let a = r(0, tau),
        d = r(42, 121) - i * 14,
        b = r(0.009, 0.18);
      line([polar(a - b, 23), polar(a, d), polar(a + b, 22)], null, 0, [dark, "#fff5d2", "#191423"][i]);
    }
  dot(0, 0, 32, "#191423");
  gleam(0, 0, 21, white);
  for (let i = 0; i < 80; i++) {
    let a = r(0, tau);
    dot(...polar(a, r(74, 115)), r(0.7, 2.5), i % 2 ? "#17121a" : "#fff5db");
  }
});
// 12. Circular ink clouds.
cell(12, () => {
  for (let i = 0; i < 22; i++) {
    let a = (i * tau) / 22,
      rad = r(49, 76),
      [x, y] = polar(a, rad),
      size = r(19, 42);
    dot(x, y, size, grad(x, y - size, x, y + size, "#fffedb", "#c5e4e5", "#5996a2ac"));
    arc(x, y, size, "#15364d", 2.3, a - 1.74, a + 1.34);
    arc(x, y, size - 4, white, 3, a - 1.25, a + 0.48);
  }
  for (let i = 0; i < 4; i++) {
    g.rotate(1.54);
    path("M-13 -17 Q-45 -51 -26 -68 Q-5 -84 5 -57 Q7 -42 -13 -43 Q-23 -47 -16 -55", null, "#3c657e", 2.8);
  }
});

// 13–14. Escapement. The minute and hour hands share one real pivot.
cell(13, () => {
  const edge = grad(-40, -100, 75, 92, "#FFF7D5", "#FFB450", "#FFF6BB", "#BD7027", "#FFE888");
  haze(0, 0, 124, "#043241", "#03364C", "#158894B8", "#40DCC500");
  dot(0, 0, 104, "#071C32DB");
  arc(0, 0, 108, edge, 3);
  arc(0, 0, 101, ivory, 1);
  arc(0, 0, 72, edge, 1.25);
  arc(0, 0, 66, "#52F4E4", 1.2);
  for (let j = 0; j < 60; j++) {
    g.rotate(tau / 60);
    line(
      [
        [0, -99],
        [0, j % 5 ? -95 : -74],
      ],
      j % 5 ? "#6BEFCF" : edge,
      j % 5 ? 1.5 : 3.7,
    );
    if (!(j % 5)) {
      line(
        [
          [0, -118],
          [-4, -108],
          [0, -103],
          [4, -108],
          [0, -118],
        ],
        ivory,
        1,
        "#8AFDF0",
      );
      dot(0, -62, 2, ivory);
    }
  }
  for (let i = 0; i < 4; i++) {
    g.rotate(tau / 4);
    arc(0, -34, 23, "#21878C", 1.3);
    arc(0, -34, 18, "#56BCAE", 1.1, 0.3, 5.2);
    line(
      [
        [0, -60],
        [-7, -34],
        [0, -11],
        [7, -34],
        [0, -60],
      ],
      edge,
      1.2,
      "#022E3A88",
    );
    gleam(0, -34, 3, "#87FFF8");
  }
  arc(0, 0, 14, edge, 1.7);
  dot(0, 0, 9, "#0F8C95");
});
cell(14, () => {
  path(
    "M0 -107 L-8 -77 L-4 -69 L-3 -18 L-8 -1 L-4 13 L-7 25 L0 41 L7 25 L4 13 L8 -1 L3 -18 L4 -69 L8 -77Z",
    grad(-9, -12, 8, -12, "#DE802F", "#FFEE92", "#FFF1B7", "#B55B1A"),
    ivory,
    1.1,
  );
  path("M0 -93 L-4 -76 L0 -67 L4 -76Z", "#008480");
  dot(0, 0, 10, ivory);
  dot(0, 0, 7, "#138995");
  gleam(0, 0, 4, white);
});
// 15. A faceted shard. Palette comes from ImageColor3.
cell(15, () => {
  path("M-58 100 L-35 -24 L43 -116 L20 33Z", "#bfe4ff92", white, 4);
  path("M-58 100 L-35 -24 L43 -116 L-18 -12Z", white);
  path("M-58 100 L-18 -12 L20 33Z", "#e3e9ffbc");
  path("M43 -116 L20 33 L-18 -12Z", "#9bd1ff66");
});
// 16. Dyed separately for each incoming energy stream.
cell(16, () => {
  haze(0, 0, 124, white, "#FAFDFFF0", "#CADBFF80", "#DDE5FF00");
  for (let i = 0; i < 14; i++) {
    g.save();
    g.rotate(i * 2.4);
    let k = 1 - i * 0.044;
    g.scale(k, k);
    path(
      "M-117 21 Q-93 -93 -12 -88 Q66 -84 97 -15 Q64 -64 -6 -69 Q-87 -80 -117 21Z",
      grad(-114, 0, 91, -51, "#ffffff08", "#f2faff9b", "#ffffff", "#e4edff00"),
    );
    g.restore();
  }
  dot(0, 0, 21, white);
  gleam(0, 0, 54, white);
});
fs.writeFileSync("assets/original/signatures.png", page.toBuffer("image/png"));

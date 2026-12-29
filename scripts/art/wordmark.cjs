// Display lettering on a 512 × 252 block. Each row has the same optical width.
// Drawn as contours so the mark also builds on machines without design fonts.
const { createCanvas, Path2D } = require("@napi-rs/canvas");
const glyph = {
  R: "M1 2 L59 2 Q94 2 94 35 L94 46 Q94 66 78 73 L99 118 H65 L49 79 H34 V118 H1 Z M34 26 V55 H50 Q62 55 62 44 V36 Q62 26 50 26 Z",
  U: "M2 2 H35 V81 Q35 95 50 95 Q65 95 65 81 V2 H98 V79 Q98 120 50 120 Q2 120 2 79 Z",
  M: "M2 118 V2 H37 L50 50 L63 2 H98 V118 H71 V54 L57 100 H43 L29 54 V118 Z",
  Y: "M0 2 H35 L50 46 L65 2 H100 L67 75 V118 H33 V75 Z",
  C: "M97 49 H64 V39 Q64 25 50 25 Q36 25 36 39 V81 Q36 95 50 95 Q64 95 64 81 V69 H97 V82 Q97 120 49 120 Q3 120 3 78 V42 Q3 0 50 0 Q97 0 97 39 Z",
  H: "M2 2 H35 V45 H65 V2 H98 V118 H65 V72 H35 V118 H2 Z",
  A: "M0 118 L24 2 H76 L100 118 H67 L64 99 H36 L33 118 Z M40 75 H60 L50 25 Z",
  O: "M2 43 Q2 0 50 0 Q98 0 98 43 V77 Q98 120 50 120 Q2 120 2 77 Z M35 38 V82 Q35 95 50 95 Q65 95 65 82 V38 Q65 25 50 25 Q35 25 35 38 Z",
  S: "M95 37 H63 Q63 23 49 23 Q36 23 36 32 Q36 39 48 43 L69 50 Q97 59 97 83 Q97 120 50 120 Q2 120 2 80 H35 Q35 97 51 97 Q65 97 65 87 Q65 80 55 77 L29 68 Q3 59 3 35 Q3 0 49 0 Q95 0 95 37 Z",
};

module.exports = function drawMark() {
  const canvas = createCanvas(1024, 504);
  const g = canvas.getContext("2d");
  g.scale(2, 2);
  function line(s, y, widths, fill) {
    let x = 2;
    const scale = (508 - 4 * (s.length - 1)) / widths.reduce((a, b) => a + b);
    g.fillStyle = fill;
    for (const [i, ch] of [...s].entries()) {
      const w = widths[i] * scale;
      g.save();
      g.translate(x, y);
      g.scale(w / 100, 1);
      g.fill(new Path2D(glyph[ch]), "evenodd");
      g.restore();
      x += w + 4;
    }
  }
  line("RUMMY", 1, [89, 90, 111, 111, 89], "#F2DABB");
  line("CHAOS", 131, [94, 96, 107, 96, 96], "#DD4935");

  // Pinholes and short fibres live strictly inside the print. Their coverage
  // falls below a pixel after the mark is downsampled for small phones.
  g.globalCompositeOperation = "source-atop";
  g.fillStyle = "rgba(30,14,10,0.052)";
  let seed = 873237;
  const rnd = () => ((seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296);
  for (let i = 0; i < 4600; i++) {
    const x = rnd() * 512, y = rnd() * 252;
    g.fillRect(x, y, .45 + rnd() * 1.8, .35 + rnd() * .72);
    if (i % 20 === 0) g.fillRect(x - 2.7, y + .75, 2.9, .5);
  }
  return canvas;
};

if (require.main === module) {
  require("node:fs").writeFileSync("assets/original/wordmark.png", module.exports().toBuffer("image/png"));
}

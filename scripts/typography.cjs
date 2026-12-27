// Offline approximation of the screen font. See docs/RELEASE.md for the
// difference between this estimate and Studio's real text rendering.
const { createCanvas, GlobalFonts } = require("@napi-rs/canvas");
const fontDir = process.env.PREVIEW_FONTS;
if (fontDir)
  for (const name of ["latin", "500", "700", "900"]) GlobalFonts.registerFromPath(`${fontDir}/${name}.ttf`, "P" + name);
module.exports = function measureCards(output) {
  const metrics = output
    .replaceAll("\r", "")
    .split("\n")
    .filter((t) => t.startsWith("TEST\t"));
  if (!metrics.length) throw Error("No cards were measured");
  const cache = new Map(),
    ctx = createCanvas(4, 4).getContext("2d"),
    over = [],
    cards = new Set();
  let scaled = 0;
  for (let line of metrics) {
    const [, name, w, h, font, size, wrapped, scale, min, text] = line.split("\t");
    cards.add(name);
    const weight = font === "FredokaOne" ? 900 : font === "GothamMedium" ? 400 : 700;
    const smallest = scale === "true" ? +min : +size;
    for (let s = +size; s >= smallest; s--) {
      ctx.font = fontDir
        ? s + "px " + (weight === 900 ? "Platin," : "") + "P" + (weight === 400 ? 500 : weight)
        : weight + " " + s + 'px "' + (weight === 900 ? "Arial Black" : "Arial") + '","Malgun Gothic"';
      const measure = (char) => {
        const key = s + "/" + weight + char;
        if (!cache.has(key)) cache.set(key, ctx.measureText(char).width);
        return cache.get(key);
      };
      let max = 0,
        rows = 0;
      for (const value of text.split("|")) {
        rows++;
        let row = 0;
        for (const c of value) {
          const cw = measure(c);
          if ((wrapped === "true" || scale === "true") && row + cw > +w) {
            rows++;
            row = 0;
          }
          row += cw;
          max = Math.max(max, row);
        }
      }
      if (max <= +w + 2 && rows * s * 1.15 <= +h + 2) {
        if (s < +size) scaled++;
        break;
      }
      if (s === smallest) over.push([name, Math.round(max - w), Math.round(rows * s * 1.15 - h), s, text]);
    }
  }
  console.log(
    "Checked",
    cards.size,
    "cards",
    metrics.length,
    "labels",
    scaled,
    "resized",
    over.length,
    "overflows",
  );
  if (over.length) {
    console.error(over.slice(0, 8));
    process.exitCode = 1;
  }
};

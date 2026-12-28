// Offline texture compiler. Node >= 24, pngjs 7. Sizes stay within the 1024px EditableImage limit.
// Decoding these small, static RGBA buffers requires no web request or per-pixel Luau loop.
const { PNG } = require("pngjs");
const fs = require("node:fs");
const z = require("node:zlib");
const root = "assets/packed";
const keys = process.argv.slice(2).filter((k) => !k.startsWith("--"));
const emit = process.argv.includes("--hosted");
if (emit) fs.mkdirSync("tools/hosted", { recursive: true });
fs.mkdirSync(root, { recursive: true });
for (const key of ["rooftop", "reactions", "relics", "arsenal", "arcana", "inlay", "gilding", "chrome", "wordmark", "legends", "lounge", "stage", "letters", "activation", "signatures", "cutins", "finale", "salon", "medals", "tokens", "crests"]) {
  if (keys.length && !keys.includes(key)) continue;
  const im = PNG.sync.read(fs.readFileSync("assets/original/" + key + ".png"));
  const w =
    { rooftop: 1024, medals: 1000, tokens: 1000, crests: 1008, salon: 768, chrome: 1024, reactions: 640, inlay: 384, gilding: 384, wordmark: 512, lounge: 320, legends: 640, stage: 640, letters: 1024, activation: 1024, signatures: 1024, cutins: 1024, finale: 1024 }[key] || 640;
  const h = Math.round((im.height * w) / im.width);
  const out = Buffer.alloc(w * h * 4);
  // Area resampling in premultiplied alpha. Output uses straight RGBA.
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const left = (x * im.width) / w,
        top = (y * im.height) / h;
      const right = ((x + 1) * im.width) / w,
        bottom = ((y + 1) * im.height) / h;
      let weight = 0,
        opacity = 0,
        r = 0,
        g = 0,
        b = 0;
      for (let j = Math.floor(top); j < bottom; j++)
        for (let i = Math.floor(left); i < right; i++) {
          const k = (j * im.width + i) * 4;
          const f = (Math.min(i + 1, right) - Math.max(i, left)) * (Math.min(j + 1, bottom) - Math.max(j, top));
          const a = f * im.data[k + 3];
          weight += f;
          opacity += a;
          r += im.data[k] * a;
          g += im.data[k + 1] * a;
          b += im.data[k + 2] * a;
        }
      const k = (y * w + x) * 4;
      if (opacity / weight >= 1) {
        out[k] = Math.round(r / opacity);
        out[k + 1] = Math.round(g / opacity);
        out[k + 2] = Math.round(b / opacity);
        out[k + 3] = Math.round(opacity / weight);
      }
    }
  if (emit)
    fs.writeFileSync("tools/hosted/" + key + ".png", PNG.sync.write({ width: w, height: h, data: out }));
  // Keep the checked-in StringValues small enough for Studio's property editor.
  const params = { [z.constants.ZSTD_c_compressionLevel]: 19 };
  const packed = z.zstdCompressSync(out, { params });
  if (!z.zstdDecompressSync(packed).equals(out)) throw Error("roundtrip failed");
  const encoded = packed.toString("base64"),
    chunks = encoded.match(/.{1,120000}/g);
  // A sheet that shrank must not leave its old tail behind.
  for (const f of fs.readdirSync(root)) if (new RegExp("^" + key + "_\\d+\\.txt$").test(f)) fs.rmSync(root + "/" + f);
  for (let i = 0; i < chunks.length; i++)
    fs.writeFileSync(root + "/" + key + "_" + (i + 1) + ".txt", chunks[i]);
  fs.writeFileSync(root + "/" + key + ".txt", [w, h, chunks.length].join(" "));
  console.log(key, w, h, packed.length, chunks.length);
}

// These fixtures contain only flat colours. No private images or encoder are required.
"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const {createHash} = require("node:crypto");
const {zstdDecompressSync} = require("node:zlib");
const {schedule} = require("../scripts/illustrated-takes.cjs");
const {dictionary, tracks, pack, keep} = require("../scripts/motion.cjs");
const {assemble} = require("../scripts/shared-motion.cjs");
const {install} = require("../scripts/illustrated-cards.cjs");
const {applyRetakes} = require("../scripts/retake-motion.cjs");

test("the new cuts retain all base frames, fast windows and the original 5.5 s clock", () => {
  for (const [key, count] of [["light",208],["luffy",214]]) {
    const times = schedule(key);
    assert.equal(tracks[key].ticks, 48*5.5);
    assert.equal(times.length, count);
    assert.deepEqual(times, [...new Set(times)].sort((a,b) => a-b));
    for (let i=0; i<tracks[key].ticks; i++) if (keep(tracks[key],i)) assert(times.includes(i));
    assert(times.at(-1)<tracks[key].ticks);
  }
});

test("a partner image from another export never installs its paired film", t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(),"illustrated-take-"));
  const write = (name,data) => fs.writeFileSync(path.join(dir,name),data);
  t.after(() => {
    for (const file of ["place","light.card","light.m2","light.json"]) fs.rmSync(path.join(dir,file),{force:true});
    fs.rmdirSync(dir);
  });
  const digest = data => createHash("sha256").update(data).digest("hex");
  const width=320, book=Buffer.alloc(dictionary);
  const frame=pack(Buffer.alloc(width*180/16));
  const packets=[pack(book), ...Array(tracks.light.ticks).fill(frame)];
  const film=assemble("light",width,[],book,{width,book,packets});
  write("place","source");
  write("light.card","incorrect");
  write("light.m2",film);
  write("light.json",JSON.stringify({source:digest("source"),film:digest(film),card:digest("correct")}));
  const saved={films:new Map([["light","original"]])};
  assert.throws(()=>applyRetakes(saved,path.join(dir,"place"),dir,["light"]),/incomplete illustration/);
  assert.equal(saved.films.get("light"),"original");
});

let canvas;
try { canvas = require.resolve("@napi-rs/canvas"); } catch {}
test("album edits touch only the two known thumbnails and their masters", {skip:!canvas}, () => {
  const w=40,h=12;
  const bytes=Buffer.alloc(w*h*4,15);
  const original=[w+" "+h+" 1",pack(bytes).toString("base64")];
  const manifest={
    light:{key:"portraitlight",thumb:[1,2,12,9]},
    luffy:{key:"portraitluffy",thumb:[14,2,12,9]},
    sukuna:{key:"portraitsukuna",thumb:[27,2,12,9]},
  };
  const saved={manifest,textures:new Map([["portraitfolio",original],["portraitsukuna","original"]])};
  const solid=v=>Buffer.alloc(1024*768*4,Buffer.from([v,v,v,255]));
  const cards=new Map([["light",solid(64)],["luffy",solid(192)]]);
  const small=Buffer.alloc(15);
  assert.throws(()=>install(saved,new Map([["light",cards.get("light")],["luffy",small]])),/invalid card/);
  assert.strictEqual(saved.textures.get("portraitfolio"),original);
  assert.equal(manifest.light.illustrated,undefined);
  manifest.sukuna.thumb[0]=25;
  assert.throws(()=>install(saved,cards),/overlapping portrait/);
  assert.equal(saved.textures.size,2);
  manifest.sukuna.thumb[0]=27;
  install(saved,cards);
  const read=name=>zstdDecompressSync(Buffer.from(saved.textures.get(name).slice(1).join(""),"base64"));
  const album=read("portraitfolio");
  for(const [key,card] of cards) {
    assert.equal(manifest[key].illustrated,true);
    assert(read("portrait"+key).equals(card));
    const [x,y,tw,th]=manifest[key].thumb;
    for(let j=y;j<y+th;j++) for(let i=x;i<x+tw;i++)card.copy(bytes,(j*w+i)*4,0,4);
  }
  assert(album.equals(bytes));
  assert.equal(saved.textures.get("portraitsukuna"),"original");
  assert.equal(manifest.sukuna.illustrated,undefined);
});

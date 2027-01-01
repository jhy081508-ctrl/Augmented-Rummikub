// Build the two alternate local tracks and their matching stills together.
// node scripts/illustrated-takes.cjs light|luffy art-dir work-dir previous.rbxl
// Optional last three arguments are the strip error budgets. To tune an
// encode without redrawing, set REUSE_RENDER=1 in the same private workdir.
"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {createHash} = require("node:crypto");
const {tracks, keep, sharedValues, verify} = require("./motion.cjs");
const {focusFrame} = require("./cinematics/film-focus.cjs");
const {assemble, run, widthFor} = require("./shared-motion.cjs");
const digest = b => createHash("sha256").update(b).digest("hex");
const takes = {
  light: { scene: "final-line", pictures:["verdict"], bursts:[[11,111],[143,192]], limits:[27,60,290] },
  luffy: { scene: "liberation", pictures:["dawn-moon","dawn-break"], bursts:[[18,64],[87,145],[161,215]], limits:[27,60,290] },
};
function schedule(key) {
  const shot = takes[key], track = tracks[key];
  const ticks = [];
  for(let tick=0;tick<track.ticks;tick++) {
    if (keep(track,tick) || shot.bursts.some(([a,b])=>tick>=a && tick<=b)) ticks.push(tick);
  }
  return ticks;
}

async function render(key, dir, width, ticks, rawFile, cardFile) {
  const {canvas,ctx}=require("./cinematics/stage.cjs");
  const film=require("./cinematics/"+takes[key].scene+".cjs");
  assert.equal(film.ticks,tracks[key].ticks);
  const {draw,poster}=await film.build(dir);
  const c=canvas(), g=ctx(c), target=canvas(width,width*9/16), p=ctx(target);
  const card=canvas(1024,768), a=ctx(card);
  g.lineJoin="round";
  g.imageSmoothingQuality=p.imageSmoothingQuality=a.imageSmoothingQuality="high";
  poster(a);
  const rgba=a.getImageData(0,0,1024,768).data;
  fs.writeFileSync(cardFile,rgba);
  const fd=fs.openSync(rawFile,"w");
  try {
    let index=0;
    for (const tick of ticks) {
      g.save();
      draw(g,tick/48);
      g.restore();
      p.drawImage(c,0,0,target.width,target.height);
      const raw=p.getImageData(0,0,target.width,target.height).data;
      const frame=focusFrame(raw,target.width,target.height,tick,key);
      assert.equal(fs.writeSync(fd,frame),frame.length);
      if (++index%40===0 || index===ticks.length) console.log(key,"render",index,"/",ticks.length);
    }
  } finally {fs.closeSync(fd)}
}
async function main(key,dir,work,file,...limits) {
  assert(Object.hasOwn(takes,key)&&dir&&work&&file,"expected a key, art folder, output folder and source place");
  const ticks=schedule(key);
  const shot=takes[key], width=widthFor(key);
  const opts=limits.length?limits.map(Number):shot.limits;
  assert(opts.length===3&&opts.every(n=>Number.isSafeInteger(n)&&n>0&&n<=4096));
  fs.mkdirSync(work,{recursive:true});
  const out = ext => path.join(work,key+ext);
  const frameFile=out(".rgba"), card=out(".card"), bin=out(".bin");
  const stamp=digest(Buffer.concat([
    ...shot.pictures.map(name=>fs.readFileSync(path.join(dir,name+".png"))),
    ...[shot.scene,"stage","album-stage","verdict","film-focus"].map(m=>fs.readFileSync(path.join(__dirname,"cinematics",m+".cjs"))),
    Buffer.from(JSON.stringify({width,ticks,render:render.toString()})),
  ]));
  if (process.env.REUSE_RENDER==="1") {
    assert.equal(fs.readFileSync(out(".stamp"),"utf8"),stamp,"stale illustrated render");
  } else {
    fs.writeFileSync(out(".stamp"),"");
    await render(key,dir,width,ticks,frameFile,card);
    fs.writeFileSync(out(".stamp"),stamp);
  }
  assert.equal(fs.statSync(frameFile).size,ticks.length*width*width*9/4);
  assert.equal(fs.statSync(card).size,1024*768*4);
  const options=[frameFile,bin,ticks.length,width,...opts].map(String);
  console.log("Encoding",key,width,ticks.length,opts);
  run(process.env.MOTION_PACK||(process.platform==="win32"?"tools/compact-pack.exe":"tools/compact-pack"),options);
  const data=assemble(key,width,ticks,fs.readFileSync(bin));
  const values=sharedValues(key,data);
  verify(values);
  assert.equal(values.size,0);
  const meta={source:digest(fs.readFileSync(file)),film:digest(data),card:digest(fs.readFileSync(card)),stamp};
  fs.writeFileSync(out(".m2"),data);
  fs.writeFileSync(out(".json"),JSON.stringify(meta)+"\n");
  console.log(key,"encoded",data.length,"bytes");
}
if (require.main===module) main(...process.argv.slice(2)).catch(err=>{console.error(err);process.exitCode=1});
module.exports={schedule,takes};

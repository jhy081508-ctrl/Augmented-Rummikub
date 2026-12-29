// Render the optional local films, no network or new Roblox assets.
// node scripts/red-shots.cjs <profile> [--study | --frame 1.75]
const fs=require('node:fs')
const {W,H,canvas,ctx}=require('./cinematics/stage.cjs')
const key=process.argv[2]
const modules={
  guy:'eighth-gate', sukuna:'shrine', luffy:'dawn', naruto:'vortex',
  saitama:'impact', light:'verdict', tanjiro:'embers', zilean:'hourglass',
}
if(!Object.hasOwn(modules,key))throw Error('Expected '+Object.keys(modules).join(', '))
const scene=require('./cinematics/'+modules[key]+'.cjs')
const root='tools/rushes/'
fs.mkdirSync(root,{recursive:true})
async function run(){
  const draw=await scene.build()
  const c=canvas(),g=ctx(c)
  function render(t){
    g.save();g.lineJoin='round';g.imageSmoothingQuality='high';draw(g,t);g.restore()
    return c
  }
  if(process.argv.includes('--shared')){
    // Render directly into the game packer. No screenshot, video or older
    // fight reel is used as an intermediate source for the portrait films.
    const [width,mode,file]=process.argv.slice(process.argv.indexOf('--shared')+1)
    const {tracks,keep}=require('./motion.cjs'),track=tracks[key],w=Number(width)
    if(w<320||w>W||w%64!==0||!['base','bursts'].includes(mode)||scene.ticks!==track.ticks)
      throw Error('Bad shared film request')
    const small=canvas(w,w*9/16),p=ctx(small)
    p.imageSmoothingEnabled=true
    p.imageSmoothingQuality='high'
    const fd=fs.openSync(file,'wx')
    try{
      for(let i=0;i<scene.ticks;i++){
        if(i%2!==0&&(mode==='base'||!keep(track,i)))continue
        p.drawImage(render(i/48),0,0,small.width,small.height)
        fs.writeSync(fd,p.getImageData(0,0,small.width,small.height).data)
      }
    }finally{fs.closeSync(fd)}
  }else if(process.argv.includes('--frame')){
    const n=Number(process.argv[process.argv.indexOf('--frame')+1])
    fs.writeFileSync(root+key+'-'+n+'.png',render(n).toBuffer('image/png'))
  }else if(process.argv.includes('--study')){
    const sheet=canvas(1536,216*Math.ceil(scene.study.length/4)),p=ctx(sheet)
    p.imageSmoothingQuality='high'
    scene.study.forEach((t,i)=>p.drawImage(render(t),384*(i%4),216*Math.floor(i/4),384,216))
    fs.writeFileSync(root+key+'-sheet.jpg',sheet.toBuffer('image/jpeg',93))
  }else{
    const out=fs.openSync(root+key+'.rgba','w')
    try{
      for(let i=0;i<scene.ticks;i++){
        render(i/48)
        const data=g.getImageData(0,0,W,H).data
        fs.writeSync(out,data)
        if((i+1)%48===0) console.log(key,i+1,scene.ticks)
      }
    }finally{fs.closeSync(out)}
  }
}
run().catch(e=>{console.error(e);process.exitCode=1})

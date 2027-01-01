// Stage for the local illustrated tracks. Map only the screen's painted
// viewport to a texture. The original files never enter the place.
const assert = require("node:assert/strict")
const {loadImage}=require("@napi-rs/canvas")
const {sourceRect}=require("../source-panel.cjs")
const {canvas,ctx,at,fade,fill,grad,solid,radial,glow,flare,line,type,clamp,ease,out,hash}=require("./stage.cjs")
const {PI,sin,cos}=Math

// A paper matte connected to the perimeter. Never key the white clothes,
// teeth, hair or the sky inside the artist's outline. Subpixel coverage at
// the contour is important when the camera passes close to the clouds.
function paperMatte(g,w,h) {
  const rgba=g.getImageData(0,0,w,h),p=rgba.data
  const seen=new Uint8Array(w*h),queue=new Uint32Array(w*h)
  let head=0,tail=0
  function visit(i) {
    if (seen[i]) return
    seen[i]=1
    const j=i*4, r=p[j],v=p[j+1],b=p[j+2]
    const low=Math.min(r,v,b),chroma=Math.max(r,v,b)-low
    if (low<210 || chroma>10) return
    queue[tail++]=i
  }
  for (let i=0;i<w;i++){visit(i);visit(w*(h-1)+i)}
  for (let i=0;i<h;i++){visit(w*i);visit(w*i+w-1)}
  while (head<tail){
    const i=queue[head++]
    p[4*i+3]=0
    if(i>=w)visit(i-w)
    if(i<w*(h-1))visit(i+w)
    if(i%w)visit(i-1)
    if(i%w<w-1)visit(i+1)
  }
  // Filter the matte once in texture space so a distant rim stays antialiased.
  const alpha=new Uint8ClampedArray(w*h)
  for(let i=0;i<alpha.length;i++)alpha[i]=p[4*i+3]
  for(let i=w+1;i<alpha.length-w-1;i++){
    if(!seen[i])continue
    p[4*i+3]=(alpha[i]*4+alpha[i-1]+alpha[i+1]+alpha[i-w]+alpha[i+w])/8
  }
  g.putImageData(rgba,0,0)
}

async function texture(file,expectedHeight,paper=false){
  const src=await loadImage(file)
  const sheet=canvas(src.width,src.height),context=ctx(sheet)
  context.drawImage(src,0,0)
  const [x,y,w,h]=sourceRect(context.getImageData(0,0,src.width,src.height))
  assert(w===1170&&h===expectedHeight,"Unexpected illustration viewport in "+file)
  const plate=canvas(w,h),g=ctx(plate)
  g.drawImage(sheet,x,y,w,h,0,0,w,h)
  if(paper)paperMatte(g,w,h)
  return plate
}

// Single typeset exposure. The accent and shadow have no offset glyphs.
function signature(g,t,x,y,caption,name,em,light,accent){
  if(t<=0)return
  const reveal=out(t,0,.40),opacity=ease(t,.01,.21)
  at(g,x,y+14*(1-reveal),1+.045*(1-reveal))
  fade(g,opacity)
  const width=em*([ ...caption ].reduce((n,c)=>n+(c===" "?.36:1),0)+.4)
  glow(g,0,-.18*em,width*.87,em*1.93,"#0d040e",.82,0,"source-over")
  const small=.31*em,sy=-em*.92,edge=(name.length*.54+.45)*small
  for(const k of [-1,1]){
    const a=k*edge,b=k*(edge+(width*.49-edge)*reveal)
    line(g,a,sy,b,sy,1.2,grad(g,a,sy,b,sy,light,light+"00"))
    at(g,a,sy,1,PI*.25);fill(g,light,-1.7,-1.7,3.4,3.4);g.restore()
  }
  type(g,name,0,sy,small,small*.13,light,1,.56)
  g.save()
  g.shadowColor=accent;g.shadowBlur=7
  type(g,caption,0,0,em,em*(.052+.078*(1-reveal)),
      grad(g,0,-.47*em,0,.47*em,"#ffffff","#fff7ea",light),1,.36)
  g.restore()
  const ty=em*.722,len=width*.32*reveal
  line(g,-len,ty,len,ty,1.4,grad(g,-len,ty,len,ty,light+"00",light,light+"00"))
  at(g,0,ty,3,PI/4);fill(g,light,-1,-1,2,2);g.restore()
  flare(g,0,ty,90,accent,.38+.36*ease(t,.1,.26))
  g.restore();g.restore()
}

// Lens-space motes with a near/far plane. Emitters use a repeatable seed so
// rendering an arbitrary clock tick is identical to playing the entire take.
function motes(g,t,count,light,warm,alpha,depth,dx=0){
  fade(g,alpha,"lighter")
  for(let i=0;i<count;i++){
    const z=.21+hash(i+113)*.89
    const phase=2*PI*hash(795+i)
    let y=710-((hash(i+27)*812+(t+3)*(18+z*z*60))%812)
    let x=1100*hash(i+161)-45+dx*z+sin(phase+t*.86)*25
    const mag=1+depth*z
    x=512+(x-512)*mag
    y=288+(y-288)*mag
    if(x<-15||x>1040||y<-15||y>590)continue
    const r=.45+z*z*2.12,k=clamp(.49+.44*sin(phase+t*(2+z)))
    const color=i%3?light:warm
    if(z>.86)glow(g,x,y,r*4,r*4,color,k*.36)
    at(g,x,y,r,-.28+sin(phase+t)*.8)
    fade(g,k);fill(g,color,-.45,-1.12,.94,2.22);g.restore();g.restore()
  }
  g.restore()
}
module.exports={texture,signature,motes}

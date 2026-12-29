// Offline cel stage. All positions are in the 1024 x 576 composition, time in seconds.
const {createCanvas, loadImage, Path2D, GlobalFonts} = require('@napi-rs/canvas')
const fs=require('node:fs')
const W=1024, H=576, TAU=2*Math.PI
const {sin,cos,abs,exp,sqrt,pow,floor}=Math
const clamp=x=>Math.max(0,Math.min(1,x)), mix=(a,b,t)=>a+(b-a)*t
const ramp=(x,a,b)=>clamp((x-a)/(b-a)), sm=x=>x*x*(3-2*x)
const ease=(x,a,b)=>sm(ramp(x,a,b)), out=(x,a,b)=>1-(1-ramp(x,a,b))**4
const bell=(t,a,b,c)=>ease(t,a,b)*(1-ease(t,b,c)), hit=(t,at,k=8)=>t<at?0:exp(-(t-at)*k)
const frac=n=>n-floor(n)
function hash(n){
  n=Math.imul(n^(n>>>16),0x7feb352d)
  n=Math.imul(n^(n>>>15),0x846ca68b)
  return ((n^(n>>>16))>>>0)/4294967296
}
function canvas(w=W,h=H){return createCanvas(w,h)}
async function art(name){return loadImage('assets/collab/source/'+name+'.jpg')}
const ctx=c=>c.getContext('2d')
function at(g,x,y,s=1,theta=0,sy=s){g.save();g.translate(x,y);if(theta)g.rotate(theta);g.scale(s,sy)}
function fade(g,a,blend){g.save();g.globalAlpha*=clamp(a);if(blend)g.globalCompositeOperation=blend}
function fill(g,c,x=0,y=0,w=W,h=H){g.fillStyle=c;g.fillRect(x,y,w,h)}
function solid(g,c,a,blend){if(a<=0)return;fade(g,a,blend);fill(g,c);g.restore()}
function stops(gr,colors){colors.forEach((v,i)=>Array.isArray(v)?gr.addColorStop(v[0],v[1]):gr.addColorStop(i/(colors.length-1),v));return gr}
function grad(g,x,y,u,v,...colors){return stops(g.createLinearGradient(x,y,u,v),colors)}
function radial(g,x,y,r,...colors){return stops(g.createRadialGradient(x,y,0,x,y,r),colors)}
function path(d){
  if(typeof d==='string')return new Path2D(d)
  if(!Array.isArray(d))return d
  let p=new Path2D();p.moveTo(d[0],d[1])
  for(let i=2;i<d.length;i+=2)p.lineTo(d[i],d[i+1])
  p.closePath();return p
}
function shape(g,d,c,stroke,w=1){
  const p=path(d)
  if(c){g.fillStyle=c;g.fill(p)}
  if(stroke){g.lineWidth=w;g.strokeStyle=stroke;g.stroke(p)}
  return p
}
function line(g,x,y,a,b,w,c){g.beginPath();g.moveTo(x,y);g.lineTo(a,b);g.lineWidth=w;g.strokeStyle=c;g.stroke()}
function oval(g,x,y,rx,ry,c,s,w=1){
  g.beginPath();g.ellipse(x,y,rx,ry,0,0,TAU)
  if(c){g.fillStyle=c;g.fill()}
  if(s){g.lineWidth=w;g.strokeStyle=s;g.stroke()}
}
function glow(g,x,y,w,h,c,a=1,theta=0,mode='lighter'){
  if(a<.002||w<.1||h<.1)return
  at(g,x,y,w,theta,h)
  g.globalCompositeOperation=mode;g.globalAlpha*=clamp(a)
  fill(g,radial(g,0,0,1,c,[.16,c+'b0'],[.49,c+'4a'],c+'00'),-1,-1,2,2)
  g.restore()
}
function flare(g,x,y,r,color,a,angle=0){
  if(a<.001)return
  glow(g,x,y,r*.41,r*.21,color,a*.55,angle)
  glow(g,x,y,r,3.5,color,a*.78,angle)
  glow(g,x,y,r*.66,1.35,'#fff6d8',a,angle)
  glow(g,x,y,r*.22,1.3,'#ffd2b7',a*.9,angle-1.3)
  glow(g,x,y,12,10,'#ffedda',a)
}
function edges(g,x=512,y=270,alpha=.92){
  at(g,x,y,1,0,.73);g.globalAlpha*=alpha
  fill(g,radial(g,0,0,705,'#04000d00',[.36,'#04000c00'],[.69,'#05000c56'],'#04000cff'),-1600,-1100,3200,2200);g.restore()
}
function clipArt(g,img,d){g.save();g.clip(path(d));g.drawImage(img,0,0);g.restore()}
function sparks(g,t,seed,count,speed,color,amount,rush=0,center=[512,288]){
  if(amount<.001)return
  fade(g,amount,'lighter')
  for(let i=seed;i<seed+count;i++){
    const depth=hash(i*7+85)**3,len=.75+depth*3,progress=frac(hash(i*13+3)+t*speed*(.08+.33*depth))
    const angle=i*2.4+t*.3,ox=1120*hash(i+733)-560+sin(angle*2+progress*6)*38
    const x=center[0]+ox*(1+rush*(.52+depth)),y=625-progress*690+(progress-.5)*-rush*380
    const w=len*(.5+.5*sin(i+t*6)**2),vx=5*depth*cos(angle*2+progress*6)+rush*ox*.1
    g.globalAlpha=clamp(amount*(.26+hash(i+52)*.69)*sin(progress*Math.PI))
    const ink=(i%3===0?'#ffe5b3':color)
    shape(g,[x-w*.5,y,x+vx,y-len*(3+rush*6),x+w*.55,y,x-vx*.15,y+w],ink)
    if(depth>.62)glow(g,x,y,w*4,w*5,color,.49)
  }
  g.restore()
}
// Tileable value noise, advected through two independent velocity fields.
const lattice=Float32Array.from({length:65536},(_,i)=>hash(i+9032))
function noise(x,y){
  let a=floor(x),b=floor(y);x=sm(x-a);y=sm(y-b)
  let i=a&255,j=(a+1)&255,k=(b&255)<<8,l=((b+1)&255)<<8
  return mix(mix(lattice[k+i],lattice[k+j],x),mix(lattice[l+i],lattice[l+j],x),y)
}
function fbm(x,y){return noise(x,y)*.53+noise(x*2.1+11,y*2.1)*.27+noise(x*4.25,y*4.25+32)*.13+noise(x*9.1,y*9.1)*.07}
function nebula(seed){
  const c=canvas(1536,864),g=ctx(c),pic=g.createImageData(c.width,c.height)
  let k=0
  for(let y=0;y<c.height;y++)for(let x=0;x<c.width;x++){
    let u=x/140+seed,v=y/145+16,a=fbm(u,v),b=fbm(u+7,v+18),n=fbm(u+3.1*b,v+2.8*a)
    let d=clamp((n-.16)*1.4)*.76+.24*fbm(u*6,v*6)
    pic.data[k++]=245;pic.data[k++]=228;pic.data[k++]=219;pic.data[k++]=Math.round(255*d**2.4)
  }
  g.putImageData(pic,0,0);return c
}
function tint(c,color){const out=canvas(c.width,c.height),g=ctx(out);g.drawImage(c,0,0);g.globalCompositeOperation='source-in';fill(g,color,0,0,c.width,c.height);return out}
function atmosphere(g,clouds,t,col,a,rot=0,zoom=1){
  const pic=clouds[col]||(clouds[col]=tint(clouds.map,col))
  at(g,512,288,zoom,rot)
  g.globalCompositeOperation='lighter';g.globalAlpha*=clamp(a)
  g.drawImage(pic,-768+65*sin(.69*t),-432+92*cos(.84*t));g.restore()
}
// Every word uses the same restrained serif setting as the original two films.
if(fs.existsSync('C:/Windows/Fonts/HANBatangB.ttf'))GlobalFonts.registerFromPath('C:/Windows/Fonts/HANBatangB.ttf','ShotType')
function type(g,text,x,y,size,gap,c,scale=1,space=1){
  const letters=[...text],n=letters.length
  g.textBaseline='middle';g.textAlign='center';g.font=size+'px "ShotType","HCR Batang","Batang",serif'
  g.fillStyle=c
  const advance=ch=>(size+gap)*(ch===' '?space:1)
  let pen=x-letters.reduce((w,c)=>w+advance(c),0)/2
  for(const ch of letters){
    const step=advance(ch)
    if(ch!==' '){at(g,pen+step/2,y,scale);g.fillText(ch,0,0);g.restore()}
    pen+=step
  }
}
function legend(g,t,x,y,main,label,size,ink,base,small=false,space=1){
  if(t<0)return
  let f=out(t,0,.38),a=ease(t,0,.2),gap=size*(.1+.18*(1-f)),len=(main.length-1-(1-space)*(main.split(' ').length-1))*(gap+size)+size
  at(g,x,y+10*(1-f),1+.11*(1-f))
  fade(g,a)
  glow(g,0,-14,len*.87,size*1.55,'#08010c',.86,0,'source-over')
  if(label){
    let sy=-size*.85,ls=size*.27,edge=label.length*ls*.66+13,span=Math.max(26,len/2-edge+15)*f
    for(let side of [-1,1]){
      let x1=side*edge,x2=side*(edge+span)
      line(g,x1,sy,x2,sy,1.4,grad(g,x1,sy,x2,sy,base+'fa',base+'00'))
      at(g,x1,sy,1,Math.PI*.25);fill(g,base,-2,-2,4,4);g.restore()
    }
    type(g,label,0,sy,ls,ls*.28,base)
  }
  const tone=grad(g,0,-size*.41,0,size*.47,'#fffffd',[.47,'#fff7ed'],base)
  g.shadowColor='#07000b';g.shadowBlur=12;g.shadowOffsetY=4
  type(g,main,0,0,size,gap,tone,1,space)
  g.shadowColor=ink;g.shadowBlur=10;g.shadowOffsetY=0
  type(g,main,0,0,size,gap,tone,1,space)
  g.shadowBlur=0;g.shadowColor='transparent'
  const ty=size*.69
  for(let s of [-1,1]){
    const w=(small?42:len*.24)*f*s
    line(g,0,ty,w,ty,1.1,grad(g,0,ty,w,ty,base,ink+'00'))
  }
  at(g,0,ty,small?2.2:3.4,Math.PI/4);fill(g,base,-1,-1,2,2);g.restore()
  flare(g,0,ty,112,ink,.46+hit(t,.13,6)*.45)
  g.restore();g.restore()
}
module.exports={W,H,TAU,clamp,mix,ramp,sm,ease,out,hit,bell,hash,frac,canvas,ctx,art,at,fade,fill,solid,grad,radial,path,shape,line,oval,glow,flare,edges,clipArt,sparks,noise,fbm,nebula,atmosphere,type,legend}

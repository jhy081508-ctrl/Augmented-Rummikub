// Compositing primitives shared by the personal cut-ins. The recovered panel
// stays in source-pixel coordinates. Animated details get their own mattes.
const {loadImage,Path2D}=require('@napi-rs/canvas')
const {
  canvas,ctx,at,fade,fill,grad,radial,shape,path,line,oval,glow,hash,frac,TAU,
  mix,clamp,bell,hit,ease,noise
}=require('./stage.cjs')
const {sin,cos,sqrt,abs,PI}=Math
const portrait=key=>loadImage('assets/collab/source/'+key+'.png')
function crop(img,mask){
  const layer=canvas(img.width,img.height),p=ctx(layer)
  p.clip(path(mask));p.drawImage(img,0,0)
  return layer
}
function colorize(img,col){
  const layer=canvas(img.width,img.height),p=ctx(layer)
  p.drawImage(img,0,0);p.globalCompositeOperation='source-in'
  fill(p,col,0,0,layer.width,layer.height)
  return layer
}
function curve(p,d,w,c,join='round'){
  p.save();p.lineJoin=p.lineCap=join;p.strokeStyle=c;p.lineWidth=w;p.stroke(path(d));p.restore()
}
function arc(p,x,y,rx,ry,angle,start,end,w,c){
  if(Math.min(rx,ry,w)<=0||end<=start)return
  p.beginPath();p.ellipse(x,y,rx,ry,angle,start,end);p.lineWidth=w;p.strokeStyle=c;p.stroke()
}
// A subdivided ribbon in screen space. Variable width and tangents keep
// pressure cones and smoke ribbons smooth even after a tight camera move.
function strip(p,pts,width,ink){
  let a=[],b=[]
  for(let i=0;i<pts.length;i++){
    const [x,y]=pts[i],u=pts[Math.max(i-1,0)],v=pts[Math.min(i+1,pts.length-1)]
    const dx=v[0]-u[0],dy=v[1]-u[1],l=Math.max(.01,Math.hypot(dx,dy))
    const w=(typeof width==='function'?width(i/(pts.length-1)):width)/l
    a.push(x-dy*w,y+dx*w);b.unshift(x+dy*w,y-dx*w)
  }
  shape(p,a.concat(b),ink)
}
function rayField(g,t,x,y,amount,ink,seed=0,count=94,inner=138){
  if(amount<=0)return
  fade(g,amount)
  at(g,x,y)
  for(let i=0;i<count;i++){
    let a=(i+hash(seed+i*7)*.9)*TAU/count,k=hash(145+i+seed)
    let d=inner+frac(hash(481+i)+t*(.23+1.4*hash(197+i)))*470
    let length=38+k**2*324,w=.44+3.7*k**5
    at(g,0,0,1,a)
    shape(g,[d,0,d+length,-w*.8,d+length*1.35,0,d+length*.7,w*.67],
      grad(g,d,0,d+length,0,ink+'00',ink+(i%4?'83':'ea'),ink+'00'))
    g.restore()
  }
  g.restore();g.restore()
}
function charge(g,t,x,y,range,a,c,seed=0){
  if(a<=0)return
  fade(g,a,'lighter')
  for(let i=0;i<78;i++){
    const u=frac(hash(i+seed)+t*(.45+.8*hash(i*7+198))),r=(1-u)**1.6*range
    const ang=i*2.399+hash(i*88)+t*.6+1.1*u
    const b=sin(PI*u),s=1.5+3.5*hash(i*5+19)
    const px=x+cos(ang)*r,py=y+sin(ang)*r*.82
    glow(g,px,py,s*2,s,c,b,ang)
    line(g,px,py,px+cos(ang-.4)*(s+8)*b,py+sin(ang-.4)*(s+8)*b,1.1,'#fffdeec4')
  }
  g.restore()
}
// Moving radial leader and short tributaries. Seed changes only after each
// discharge, so lines don't jitter independently of the cut-in clock.
function bolt(g,x,y,angle,length,seed,width,hot,outer,branch=true){
  at(g,x,y,1,angle)
  let pts=[[0,0]],s=seed*61
  for(let i=1;i<14;i++){
    let u=i/13
    pts.push([length*(u+.09*(hash(s+i+15)-.5)),(hash(s+i)-.5)*length*.28*sqrt(u)+length*.08*sin(i*.7+s)])
  }
  if(branch)for(let i of [5,9]){
    let [px,py]=pts[i]
    bolt(g,px,py,(i===5?-.61:.87)+hash(s+200+i)*.42,length*(.22+.22*hash(s+i+34)),s+i,width*.4,hot,outer,false)
  }
  strip(g,pts,u=>width*(1-u)*4,outer+'38')
  strip(g,pts,u=>width*(1-u**1.2)*1.6,outer)
  strip(g,pts,u=>width*(1-u)*.79,hot)
  g.restore()
}
function stars(g,t,count=120){
  for(let i=0;i<count;i++){
    const x=hash(i*17+51)*1050-9+cos(t+i)*2,y=hash(i*97+4)*510
    const d=hash(i+21)**3*.85+.42,shine=.57+.39*sin(i+t*(2+hash(i)*3))
    fade(g,shine)
    oval(g,x,y,d,d,'#fffdf3')
    if(i%7===0)glow(g,x,y,d*6,d*6,'#a0cdff',.73)
    g.restore()
  }
}
// Multiple depths of foreshortened surface wavelets. Ripples moving toward
// the lens at different speeds keep highlights attached to the water.
function water(g,t,horizon,x,spread,top,base,light,sheen=1){
  if(horizon>=576)return
  fill(g,grad(g,0,horizon,0,576,top,base),0,horizon,1024,576-horizon)
  glow(g,x,horizon,spread*.96,53,light,.36*sheen)
  for(let i=0;i<37;i++){
    const u=frac(i/37+t*.017),z=u**1.9,dy=z*(576-horizon)
    const y=horizon+dy,w=spread*(.31+.68*z),d=.65+3*z
    for(let j=0;j<15;j++){
      const k=15*i+j,offset=2*hash(k+874)-1
      const px=x+offset*(32+w)*1.8+sin(t*3+i*8+j)*(.12*w)
      const len=(.04+.38*hash(k+42))*w*(.4+.6*z)
      const a=clamp((.33+.67*hash(k+66))*(1-abs(offset))**2*sheen*(.66+.33*sin(t*2+k*3)))
      if(a>.025){
        fade(g,a,'lighter')
        shape(g,[px-len,y,px-len*.13,y-d,px+len,y,px+.2*len,y+d*.73],light)
        g.restore()
      }
    }
    for(let j=0;j<8;j++){
      let x0=1100*hash(i*9+j+529)-40+16*sin(t+i),w0=(13+70*hash(i*9+j))*z+9
      shape(g,[x0-w0,y,x0,y-.92*d,x0+w0,y+.4*d,x0+w0*.35,y+.44*d],j%3?'#08091f50':'#adcaf32b')
    }
  }
}
function pulse(g,q,x,y,color,max=980){
  if(q<0||q>.6)return
  const v=1-(1-clamp(q/.6))**2
  at(g,x,y)
  fade(g,(1-v)**1.3,'lighter')
  arc(g,0,0,15+v*max,12+v*max*.73,-.127,0,TAU,33-25*v,color+'ac')
  arc(g,0,0,5+v*max*.81,5+v*max*.58,-.12,0,TAU,7,color)
  glow(g,0,0,max*.6,max*.5,color,.6)
  g.restore();g.restore()
}
module.exports={portrait,crop,colorize,curve,arc,strip,rayField,charge,bolt,stars,water,pulse}

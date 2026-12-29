// Shared optics for the four portrait films. The face, its lighting and
// the moving reflections are registered in the pixels of the original art.
const {W,H,TAU,mix,frac,hash,clamp,at,fade,fill,grad,glow,flare,oval,shape}=require('./stage.cjs')
const {sin,cos,PI}=Math

function camera(g,image,cx,cy,x,y,scale,theta=0){
  at(g,x,y,scale,theta)
  g.translate(-cx,-cy)
  g.drawImage(image,0,0)
}

// Keep the printed iris, pupil and linework. The highlight is a reflection,
// not another eye painted over them. The light source moves across the cornea.
function reflection(g,x,y,r,t,c,a,angle=0){
  if(a<=0)return
  at(g,x,y,r,angle)
  const u=-.32+.17*sin(t*3),v=-.25+.06*cos(t*4.2)
  glow(g,0,0,3.7,2.5,c,.34*a)
  glow(g,.03,.28,1.1,.78,c,.84*a)
  glow(g,u,v,.47,.39,'#ffe6ab',a)
  fade(g,clamp(a*1.8))
  oval(g,u,v,.132,.109,'#fffbea')
  oval(g,.53,.18,.048,.054,'#ffefc6')
  g.restore()
  g.restore()
  flare(g,x-r*.3,y-r*.24,r*7.3,c,Math.max(0,a-.37)*.78,angle)
}

function titleShade(g,x,y,w,h,c='#090418',a=.94){
  glow(g,x,y,w,h,c,a,0,'source-over')
  glow(g,x,y,w*.79,h*.58,c,a*.88,0,'source-over')
}

// Two focus distances of dust in an updraft. Each mote owns its lifetime,
// drift and spin so an impact can accelerate the current without a cut.
function flecks(g,t,seed,n,c,amount,wind=0,hot=false){
  if(amount<.005)return
  for(let i=0;i<n;i++){
    const j=i*37+seed,near=hash(j+10)**4
    const age=frac(hash(j+26)+t*(.075+.26*near+.06*hash(j-5)))
    const x=(W+200)*hash(j+16)-100+wind*(age-.5)+sin(t*1.72+i+age*4)*(13+near*36)
    const y=H+65-(H+130)*age
    const size=(.48+near*3.1)*(.76+.23*sin(t*4+i))
    const a=amount*sin(age*PI)*(.41+hash(j+7)*.5)
    if(x<-32||x>W+32)continue
    at(g,x,y,size,cos(t*1.6+j)*.8+wind*.002)
    fade(g,a,'lighter')
    if(hot)shape(g,[-.59,0,.16,-4.9,.7,-.73,.18,.9],i%3?c:'#ffe8a5')
    else oval(g,0,0,.84,1,i%4?c:'#fff4cf')
    if(near>.26)glow(g,0,0,5.4,6.4,c,.45)
    g.restore();g.restore()
  }
}

function shade(g,top,bottom){
  fill(g,grad(g,0,0,0,H,top,[.32,'#06041100'],[.59,'#06041100'],bottom))
}
module.exports={camera,reflection,titleShade,flecks,shade}

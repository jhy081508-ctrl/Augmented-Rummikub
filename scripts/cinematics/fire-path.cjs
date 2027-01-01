// The blade starts on the painted guard, sweeps below the checkered hem
// and climbs on the far side. This is one stroke in the art's coordinates.
const {PI,sin,cos,max}=Math
const {mix,clamp,ease,bell,noise,hash,at,fade,grad,radial,shape,glow,canvas,ctx,fill}=require('./stage.cjs')
const {strip}=require('./plates.cjs')
const stops=[
  [-.22,392,123],[-.10,261,174],[0,149,245],[.12,79,335],
  [.23,116,435],[.36,287,507],[.5,537,514],[.64,768,475],
  [.78,900,382],[.90,918,240],[1.03,808,116],[1.17,603,45],
  [1.31,377,55],[1.43,217,138],[1.55,107,291]
]
function blade(q){
  q=clamp((q+.1)/1.53)*1.53-.1
  let i=1
  while(i<stops.length-3&&stops[i+1][0]<q)i++
  const a=stops[i-1],b=stops[i],c=stops[i+1],d=stops[i+2]
  const m=c[0]-b[0],v=(q-b[0])/m
  function hermite(f){
    const s=m*(c[f]-a[f])/(c[0]-a[0]),e=m*(d[f]-b[f])/(d[0]-b[0])
    return b[f]+v*(s+v*(3*(c[f]-b[f])-2*s-e+v*(2*(b[f]-c[f])+s+e)))
  }
  return [hermite(1),hermite(2)]
}
function frame(q){
  const [x,y]=blade(q),[dx,dy]=blade(q+.001)
  const l=max(.0001,Math.hypot(dx-x,dy-y))
  return [x,y,(dx-x)/l,(dy-y)/l]
}
function wick(g,t,q,hot,amp,i){
  const seed=hash(i+170),side=(i%3===1?1:-1)
  const start=frame(q),a=Math.atan2(start[3],start[2])
  const long=(29+102*seed)*amp
  const pts=[]
  for(let j=0;j<=32;j++){
    const v=j/32,wave=sin(9*v+1.6*i+t*13)
    const r=long*(v*.38+.29*sin(PI*v)+.121*wave*v)
    const [x,y,dx,dy]=frame(q-.00082*long*v**1.37+.011*sin(8*v+i+t*8)*v)
    pts.push([x-dy*r*side,y+dx*r*side-25*amp*v*v])
  }
  const width=u=>amp*(5+19*seed)*max(.00001,1-u)**.7*(.95+.36*cos(13*u+i+t*9))
  strip(g,pts,u=>width(u)*1.5,'#eb160470')
  strip(g,pts,width,'#ff4207')
  strip(g,pts,u=>width(u)*.51,'#ff7f0c')
  if(hot)strip(g,pts,u=>width(u)*.29*(1-u),'#ffeb62')
  const [x,y]=pts[32]
  glow(g,x,y,24,17,'#f72701',amp*.34,a)
}
// A short cylindrical rim of incandescent air around the path, with the
// outer red, narrow orange and irregular cream core separated by ink.
function drawFire(g,t){
  const a=ease(t,2.27,2.55)*(1-ease(t,2.93,3.25))
  if(!a)return
  const front=.036+1.29*ease(t,2.228,3.142)
  const tail=-.019+1.34*ease(t,2.639,3.344)
  if(front-tail<.012)return
  const heat=bell(t,2.203,2.747,3.31)
  const pts=[],core=[],w=[]
  for(let j=0;j<=139;j++){
    const u=j/139,q=mix(tail,front,u),[x,y,dx,dy]=frame(q)
    const value=noise(q*19+.7,t*6.1),n=sin(38*q-9*t)*.48+sin(93*q-11*t)*.12
    const shape=.52+value*.65+n*.28
    const swell=(14+heat*22)*shape*sin(PI*u)**.74*(1.32-.43*u)
    const lane=swell*(.21+.15*cos(u*17+t*6))
    pts.push([x,y]);w.push(swell)
    core.push([x-dy*lane,y+dx*lane])
  }
  const width=u=>w[Math.round(u*139)]
  fade(g,a)
  for(let j=0;j<pts.length;j+=6){
    const [x,y]=pts[j]
    glow(g,x,y,126,100,'#fc2903',.12+.21*heat)
  }
  for(let j=0;j<29;j++){
    const q=.028+1.26*(j+.8*hash(17+j))/29
    const amp=ease(front-q,0,.145)*(1-ease(tail-q,-.14,.01))
    if(amp>.012)wick(g,t,q,j%3!==0,amp,j)
  }
  strip(g,pts,u=>width(u)*1.18,'#f936074c')
  strip(g,pts,width,'#ff5208e9')
  strip(g,pts,u=>width(u)*(.72+.16*cos(u*41-9*t)),'#ff9710df')
  strip(g,core,u=>width(u)*(.38+.17*sin(u*39+t*14)),'#ffed64')
  strip(g,core,u=>width(u)*(.154+.089*cos(u*19-t*7)),'#fffbd0')
  // Partially detached filaments travel downwind of the brightest edge.
  for(let j=0;j<14;j++){
    const s=hash(j*13+90),d=(.6+.53*hash(j*39+4))*(j%2?-1:1)
    const stream=[]
    for(let k=0;k<41;k++){
      const u=k/40,q=mix(tail,front,clamp(s*.81+u*.19))
      const [x,y,dx,dy]=frame(q),distance=d*(9+width(s*.81+u*.19))*(1.2+.48*sin(q*49+j+t*9))
      stream.push([x-dy*distance,y+dx*distance])
    }
    strip(g,stream,u=>sin(PI*u)*(1.1+2.2*sin(6*u+t+j)**2),j%3?'#ff9324bf':'#ffe074e2')
  }
  for(let j=0;j<98;j++){
    const target=.074+hash(89+j*3)*1.212,age=front-target
    if(age<.012||age>.6)continue
    const v=age/.6,[wx,wy,dx,dy]=frame(target),curl=hash(j+811)<.56?-1:1
    const reach=21+(91+hash(j+622)*138)*v
    const x=wx+dx*v*(105+hash(j+201)*132)-dy*curl*reach
    const y=wy+dy*v*(107+hash(j+308)*150)+dx*curl*reach-113*v*v
    const k=sin(PI*v)**.6*(.41+hash(j+419)**4*1.07)
    at(g,x,y,k,Math.atan2(dy+dx*curl*.6,dx-dy*curl*.6)-v)
    shape(g,[-18,0,-5,-1.5,5,.1,-2,2.1],j%3?'#ff9c24':'#fff6b8')
    if(k>1.08)glow(g,-6,0,36,13,'#ff3d02',.58)
    g.restore()
  }
  const [x,y,dx,dy]=frame(front),ang=Math.atan2(dy,dx)
  glow(g,x,y,144,66,'#ff7810',.72,ang)
  glow(g,x,y,103,8,'#ffdb61',.84,ang)
  g.restore()
}
function fireLayer(){
  const layer=canvas(),p=ctx(layer)
  return function swordFire(g,t){
    if(t<=2.27||t>=3.25)return
    p.clearRect(0,0,1024,576)
    drawFire(p,t)
    // Fuse the head with the existing flame at the hilt. Fade at the
    // edges where the camera leaves the source rectangle.
    fade(p,1,'destination-in')
    fill(p,radial(p,146,233,206,'#00000000',[.31,'#0003'],[.66,'#000a'],'#000000'))
    fill(p,grad(p,0,0,0,576,'#0000',[.065,'#000'],[.94,'#000'],'#0000'))
    p.restore()
    fade(g,.80)
    g.filter='blur(1.1px)'
    g.drawImage(layer,0,0)
    g.restore()
    fade(g,.30,'lighter')
    g.filter='blur(8px)'
    g.drawImage(layer,0,0)
    g.restore()
  }
}
module.exports={fireLayer}

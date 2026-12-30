// Tanjiro. Follow the fire from the eyes to the illustrated guard, across
// the hem and back into the eye reflection as the stroke passes the lens.
const {W,H,TAU,clamp,mix,ramp,ease,out,hit,bell,hash,frac,at,fade,fill,solid,grad,radial,
  shape,line,glow,flare,edges,noise,nebula,atmosphere,legend}=require('./stage.cjs')
const {portrait,strip}=require('./plates.cjs')
const {camera,reflection,titleShade,flecks,shade}=require('./portrait.cjs')
const {sin,cos,PI}=Math
const impact=135/48

// The burning rim sheds tiny flakes up the left edge of the portrait.
function cinders(g,t,x,y,r,a){
  if(a<=0)return
  at(g,x,y,r/187,-.32)
  fade(g,a,'lighter')
  for(let i=0;i<26;i++){
    const k=hash(i+431),base=i*2.4+t*(.09+.12*k)
    const pts=[]
    for(let j=0;j<58;j++){
      const q=j/57,phase=base+q*(.23+1.27*k)
      const u=cos(phase),v=sin(phase)
      const flicker=noise(8+u*3.1+t*.23,v*3.37-t*.8)
      const radius=183+(hash(i*9)-.46)*17+flicker*(13+52*k)*q*q
      pts.push([radius*u,radius*v-38*q**4])
    }
    const w=.48+5.1*k**4
    strip(g,pts,u=>sin(PI*u)*w*(.39+.72*(1-u)),i%4?'#ea290354':'#ffbc466f')
    if(i%3===0)strip(g,pts,u=>sin(PI*u)*.79,'#ffdb7e9c')
  }
  glow(g,-148,-53,76,123,'#ff420b',.47,-.42)
  glow(g,154,76,87,112,'#f73608',.41,.36)
  g.restore();g.restore()
}
function reflectionInEye(g,t,x,y,r,strength){
  at(g,x,y,r,.34)
  g.save();g.beginPath();g.ellipse(0,0,.86,.64,0,0,TAU);g.clip()
  fade(g,strength*.68,'lighter')
  // Soft moving tongues of light underneath the original catchlight.
  for(let j=0;j<7;j++){
    const u=-.7+j*.224, v=.42+.135*sin(j*1.27+5*t)
    glow(g,u,v,.26,.28+.19*sin(4*t+j*1.65)**2,'#f84900',.85,.26*sin(t*3+j))
    glow(g,u,v+.1,.15,.17,'#ffad32',.49)
  }
  g.restore();g.restore();g.restore()
  reflection(g,x,y,r,t,'#ff4907',strength*.86,.42)
}

// Painted in portrait space. The trail stays pinned to the blade through
// the pullback and the edges curl independently of the hot core.
function swordFire(g,t){
  const a=ease(t,2.27,2.5)*(1-ease(t,impact+.045,impact+.31))
  if(!a)return
  const front=.025+ease(t,2.34,impact+.13),tail=ease(t,2.65,impact+.32)*.98
  const swell=bell(t,2.32,impact-.02,impact+.29)
  function point(q){
    const angle=-.31+q*3.49
    return [530-424*cos(angle)+17*sin(7*q),325+179*sin(angle)-100*q*q]
  }
  const [x,y]=point(front)
  glow(g,151,259,182,139,'#ff460c',a*.63)
  glow(g,500,358,78,26,'#ff9e27',a*.5,.8)
  fade(g,a*.88,'lighter')
  const pts=[]
  for(let i=0;i<=112;i++){
    const q=mix(tail,front,i/112),[px,py]=point(q)
    pts.push([px,py])
    if(i%6===0)glow(g,px,py,122,96,'#ff3906',.34*sin(PI*i/112))
  }
  const size=(u)=>(11+24*swell)*sin(PI*u)**.71*(.7+.5*u+.12*sin(u*27-t*11)+.17*noise(u*25,t*7))
  strip(g,pts,u=>size(u)*1.72,'#ff280428')
  strip(g,pts,u=>size(u)*1.19,'#d9250743')
  strip(g,pts,u=>size(u)*.87,'#ff590a63')
  strip(g,pts,u=>size(u)*.52,'#ffad14a9')
  strip(g,pts,u=>size(u)*.21,'#fff995de')
  // Each tongue grows once and peels off into sparks in the wake.
  for(let i=0;i<19;i++){
    const q=.04+.93*(i+hash(i*5))/19
    const strength=ease(front-q,0,.085)*(1-ease(tail-q,-.19,.01))
    if(!strength)continue
    const len=(.028+.071*hash(i*9+33))*strength
    const side=i%3===1?1:-1,flame=[]
    for(let j=0;j<=30;j++){
      const u=j/30,r=q-len*u,[px,py]=point(r),theta=-.31+r*3.49
      const lift=side*(16+len*690)*u*(.81+.2*sin(7*u+i+9*t))*strength
      flame.push([px-lift*cos(theta),py+lift*sin(theta)])
    }
    const w=(u)=>strength*(3+9*hash(i+14))*sin(PI*u)**.8*(1.28-u)
    strip(g,flame,w,'#ff591377')
    strip(g,flame,u=>w(u)*.45,'#ffcf41a7')
    const [fx,fy]=flame[30]
    glow(g,fx,fy,35,21,'#ff4714',strength*.47)
    glow(g,fx-9,fy-4,6,1.5,'#ffdf72',strength*.9,-.41+i*.74)
  }
  glow(g,x,y,173,133,'#ff4b03',.88)
  glow(g,x,y,52,57,'#ffe980',.74)
  g.restore()
}

async function build(restored){
  const image=restored?.portrait??await portrait('tanjiro'),cloud={map:nebula(94)}
  return function draw(g,t){
    const breath=bell(t,.07,1.12,2.21),focus=ease(t,1.24,2.29)
    const strike=hit(t,impact,7.2),release=out(t,impact,impact+.54),drift=ease(t,3.16,4.88)
    const flame=.41+.28*breath+.29*focus+.061*sin(8*t)+.042*sin(14.6*t)
    const drawBack=bell(t,2.09,2.75,3.17)
    const x=mix(619-92*focus+156*release+8*drift,418,drawBack)
    const y=mix(253+22*focus-36*release+5*drift-4*breath,260,drawBack)
    const zoom=mix(2.12+.17*breath+1.37*focus-1.55*release+.035*drift,1.15,drawBack)
    const tilt=mix(-.316-.072*focus+.054*release,-.034,drawBack)
    fill(g,'#12080e')
    camera(g,image,387,257,x,y,zoom,tilt)
    // Low, changing firelight across the nose and the edge of the earring.
    glow(g,333,286,100,130,'#ff4f0f',.26*flame,-.48)
    glow(g,501,365,35,50,'#ff841a',.14+.4*flame**3,-.48)
    fill(g,grad(g,280,119,397,338,'#1c0419a8','#3c00142d','#f9360005'),0,0,image.width,image.height)
    reflectionInEye(g,t,344,227,10,.24+flame*.6+strike*.52)
    reflectionInEye(g,t,430,291,15,.17+flame*.59+strike*.55)
    g.restore()
    const stop=.54-.30*focus+.32*release
    fade(g,1-.89*drawBack)
    fill(g,grad(g,0,0,1024*stop,0,'#080610',[.46,'#12050ff5'],[.78,'#21050cbe'],'#1b040b00'))
    g.restore()
    solid(g,'#0e0410',.34*(1-ease(t,0,1.29))+.21*bell(t,1.03,1.48,2.1))
    glow(g,109,551,436,421,'#f44507',.35+.1*sin(t*4))
    atmosphere(g,cloud,t,'#f54b17',.104+.056*breath,-.5,1.38)
    shade(g,'#12010eba','#0e0317ae')
    edges(g,569,270,.88)
    at(g,x,y,zoom,tilt)
    g.translate(-387,-257)
    swordFire(g,t)
    g.restore()
    cinders(g,t,241,299,158+23*release+8*drift,.24*(1-focus)+.87*release)
    flecks(g,t+.08*release,219,61,'#ff691d',.86,181,true)
    flare(g,507,269,533,'#ff4804',strike*.84,.12)
    solid(g,'#ffc157',strike*.58,'lighter')
    titleShade(g,240,308,298,166,'#130309',.87*release)
    legend(g,t-impact-.08,242,311,'홍련 검무','카마도 탄지로',65,'#e92c08','#ffcf73',false,.35)
  }
}
module.exports={build,ticks:234,impact,study:[.16,.75,1.18,1.52,1.9,2.35,2.69,2.81,2.88,3.06,3.25,3.52,3.8,4.11,4.4,4.66]}

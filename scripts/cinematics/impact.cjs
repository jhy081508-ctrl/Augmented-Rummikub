// Saitama. Hold on the eyes through the pause, then pull out to the
// original red glove for a single stroke before the seal comes back.
const {W,H,TAU,clamp,mix,ramp,ease,out,hit,bell,hash,frac,canvas,ctx,at,fade,fill,solid,
  grad,radial,path,shape,line,oval,glow,flare,edges,noise,legend}=require('./stage.cjs')
const {portrait,crop,strip,rayField}=require('./plates.cjs')
const {camera,titleShade,flecks,shade}=require('./portrait.cjs')
const {sin,cos,PI}=Math
const impact=187/48

// Paint individual bristles along one pressure-sensitive stroke. A few
// threads run dry at the outside of the seal, with a fine spray at the end.
function brush(){
  const c=canvas(560,560),p=ctx(c)
  at(p,280,280)
  for(let i=0;i<96;i++){
    const h=hash(i*5+83),offset=(h-.5)*49,pts=[]
    const base=-1.37+.16*hash(i+624)
    const span=6.03-.72*h+.29*hash(i*3+41)
    for(let k=0;k<=132;k++){
      const u=k/132,a=base+u*span,r=182+offset*(.84+.62*sin(PI*u*1.53))+
        4*sin(a*2)+3.8*noise(k*.14,1+i*.04)+2.4*hash(i*83+k)
      pts.push([r*cos(a),r*sin(a)])
    }
    const w=.44+hash(i*37+5)**2*4.2
    strip(p,pts,u=>w*(1-u**2)*(.55+.54*sin(PI*u*1.61)+.22*noise(i,u*21)),
      ['#c00917ab','#ff270e99','#72041393','#f3131288'][i%4])
  }
  for(let i=0;i<238;i++){
    const a=hash(i*8+46)*TAU,r=144+hash(i*4+73)**1.6*123
    const k=.5+hash(i+933)**7*3.6
    at(p,r*cos(a),r*sin(a),k,a+1.011)
    oval(p,0,0,.42+hash(i+5),.49,'#e72712a3')
    p.restore()
  }
  p.restore()
  return c
}
function inked(original){
  const c=canvas(original.width,original.height),g=ctx(c)
  g.drawImage(original,0,0)
  const photo=g.getImageData(0,0,c.width,c.height),p=photo.data
  for(let i=0;i<p.length;i+=4){
    const y=clamp((p[i]*.24+p[i+1]*.68+p[i+2]*.08-58)/188)
    p[i]=10+212*y;p[i+1]=9+216*y;p[i+2]=16+219*y
  }
  g.putImageData(photo,0,0)
  return c
}
function glare(g,x,y,side,a){
  at(g,x,y,side,0,1)
  const eye='M-41 -20 Q-5 -10 35 22 Q-12 29 -41 -20Z'
  g.save();g.clip(path(eye))
  glow(g,6,6,41,20,'#fff1cd',a*.32,.51)
  g.restore()
  glow(g,0,4,68,15,'#ff3117',a*.37,.42)
  flare(g,4,3,126,'#ff2913',a*.56,-.028*side)
  g.restore()
}

const glovePath=`M142 472 Q130 446 151 426 L182 389 Q191 377 201 389
  Q219 364 230 381 Q245 386 249 417 Q281 414 300 451 Q319 475 306 518
  Q291 550 231 537 L185 512 Q150 508 152 479Z`

function followThrough(g,im,glove,t){
  const enter=ease(t,impact-.431,impact-.26)
  const clear=1-ease(t,impact+.013,impact+.078)
  if(!enter||!clear)return
  const u=Math.pow(ramp(t,impact-.265,impact+.052),2.38)
  const recoil=bell(t,impact-.344,impact-.235,impact-.032)
  fade(g,ease(enter,0,.13))
  // Truck back to reveal the bent arm. Only the front plane receives
  // the rapid change of perspective, so the head doesn't grow with it.
  at(g,517-5*enter,274+15*enter,mix(2.76,1.065+.06*recoil+.23*u,enter),-.031+.058*u)
  g.translate(-655+143*enter,-424+81*enter)
  if(t<=impact+.013){
    g.drawImage(im,0,0)
    fill(g,grad(g,10,17,768,622,'#2105107b','#24132624','#09041591'),0,0,im.width,im.height)
    glow(g,637,421,281,101,'#fe7433',.23+.17*recoil)
  }
  const z=1+.15*recoil+6.8*u
  const x=222+39*(z-1),y=457-27*(z-1)
  const angle=-.128*u
  // Short, tapering exposure behind the knuckles. Keep the leading edge
  // sharp and leave the original ink strokes visible on the fingers.
  if(u>.01&&t<impact)for(let i=3;i>=1;i--){
    const trail=z*(1-.091*i)
    at(g,x+18*i,y+6*i,trail,angle)
    fade(g,.14*enter)
    g.drawImage(glove,-222,-457)
    g.restore();g.restore()
  }
  at(g,x,y,z,angle)
  g.globalAlpha*=clear
  g.drawImage(glove,-222,-457)
  glow(g,-41,-19,71,59,'#ff311a',.32+u*.68)
  g.restore()
  g.restore()
  rayField(g,t*.57,360,310,(.23+u*.69)*clear,'#fff3d9',729,86,121)
  edges(g,433,274,.84*clear)
  g.restore()
}

async function build(restored){
  const im=restored?.portrait??await portrait('saitama'),gray=inked(im),stamp=brush()
  const glove=crop(im,glovePath)
  return function draw(g,t){
    const lift=ease(t,.1,1.8),push=ease(t,1.89,2.85),still=ease(t,2.98,3.81)
    const beat=hit(t,impact,9),release=out(t,impact,impact+.46),fall=ease(t,4.34,5.25)
    const zoom=.994+.36*lift+1.33*push+.13*still-1.374*release+.05*fall
    const x=703-81*lift-105*push+207*release+5*fall
    const y=378-86*lift-18*push-55*release+6*fall
    const angle=-.054+.04*lift-.012*push+.022*release
    fill(g,'#0b0a10')
    camera(g,gray,655,424,x,y,zoom,angle)
    fade(g,.09+.14*lift+.76*release)
    g.drawImage(im,0,0)
    g.restore()
    const light=.09*lift+.12*push+.2*still-.24*release+.56*beat
    glare(g,575,410,1,light)
    glare(g,733,431,-1,light)
    g.restore()
    const lineY=y+119*(1-lift)-36*lift-99*release
    fade(g,.85-.53*release)
    fill(g,grad(g,0,lineY-76,7,lineY+47,'#0b0c1693','#140d19a5','#0c0a1200'))
    g.restore()
    const start=367-363*push+310*release
    fill(g,grad(g,start-66,0,start+264,0,'#07070b',[.25,'#0c0a11f9'],[.55,'#070610b0'],[.85,'#0905111f'],'#09051100'))
    const saturation=.18+.42*lift+.39*release
    glow(g,124,379,358,356,'#940a11',saturation*.53)
    glow(g,944,248,218,343,'#f13116',.09+.23*release)
    shade(g,'#07071281','#070611ba')
    edges(g,554,268,.94)
    const amount=(.31+.28*lift)*(1-ease(push,0,.4))+release
    if(amount>.001){
      at(g,248-68*push+68*release+4*fall,310,1.12-.14*release+.035*fall,-.17+.085*t)
      fade(g,amount)
      g.drawImage(stamp,-280,-280)
      g.restore();g.restore()
    }
    flecks(g,t+.13*release,711,46,'#ff4721',.65,221)
    followThrough(g,im,glove,t)
    solid(g,'#f15321',beat*.38,'lighter')
    flare(g,477,261,808,'#ff2b15',beat,-.048)
    titleShade(g,251,315,253,147,'#130207',release*.87)
    legend(g,t-impact-.023,255,318,'진심 펀치','사이타마',68,'#c21619','#ffb68d',false,.32)
  }
}
module.exports={build,ticks:252,impact,study:[.17,.53,.94,1.24,1.73,2.12,2.46,2.89,3.2,3.74,3.9,4.02,4.24,4.53,4.9,5.04]}

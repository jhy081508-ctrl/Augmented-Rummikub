// The only figure is the provided painting. Pull from the glowing iris to
// the guard, follow the blade against the camera roll and let the last live
// ember pass over the lettering as the character settles into shadow.
const {TAU,mix,ease,out,hit,bell,hash,canvas,ctx,at,fade,fill,solid,
  grad,path,shape,glow,flare,edges,noise,nebula,atmosphere,legend}=require('./stage.cjs')
const {portrait,crop,strip}=require('./plates.cjs')
const {reflection,titleShade,flecks,shade}=require('./portrait.cjs')
const {fireLayer}=require('./fire-path.cjs')
const {sin,cos,PI}=Math
const impact=135/48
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

// A single pivot on the earring. A patch from the adjacent fold is visible
// only when the original paper charm swings away from the checked fabric.
function rig(im){
  const shape='M480 350 L504 344 L538 383 L510 395 L482 364Z'
  const paper=crop(im,shape),base=canvas(im.width,im.height),p=ctx(base)
  p.drawImage(im,0,0)
  p.save()
  p.clip(path(shape))
  p.drawImage(im,460,349,22,30,476,340,75,62)
  p.restore()
  return {base,paper}
}
function breathing(g,art,t,smoke,warm,turn){
  g.drawImage(art.base,0,0)
  const lag=t-2.51
  const swing=turn*.046+sin(t*4-.8)*.04*smoke-(lag<0?0:.149*sin(lag*12.8)*Math.exp(-lag*2.9))
  at(g,488,348,1,swing)
  g.drawImage(art.paper,-488,-348)
  glow(g,15,18,34,53,'#ff9e31',.13+.29*warm*warm,-.57)
  g.restore()
  // Reflected tongues already in the supplied irises. Light traverses
  // the near cheek a fraction of a beat after it leaves the guard.
  fill(g,grad(g,245,95,390,352,'#1905137c','#3506152b','#f5360004'))
  glow(g,323,280,105,131,'#f9580c',.22*warm,-.41)
  glow(g,175,282,146,110,'#ff5503',.27*warm+.07*sin(t*9))
  const shade=.44-.25*warm+.1*smoke
  fade(g,shade)
  fill(g,grad(g,462,133+smoke*53,495,304+smoke*54,'#110414','#1c0318c2','#0b091100'))
  g.restore()
  reflectionInEye(g,t,344,227,10,.18+.61*warm)
  reflectionInEye(g,t,430,291,15,.15+.76*warm)
}
function afterglow(g,t){
  const q=t-impact
  if(q<.09)return
  const progress=out(q,.11,.88)
  const a=bell(q,.08,.39,1.04)
  if(a<=.002)return
  // The final curl falls behind the skill name. Carry the tapered stroke
  // from the right edge over the top, turning under the type in the left third.
  const samples=[],edge=[]
  for(let i=0;i<=118;i++){
    const u=i/118,v=progress*u,angle=-1.19-4.31*v
    const r=219+97*(1-v)**3+13*sin(v*8+t*1.3)+4*noise(v*38,t*2)
    const x=239+cos(angle)*r*1.25+461*(1-v)**6,y=289+sin(angle)*r*.91
    samples.push([x,y])
    edge.push([x+cos(angle)*6,y+sin(angle)*4])
    if(i%7===0)glow(g,x,y,73,52,'#f72c06',.31*a)
    if(i%2===1&&i>25){
      const d=(hash(173+i)-.4)*(36+128*(1-a)),sz=a*(.55+2.3*hash(561+i))
      glow(g,x+d*cos(angle),y+d*sin(angle)-q*20,sz*4.1,sz,'#ff913a',a*.86,angle+1.57)
    }
  }
  const w=u=>Math.pow(sin(PI*u),.65)*(1.2+7.6*noise(t*4.1,u*32))*ease(u,.18,.83)
  fade(g,.81*a,'lighter')
  strip(g,samples,w,'#fe3609a6')
  strip(g,samples,u=>w(u)*.33,'#ff9318')
  strip(g,edge,u=>w(u)*.13,'#ffb634')
  const [x,y]=samples[118];glow(g,x,y,61,31,'#ffa214',.58,.21)
  g.restore()
}
function flyAsh(g,t,x,y,amp){
  if(amp<.003)return
  for(let i=0;i<51;i++){
    const j=i*37+79,depth=hash(j+321),a=hash(j+48)*TAU
    const life=(t-2.42-.38*hash(j+32))/(.42+1.25*hash(j))
    if(life<=0||life>=1)continue
    const r=72+(364+281*depth)*out(life,0,1.27)
    const px=x+cos(a-.40*life)*r*1.35,py=y+sin(a-.4*life)*r-155*life*life
    const visible=sin(PI*life)**.73*amp
    const s=.39+1.17*depth**3
    at(g,px,py,s,a+1.3*life)
    fade(g,visible)
    shape(g,[-13,0,-4,-1.6,6,.05,-6,2],i%2===0?'#ff6728':'#fac56d')
    if(depth>.6)glow(g,-3,0,52,19,'#fd4a0b',.43)
    g.restore();g.restore()
  }
}
async function build(restored){
  const image=restored?.portrait??await portrait('tanjiro'),cloud={map:nebula(94)}
  const art=rig(image),swordFire=fireLayer()
  return function draw(g,t){
    const breath=bell(t,.04,1.07,2.01),focus=ease(t,.90,2.09)
    const pause=bell(t,1.06,1.52,1.98),strike=hit(t,impact,9.7)
    const release=out(t,impact+.028,impact+.69),still=ease(t,3.26,4.875)
    const heat=.27+.37*breath+.38*focus+.044*sin(8*t)+.032*sin(14.6*t)+.28*strike
    const draw=bell(t,2.10,2.688,3.485)
    const turn=bell(t,2.45,2.94,3.87)
    const x=mix(627-126*focus+183*release-14*still,403,draw)
    const y=mix(239+21*focus-42*release+11*still-6*breath,270,draw)
    const zoom=mix(1.96+.178*breath+1.64*focus-1.591*release+.046*still,1.11,draw)
    const angle=mix(-.21-.269*focus+.16*release,-.012,draw)+.086*turn
    const anchorX=388+37*focus*(1-draw)*(1-release)
    const anchorY=256+29*focus*(1-draw)*(1-release)
    fill(g,'#0c050c')
    at(g,x,y,zoom,angle);g.translate(-anchorX,-anchorY)
    breathing(g,art,t,breath,heat,turn)
    g.restore()
    const stop=.513-.245*focus+.267*release
    fade(g,1-.97*draw)
    fill(g,grad(g,0,0,1024*stop,0,'#090711',[.41,'#100510f2'],[.74,'#1a040bbd'],'#16040c00'))
    g.restore()
    solid(g,'#100410',.34*(1-ease(t,0,1.2))+.214*pause)
    glow(g,92,545,487,327,'#eb3a04',.28+.12*sin(t*4.1)+.105*still)
    atmosphere(g,cloud,t,'#f4400a',.112+.027*breath,-.51,1.31)
    shade(g,'#100212ae','#0b0415a2')
    edges(g,580,262,.84)
    at(g,x,y,zoom,angle);g.translate(-anchorX,-anchorY)
    swordFire(g,t)
    g.restore()
    afterglow(g,t)
    flyAsh(g,t,506,318,1)
    flecks(g,t+.16*release,219,54,'#ff7218',.74-.41*pause,181,true)
    if(t<2.3){
      const surge=bell(t,1.59,2.06,2.296)
      const ex=x+(430-anchorX)*zoom*cos(angle)-(291-anchorY)*zoom*sin(angle)
      const ey=y+(430-anchorX)*zoom*sin(angle)+(291-anchorY)*zoom*cos(angle)
      flare(g,ex,ey,268,'#ff6407',.57*surge,-.13)
    }
    solid(g,'#ffb348',strike*.29,'lighter')
    titleShade(g,240,305,294,157,'#140407',.85*release)
    legend(g,t-impact-.24,242,306,'홍련 검무','카마도 탄지로',65,'#ca2a09','#ffcf73',false,.35)
  }
}
module.exports={build,ticks:234,impact,study:[.16,.75,1.18,1.52,1.9,2.35,2.69,2.81,2.88,3.06,3.25,3.52,3.8,4.11,4.4,4.66]}

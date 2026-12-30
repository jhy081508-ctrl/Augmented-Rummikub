// Naruto. Hold the original brow and cheek markings still. The eyelid opens
// on the voice cue and the light of the mantle catches the pupils.
const {canvas,ctx,W,H,TAU,clamp,mix,ease,out,hit,bell,hash,frac,at,fade,fill,solid,grad,radial,
  path,shape,line,oval,glow,flare,edges,noise,nebula,atmosphere,legend}=require('./stage.cjs')
const {portrait,crop,curve,strip}=require('./plates.cjs')
const {camera,reflection,titleShade,flecks,shade}=require('./portrait.cjs')
const {sin,cos,PI}=Math
const impact=88/48

function eyelidPad(){
  const c=canvas(130,90),p=ctx(c)
  p.translate(65,44)
  p.filter='blur(3px)'
  for(let i=0;i<3;i++)
    shape(p,'M-40 -19 Q-28 -26 -6 -23 Q19 -20 31 7 Q30 23 7 23 Q-17 25 -32 11 Q-39 -1 -40 -19Z','#fbf6e3')
  return c
}
const pad=eyelidPad()
function eyelid(g,image,side,t,open,power){
  const x=side===-1?456:590,y=278
  if(open<.999){
    at(g,x,y,-side,0,1)
    // Cover the original iris only while the lid is in front of it.
    fade(g,1-ease(open,.72,1))
    g.drawImage(pad,-65,-44)
    glow(g,-2,1,36,17,'#e6a647',.23*(1-open),-.03,'source-over')
    const upper='M-35 '+(5-21*open)+' Q-3 '+(26-50*open)+' 25 '+(7-5*open)
    if(open>.01){
      g.save();g.clip(path(upper+' Q-9 28 -35 '+(5-21*open)+' Z'))
      g.scale(-side,1);g.drawImage(image,-x,-y)
      g.restore()
    }
    shape(g,upper+' Q-1 '+(32-50*open)+' -38 '+(2-22*open)+'Z','#271615')
    shape(g,'M-29 '+(1-20*open)+' Q-8 '+(14-40*open)+' 17 '+(4-7*open)+' Q-8 '+(16-40*open)+' -29 '+(1-20*open)+'Z','#c48b45')
    curve(g,'M-24 -19 Q-4 -16 16 -4',.94,'#c090475e')
    g.restore();g.restore()
  }
  if(open>.55){
    const a=power*ease(open,.55,.99)
    glow(g,x,y,58,26,'#ff7303',a*.41)
    reflection(g,x,y,14,t,'#ff8305',a,-.015)
    // Preserve the narrow dark pupil through the bright orange reflection.
    fade(g,clamp(a*.81))
    oval(g,x,y,1.55,8.7,'#361415')
    oval(g,x-3.7,y-4.3,1.2,1.55,'#fffde8')
    g.restore()
  }
}

// Flowing tails of light travel up the two edges without crossing the eyes.
function mantle(g,t,side,a){
  if(a<.01)return
  at(g,512,0,side,0,1)
  for(let i=0;i<6;i++){
    const q=(side+1)*1.81+i*4.7
    const k=hash(i+side*16+37),pts=[]
    for(let v=0;v<=58;v++){
      const f=v/58,y=687-840*f,d=f*6.2-t*2.13+q
      const x=342+100*k+82*sin(q+f*3.82)+33*sin(d)+11*sin(d*2.53+t*.9)+30*sin(9*f+t*.25)
      pts.push([x,y])
    }
    const width=u=>(7+29*k*k)*sin(PI*u)*(.58+.32*sin(t*2.4-q+u*9))
    fade(g,a*(.4+.53*k),'lighter')
    strip(g,pts,u=>width(u)*2.1,'#ff550537')
    strip(g,pts,u=>width(u)*1.3,'#ff800e84')
    strip(g,pts,u=>width(u)*.61,'#fff5c1ce')
    g.restore()
  }
  g.restore()
}
// Cut the two afterimages from the same cel, without the painted sky.
// A soft foreground matte keeps the main face and the lettering readable
// while the second and third figures peel away in opposite directions.
function clonePlate(image){
  const plate=crop(image,`M347 0 L399 71 448 102 410 0 516 0 508 57 555 0
    673 0 637 52 762 14 Q705 44 671 120 L742 73 653 147 Q699 155 748 130
    Q704 172 666 183 L660 236 Q691 268 653 324 L673 370 646 352 640 410
    L618 388 626 436 649 452 780 566 857 658 182 658 261 527 391 457
    422 429 410 393 393 419 390 358 375 383 385 328 Q355 304 363 236
    L371 229 365 163 316 116 382 136 Q324 66 347 0Z`)
  const p=ctx(plate)
  p.globalCompositeOperation='source-atop'
  fill(p,grad(p,0,90,0,536,'#ff92094f','#d1400834','#630f27a7'),0,0,plate.width,plate.height)
  p.globalCompositeOperation='destination-in'
  fill(p,grad(p,0,322,0,557,'#fff','#ffffff00'),0,0,plate.width,plate.height)
  return plate
}
function shadowClones(image){
  const plate=clonePlate(image),layer=canvas(),p=ctx(layer)
  const mask=grad(p,0,0,W,0,'#fff',[.218,'#fff'],[.31,'#ffffff00'],[.69,'#ffffff00'],[.782,'#fff'],'#fff')
  return (g,t)=>{
    if(t<impact+.085||t>impact+1.61)return
    p.clearRect(0,0,W,H)
    for(const side of [-1,1]){
      const q=t-impact-(side<0?.086:.186),launch=out(q,0,.58),exit=ease(q,.76,1.42)
      const strength=ease(q,0,.25)*(1-exit)
      if(!strength)continue
      const x=512+side*(128+258*launch+89*exit+14*sin(q*4.8))
      const y=173+57*launch-39*exit+7*sin(5*q+side)
      const scale=1.26-.32*launch+.084*exit
      const angle=side*(.037+.11*launch+.079*exit)
      glow(p,x,y,221,285,'#ff6505',strength*.7)
      fade(p,strength*.85)
      at(p,x,y,scale,angle)
      p.translate(-523,-278)
      p.drawImage(plate,0,0)
      for(const ox of [456,590])reflection(p,ox,278,14,q,'#ff7514',.73,-.045)
      p.restore();p.restore()
      flare(p,x,y,196,'#ffac14',.56*bell(q,.05,.32,.62),angle)
    }
    fade(p,1,'destination-in')
    fill(p,mask)
    p.restore()
    g.drawImage(layer,0,0)
  }
}
async function build(restored){
  const image=restored?.portrait??await portrait('naruto')
  const clones=shadowClones(image)
  return function draw(g,t){
    const gather=ease(t,.31,1.42),open=1-ease(t,.86,1.17)+ease(t,1.61,1.823)
    const shock=hit(t,impact,7.6),back=out(t,impact+.045,impact+.85),hold=ease(t,2.42,4.5)
    const tilt=-.014*(1-gather)
    const zoom=1.59+1.54*gather-1.82*back+.086*hold
    const y=270-15*ease(t,0,.58)+26*gather-90*back+5*hold
    const energy=.24+.35*ease(t,0,.8)+.38*ease(t,1.53,1.89)+.14*sin(t*5)+shock*.52
    fill(g,'#2a0c19')
    camera(g,image,523,278,512+5*sin(t*.84),y,zoom,tilt)
    for(const side of [-1,1])eyelid(g,image,side,t,open,energy)
    glow(g,517,202,80,27,'#ffaf1d',.13+.43*shock)
    g.restore()
    // A band of shadow over the forehead parts just as the eyes open.
    const dark=bell(t,.4,1.38,1.84)
    const edge=170+130*dark-102*back
    fade(g,.48+.44*dark-.28*back)
    fill(g,grad(g,0,edge-149,0,edge+126,'#190c24ef','#361027ab','#6b1b1300'))
    g.restore()
    solid(g,'#20071e',.23*(1-back)+.22*dark)
    mantle(g,t,-1,.18*(1-gather)+back*.43)
    mantle(g,t,1,.22*(1-gather)+back*.48)
    clones(g,t)
    const charge=ease(t,1.65,1.99)
    glow(g,518,449,422,159,'#ff7800',.16*charge)
    shade(g,'#420b247c','#14091ac2')
    edges(g,512,259,.85)
    flecks(g,t+.1*back,226,62,'#ffbb4a',.51+.31*charge,-85,true)
    if(back>.02){
      fade(g,back)
      fill(g,grad(g,0,341,0,H,'#12061c00',[.47,'#18091c97'],'#0d081ddd'),0,341,W,H-341)
      titleShade(g,512,483,418,118,'#100917',.91)
      g.restore()
    }
    // A single warm catchlight runs from the headband down to eye level.
    const sweep=bell(t,1.57,1.83,2.22)
    flare(g,512,240+28*sweep,677,'#ff9b21',sweep*.66)
    solid(g,'#ffe4ac',shock*.59,'lighter')
    legend(g,t-impact-.28,512,482,'나선수리검','우즈마키 나루토',68,'#ff7919','#ffd392')
  }
}
module.exports={build,ticks:216,impact,study:[.13,.56,.93,1.14,1.37,1.51,1.68,1.81,1.91,2.05,2.19,2.42,2.72,3.11,3.78,4.2]}

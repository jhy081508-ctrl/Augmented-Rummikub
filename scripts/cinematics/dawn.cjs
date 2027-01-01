// Nika. The drawing, its cast shadow, the water and the free ends of the
// vapour have separate clocks. The sun passes behind him on the last syllable.
const {W,H,clamp,ease,out,hit,bell,canvas,ctx,at,fade,fill,solid,
  grad,path,glow,flare,edges,legend}=require('./stage.cjs')
const {portrait,crop,strip}=require('./plates.cjs')
const {titleShade,flecks,shade}=require('./portrait.cjs')
const {daylight}=require('./daybreak.cjs')
const {sin,cos,PI}=Math
const impact=203/48
const beats=[.49,.71,.95,1.13,2.12,2.43,2.76,3.06,3.31,3.64,3.93,impact]
function accents(t){
  return Math.max(...beats.map((at,i)=>bell(t,at-.105,at+.012,at+.192)*([.78,.53,1,.62][i%4])))
}
const head=`M0 -10 H1024 V-6 H778 Q797 8 813 3 Q812 63 855 91
  Q880 121 852 189 Q873 211 854 247 Q808 293 832 335
  L884 356 Q890 369 855 384 Q834 395 835 425 Q832 481 774 478
  Q794 517 772 534 Q747 576 664 519 L646 511
  Q599 557 520 566 Q394 581 345 505 Q333 485 325 455
  Q287 453 248 437 Q208 423 220 385 Q250 313 218 295
  Q181 259 198 226 Q209 192 276 158
  Q284 137 316 120 Q308 75 332 34 L358 14 L345 -2Z`
const chest='M-10 790 Q83 604 227 615 Q372 634 400 602 Q419 592 418 556 L422 490 L561 482 L595 577 Q610 636 668 605 Q855 551 1000 790Z'
// Split at the hinge just in front of the ear. Preserve the upper teeth
// on a separate exposure as the lower jaw foreshortens in perspective.
const teeth='M327 402 Q454 312 627 401 L619 432 Q597 469 581 444 C571 375 388 380 388 425 Q351 461 327 402Z'
function laughingCel(im){
  const top=crop(im,head),g=ctx(top),body=crop(im,chest),p=ctx(body)
  // Carry the ear and the loose curls below it with the jaw. Overlap
  // one row at the hinge so subpixel camera motion can't open a seam.
  const jaw=crop(top,'M0 396 H1024 V600 H0Z')
  g.clearRect(0,398,1024,210)
  p.clip(path(chest))
  p.drawImage(im,426,574,154,19,402,476,205,115)
  return {head:top,chest:body,jaw,teeth:crop(im,teeth),tongue:tongue(im)}
}
// Only this small interior patch moves. Fade its edges to transparent before
// lifting it, so the teeth and mouth outline never double up.
function tongue(im){
  const c=canvas(210,75),p=ctx(c)
  p.drawImage(im,-366,-413)
  p.globalCompositeOperation='destination-in'
  fill(p,grad(p,0,0,0,75,'#00000000',[.25,'#000000'],[.7,'#000000'],'#00000000'),0,0,210,75)
  fill(p,grad(p,0,0,210,0,'#00000000',[.23,'#000000'],[.77,'#000000'],'#00000000'),0,0,210,75)
  return c
}
// The continuous taper, underside and rim all use the same local tangent.
// Vapour rolls up over the shoulder and slips behind the moving curls.
function ribbon(g,t,x,y,z,dir,rot,phase,front,day){
  const pts=[],wobble=cos(t*1.1+phase)
  const bends=1.05+.12*wobble,rotor=PI*.74+.4*wobble
  for(let i=0;i<=96;i++){
    const u=i/96
    const a=-rotor-u*PI*2*bends,r=1+u*u*69
    pts.push([cos(a)*r,sin(a)*r])
  }
  const [sx,sy]=pts[96],[ex,ey]=pts[95]
  for(let i=1;i<=84;i++){
    const u=i/84,v=1-u
    pts.push([v**3*sx+3*v*v*u*(sx+12*(sx-ex))+3*u*u*v*(-80+17*wobble)+u**3*52,
      v**3*sy+3*v*v*u*(sy+12*(sy-ey))+3*u*u*v*194+u**3*376])
  }
  const wide=u=>(.6+13*sin(PI*u)+14*u)*(1+.29*sin(u*15+phase+t)+.17*sin(u*33-2*t+phase))
  at(g,x,y+11*wobble,z*dir,rot+.07*sin(t*1.4+phase),z)
  fade(g,front?.694:.48)
  const ink=grad(g,-36,-89,2,274,'#fffdf5',day?'#fff5d4e1':'#f1ebfbd4','#e0cdf200')
  glow(g,0,0,96,112,day?'#fff7df':'#eee5ff',.26)
  strip(g,pts,u=>wide(u)*1.25,grad(g,0,-41,0,323,day?'#ecb49c61':'#9082ac64','#aa99c63f','#a79cb700'))
  strip(g,pts,u=>wide(u),ink)
  strip(g,pts.map(([px,py],j)=>[px+3*sin(j*.079+t),py-8]),u=>wide(u)*.88,
    grad(g,0,-55,0,253,'#fffefd','#fbf3fe3a','#f7f3fa00'))
  strip(g,pts.map(([px,py],j)=>[px-4+4*sin(j*.07+t),py-6]),u=>wide(u)*.33,
    grad(g,0,-45,0,253,'#fffefd95','#fbf3fe3d','#f7f3fa00'))
  g.restore();g.restore()
}
function laugh(g,t,m,x,y,z,angle,beat,day,pause){
  const voice=bell(t,1.95,2.68,2.98)+bell(t,2.965,3.47,4.13)+bell(t,4.07,4.35,4.98)
  const echo=accents(t-.093),rock=sin(t*7.12-.54)*(1-.83*pause)
  const inhale=bell(t,1.21,1.78,2.24)
  // Chest and shoulder settle after the neck. Extend the neck inside
  // the existing silhouette so none of the sky shows under the ear.
  at(g,x,y,z,angle);g.translate(-483,-333)
  at(g,492,564-14*echo-9*inhale+4*rock,1,.024*rock-.027*echo)
  g.drawImage(m.chest,-492,-564)
  g.restore()
  const tilt=.046*sin(t*5.94-.41)-.019*beat+.044*pause
  at(g,479+4*rock,534-16*beat-5*rock-9*voice+9*inhale,1,tilt)
  g.translate(-479,-540)
  g.drawImage(m.head,0,0)
  // The hinge is directly below the upper row of teeth. The jaw closes
  // on the short rests at 1.7s, 2.9s and immediately before daybreak.
  const rest=bell(t,.92,1.17,1.35)+bell(t,2.72,2.928,3.065)+bell(t,3.88,4.057,4.198)
  const close=clamp((22+23*pause+12*rest-14*beat-9*voice+2*rock)/177)
  at(g,0,397,1,0,1-close)
  g.translate(0,-397)
  g.drawImage(m.jaw,0,0)
  g.save()
  g.clip(path('M330 404 Q440 320 625 400 Q589 542 478 543 Q343 539 330 404Z'))
  g.drawImage(m.tongue,366,412-7*echo-1.8*rock)
  g.restore();g.restore()
  g.drawImage(m.teeth,0,0)
  glow(g,332,320,83,71,'#ff8a31',day*.24+.09*beat)
  glow(g,415+93*(.5+.5*cos(t*2.2)),373,71,11,'#fffbe2',.32+.17*beat)
  g.restore();g.restore()
}
async function build(restored){
  const im=restored?.portrait??await portrait('luffy'),m=laughingCel(im)
  const sky=daylight(),actor=canvas(),a=ctx(actor)
  a.imageSmoothingQuality='high'
  return function draw(g,t){
    const beat=accents(t),echo=accents(t-.118),pause=bell(t,1.13,1.75,2.13)
    const lean=ease(t,.18,1.19),close=ease(t,1.76,3.12)
    const day=ease(t,3.33,4.37),backlight=bell(t,3.49,4.05,4.395)
    const free=out(t,impact,impact+.51),flash=hit(t,impact,7.75),settle=ease(t,4.60,5.50)
    const focus=close-free,breath=sin(t*2.38+.3)
    const x=729-36*lean-158*focus+42*free+8*breath
    const y=227+7*sin(t*4.1)-4*beat-21*focus+13*pause-25*free+7*settle
    const zoom=1.036+.043*lean+.364*focus+.006*beat+.034*settle-.27*backlight
    const theta=-.048+.045*sin(t*2.71)+.036*focus-.039*echo
    const sx=224-15*lean-56*focus+76*free+270*backlight
    const sy=251-25*lean-58*free+33*backlight
    const r=104+8*lean+113*backlight+18*day
    sky(g,t,sx,sy,r,day,beat,pause,backlight,free)
    glow(g,sx,sy,r*1.55,r*1.55,'#ffe183',.62*backlight)
    ribbon(g,t,437-144*focus,237,-.69,-1,-.24,1.31,false,day>.6)
    ribbon(g,t,981+33*sin(t),125,.82,1,.35,2.4,false,day>.6)
    a.clearRect(0,0,W,H)
    laugh(a,t,m,x,y,zoom,theta,beat,day,pause)
    a.save()
    a.globalCompositeOperation='source-atop'
    // Local bounce from the sky. Hold a single, clean rim before the
    // skin and clouds regain their original colours with the last beat.
    solid(a,'#211449',(.22+.18*(1-lean))*(1-day)+.02)
    fill(a,grad(a,x-300,y-124,x+343,y+168,day>.64?'#ffb65f22':'#974cc720','#3e165100','#3312403a'))
    solid(a,'#150f2e',backlight**2*.92)
    a.restore()
    if(backlight>.01){
      g.save()
      g.shadowColor='#fff4b4'
      g.shadowBlur=9+19*backlight
      g.shadowOffsetX=-6*backlight
      fade(g,backlight)
      g.drawImage(actor,0,0)
      g.restore();g.restore()
    }
    g.drawImage(actor,0,0)
    glow(g,x-289*zoom,139,163,268,day>.6?'#ffc085':'#afa1ff',.24+.33*day+.14*beat)
    if(backlight>.01)flare(g,x-198*zoom,292-67*backlight,513,'#ffae3f',.62*backlight,-.13)
    ribbon(g,t,506-306*focus+9*echo,499+22*pause-25*echo,1.06,-1,.94,.31,true,day>.6)
    ribbon(g,t,1043+32*cos(t*1.64),440-22*echo,1.18,1,-.61,2.42,true,day>.6)
    flecks(g,t+.151*free,615,49,'#ffdf8e',.61+.27*free,-105)
    edges(g,531,272,.73)
    shade(g,'#120b3161','#100929a4')
    if(t<1.91){
      fade(g,1-ease(t,1.38,1.85))
      titleShade(g,224,389,272,96,'#140b2a',.91)
      legend(g,t-.248,227,393,'해방의 북소리','',41,'#a37ae3','#ffefbb',true,.34)
      g.restore()
    }
    solid(g,'#ffedb8',flash*.75)
    flare(g,272,194,539,'#ffcb52',flash*.77,-.11)
    titleShade(g,246,393,361,160,'#190723',.965*free)
    legend(g,t-impact-.059,248,395,'태양의 신 니카','몽키 D. 루피',54,'#9c558e','#ffda84',false,.34)
  }
}
module.exports={build,ticks:264,impact,study:[.18,.60,.86,1.056,1.29,1.71,2.11,2.36,2.71,3.01,3.21,3.75,4.13,4.32,4.78,5.17]}

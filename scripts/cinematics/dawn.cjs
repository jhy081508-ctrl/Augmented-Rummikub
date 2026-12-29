// Laughing Nika. The light on the ocean and the coils of steam rise with
// the drum accents. The face never leaves the original laughing pose.
const {W,H,TAU,clamp,mix,frac,hash,ease,out,hit,bell,canvas,ctx,at,fade,fill,solid,
  grad,radial,path,shape,line,oval,glow,flare,edges,fbm,nebula,atmosphere,legend}=require('./stage.cjs')
const {portrait,crop,curve,arc,strip,stars,water}=require('./plates.cjs')
const {titleShade,flecks,shade}=require('./portrait.cjs')
const {sin,cos,abs,PI}=Math
const impact=203/48
const beats=[.42,.79,1.34,1.73,2.1,2.58,2.93,3.53,impact]
const head=`M0 -10 H1024 V-6 H778 Q797 8 813 3 Q812 63 855 91
  Q880 121 852 189 Q873 211 854 247 Q808 293 832 335
  L884 356 Q890 369 855 384 Q834 395 835 425 Q832 481 774 478
  Q794 517 772 534 Q747 576 664 519 L646 511
  Q599 557 520 566 Q394 581 345 505 Q333 485 325 455
  Q287 453 248 437 Q208 423 220 385 Q250 313 218 295
  Q181 259 198 226 Q209 192 276 158
  Q284 137 316 120 Q308 75 332 34 L358 14 L345 -2Z`
const chest='M-10 775 Q83 604 227 615 Q372 634 400 602 Q422 592 418 528 L584 528 L595 577 Q610 636 668 605 Q855 551 1000 790Z'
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
// The daybreak crest has fine alternating rays around the clipped orb.
function sunrise(g,t,x,y,r,day,a){
  if(a<=0)return
  fade(g,a)
  glow(g,x,y,r*2.3,r*2.3,day?'#ff803c':'#9a82ff',.68)
  at(g,x,y,1,t*.097)
  for(let j=0;j<40;j++){
    const d=(j%2?1.35:1.92)+sin(t*2+j)*.043
    at(g,0,0,r,TAU*j/40)
    shape(g,[.97,-.069,d,0,.97,.069],grad(g,.98,0,d,0,'#ffd17e00',[.21,day?'#ffed9088':'#e7daff65'],'#ffb07800'))
    g.restore()
  }
  g.restore()
  oval(g,x,y,r,r,radial(g,x-r*.24,y-r*.32,r*1.4,'#ffffff',day?'#fff4c7':'#e8edff',day?'#ffb357':'#a792ed'))
  for(let j=0;j<2;j++)arc(g,x,y,r+j*12+8,r+j*12+8,0,0,TAU,j===0?3:1,day?'#ffeda8b2':'#fff5ffa1')
  g.restore()
}
function sky(g,t,clouds,x,y,r,day){
  fill(g,grad(g,0,0,0,465,...(day?['#20103f','#6f376f','#f17b51','#ffdd86']:['#090622','#2e2063','#815595','#f19991'])))
  stars(g,t)
  sunrise(g,t,x,y,r,day,1)
  atmosphere(g,clouds,t,day?'#ffb964':'#9281fe',.58,-.09)
  for(let j=0;j<4;j++){
    let points=[-20,472]
    for(let i=0;i<=100;i++){
      let u=i/100,xx=u*1050-13,depth=65+16*j
      points.push(xx,440+11*j-(.3+fbm(i*.114+t*.018,171+j*13))*depth*(.12+abs(u-x/W)*1.5))
    }
    points.push(1042,542,-20,542)
    shape(g,points,['#81395166','#34163877','#1f153c99','#0e0b28d2'][j])
  }
  water(g,t,443,x,r*1.9,'#673773','#130d30',day?'#ffc354':'#cfadff',1.32)
}


// Long vapour trails pass between the portrait and the horizon. Only the
// foremost curl crosses the shoulder. Its path stays clear of the expression.
function cloud(g,t,x,y,side,r,front,phase){
  at(g,x,y+11*sin(t*1.3+phase),r/68*side,.09*sin(t+phase),r/68)
  fade(g,front?.66:.39)
  const wave=36*sin(t*.93+phase)
  const tail=`M-28 330 C${-140+wave} 221 ${76+wave} 109 51 19 C36 -26 -17 -20 -16 8
    C-15 27 9 28 8 14 Q7 3 -4 11 C-1 -7 31 1 21 24 C14 43 -24 47 -37 16
    C-61 -44 30 -76 67 -19 Q91 11 74 65
    C${56+wave} 136 ${-52+wave} 207 29 303Z`
  shape(g,tail,grad(g,15,-36,4,289,'#f9f7ff','#f8efffa8','#dcb4ff00'))
  g.restore();g.restore()
}
function smile(g,t,m,x,y,z,theta,beat,day){
  const laugh=sin(t*9.6-.46)
  at(g,x,y,z,theta);g.translate(-483,-333)
  g.drawImage(m.chest,0,0)
  // Neck and shoulders stay planted as the head rocks back.
  at(g,479,540-6*beat+2.7*laugh,1,.022*sin(t*6.05)-.024*beat)
  g.translate(-479,-540)
  g.drawImage(m.head,0,0)
  g.save()
  g.clip(path('M330 404 Q440 320 625 400 Q589 542 478 543 Q343 539 330 404Z'))
  // Move the painted tongue inside the existing silhouette of the smile.
  const lift=2+7.5*beat+4*(.5+.5*laugh)
  g.drawImage(m.tongue,366,413-lift)
  g.restore()
  const glowBeat=.35+.37*day+.21*beat
  glow(g,329,340,64,96,'#ff8a31',glowBeat*.34)
  glow(g,582,340,53,20,'#ff755c',beat*.19)
  glow(g,363,124,145,91,'#fff1da',glowBeat*.41)
  glow(g,407+118*(.5+.5*cos(t*2.2)),373,47,10,'#fffbe2',.33+.36*beat)
  g.restore();g.restore()
}
async function build(){
  const im=await portrait('luffy')
  const m={tongue:tongue(im),head:crop(im,head),chest:crop(im,chest)}
  const clouds={map:nebula(121)}
  return function draw(g,t){
    const beat=Math.max(...beats.map(b=>hit(t,b,8.3)))
    const lean=ease(t,.23,1.4),close=ease(t,1.76,3.15),day=ease(t,3.45,4.38)
    const sun=out(t,impact,impact+.53),flash=hit(t,impact,7.45),settle=ease(t,4.65,5.5)
    const focus=close-sun
    const x=702-17*lean-164*focus+36*sun+5*sin(t*3.6)
    const y=234+6*sin(t*4.1)-6.5*beat-28*focus+4*settle
    const zoom=1.01+.074*lean+.359*focus+.015*beat+.032*settle
    const sx=226+12*lean-60*focus,sy=242-26*lean-46*sun
    sky(g,t,clouds,sx,sy,108+10*lean+4*beat+14*day,t>=impact)
    glow(g,sx,sy,298,240,'#ff902a',day*.34)
    for(const accent of beats){
      const d=t-accent
      if(d>0&&d<.57){
        const u=d/.57
        fade(g,.47*(1-u)**2,'lighter')
        arc(g,sx,sy,118+u*142,118+u*142,0,0,TAU,3.3*(1-u)+.4,day>.7?'#ffdd8d':'#dbcaff')
        g.restore()
      }
    }
    cloud(g,t,425-97*focus,180,-1,69,false,1.3)
    cloud(g,t,908+33*sin(1.3*t),193,1,108,false,2)
    smile(g,t,m,x,y,zoom,-.065+.052*sin(t*3.18)+.047*focus,beat,day)
    solid(g,'#221249',(.25+.095*(1-lean))*(1-day)+.055)
    glow(g,365,188,291,306,day>.74?'#ffb858':'#b391ff',.24+.10*beat)
    cloud(g,t,418+33*sin(t*1.41)-229*focus,436,-1,62,true,.48)
    cloud(g,t,1013+46*cos(t*1.1),348,1,83,true,2.3)
    flecks(g,t+.13*sun,615,71,'#ffdf8e',.79,-128)
    edges(g,547,267,.81)
    shade(g,'#180b3183','#120728ac')
    if(t<1.91){
      fade(g,1-ease(t,1.48,1.86))
      titleShade(g,235,405,291,93,'#14092c',.85)
      legend(g,t-.23,236,401,'해방의 북소리','',40,'#be82ff','#ffefbb',true,.33)
      g.restore()
    }
    solid(g,'#fff1c2',.76*flash,'lighter')
    flare(g,261,196,544,'#ffce6a',flash*.84,-.12)
    titleShade(g,253,389,354,167,'#150821',.98*sun)
    legend(g,t-impact-.048,249,394,'태양의 신 니카','몽키 D. 루피',54,'#b462dc','#ffe78f',false,.35)
  }
}
module.exports={build,ticks:264,impact,study:[.18,.6,.86,1.04,1.29,1.71,2.11,2.36,2.71,3.01,3.21,3.75,4.13,4.32,4.78,5.17]}

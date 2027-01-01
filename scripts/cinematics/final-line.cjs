// Camera and lighting for the journal -> illustrated verdict. The
// foreground sleeve and hair move in front of the backlit wings, while
// the gilded tip, the two pairs of eyes and the pen stay in scene space.
const {sin,cos,PI}=Math
const {canvas,ctx,at,fade,fill,grad,solid,radial,glow,flare,shape,edges,
  ease,out,ramp,mix,hit,bell,nebula,sparks,hash}=require("./stage.cjs")
const {texture,signature,motes}=require("./album-stage.cjs")
const {opening,page,feather}=require("./verdict.cjs")
const impact=180/48
// Feather the treatment over the sleeve and hair. The unmasked light
// behind it is completely independent of the moving focal plane.
function focalPlane(painting){
  const hero=canvas(1170,748),p=ctx(hero)
  p.drawImage(painting,0,0)
  p.globalCompositeOperation="destination-in"
  fill(p,radial(p,521,286,240,"#ffffff",[.34,"#ffffff"],[.74,"#ffffff52"],"#ffffff00"),0,0,1170,748)
  return hero
}
const iris=[[504,277],[549,273]], reaper=[[741,485],[810,487]]
function eyes(g,spots,k,c,r){
  if(k<.002)return
  for(const [x,y] of spots){
    glow(g,x,y,r*3.1,r*1.32,c,.48*k,-.085)
    glow(g,x,y,r,r*.55,c,.74*k,-.085)
    glow(g,x,y,r*.26,r*.235,"#fff4be",k)
  }
}

// The feather follows a tumbling sheet, then its tip crosses the lens.
// The trailing edge of the sheet becomes the right hand edge of the print.
function turn(g,t){
  if(t<.89||t>1.46)return
  const p=ease(t,.89,1.45),anchor=1450-1960*p
  const load=bell(t,.89,1.042,1.32)
  if(t<1.04)solid(g,"#0c050b",.84*load)
  at(g,anchor,288,1,-.17+.39*p)
  const w=180+184*sin(PI*p)
  fill(g,grad(g,-w,0,50,0,"#10041000","#180814c7","#11060e"),-w,-700,w+2,1400)
  shape(g,[-4,-700,35,-700,18,700,0,700],grad(g,-5,0,32,0,"#1d0816","#a74229","#fdd480","#602134"))
  if(t>=1.04)fill(g,"#10050f",23,-700,1850,1400)
  g.restore()
  solid(g,"#10050f",.64*load)
}

function inkTrail(g,t){
  if(t<3.56||t>=4.08)return
  const go=out(t,3.56,3.84),leave=ease(t,3.78,4.08)
  at(g,512,370,1,-.148)
  fade(g,1-leave)
  const x=1250*go-632
  const weight=21*bell(t,3.57,3.76,4.04)
  shape(g,[-721,-weight*.21,x-261,-weight,x,0,x-175,weight*.18,-760,weight*.75],"#17030f")
  shape(g,[-735,weight*.32,x-209,-2,x,0,x-145,3,-723,weight*.77],"#f9411e")
  flare(g,x,0,228,"#ff391d",.92,-.03)
  g.restore();g.restore()
}

function lens(t){
  const settle=out(t,1.05,1.97), drift=ease(t,1.67,3.12)
  const dive=ease(t,2.94,3.7),release=out(t,3.79,4.60)
  const close=dive-release, tail=ease(t,4.47,5.54)
  const size=1.255-.345*settle+.28*drift+1.345*close+.129*release+.062*tail
  return {
    x:628-45*settle+34*drift-89*close-56*release+6*tail,
    y:265+78*settle+26*drift-85*close-11*release-13*tail,
    size,angle:.054*(1-settle)-.026*drift+.041*dive-.025*release,
    depth:.002+.003*drift+.004*close+.002*release, rush:close
  }
}
function portrait(g,painting,t,cam,still,hero){
  const {x,y,size,angle,depth,rush}=cam
  const stroke=hit(t,impact,9), glint=bell(t,1.27,1.53,2.35)
  const light=bell(t,2.73,3.56,4.24)+.34*bell(t,4.01,4.36,5.5)
  const demon=bell(t,1.63,2.18,3.08)+.66*bell(t,3.84,4.23,5.49)
  const night=still?0:bell(t,2.12,3.52,4.1)
  fill(g,"#160915")
  at(g,512,288,size,angle)
  g.translate(-x,-y)
  g.drawImage(painting,0,0)
  fill(g,grad(g,540,20,540,727,"#2902112c","#3f021410","#12071b70"),0,0,1170,748)
  fill(g,"rgba(24,0,14,"+(.41*night)+")",0,0,1170,748)
  glow(g,708,123,421,392,"#ff8627",.10+.31*glint)
  if(!still){
    flare(g,708,123,233,"#ff9638",.23+.75*glint+.69*stroke,-.016)
    glow(g,708,123,215,4,"#ffbf4f",.48*glint,1.61)
    eyes(g,reaper,demon,"#ff9511",14)
  }
  if(!still){
    at(g,520,326,1+depth,0)
    g.translate(-520,-326)
    g.drawImage(hero,0,0)
    const band=mix(11,424,ease(t,1.18,2.58))
    glow(g,521,band,230,80,"#ffb956",.145*bell(t,1.18,1.98,2.61),-.06)
    glow(g,530,285,171,151,"#120312",.20*night,0,"source-over")
    eyes(g,iris,light,"#ff1025",9)
    if(light>.1)flare(g,549,273,84,"#fd1623",.68*light,-.073)
    g.restore()
  }
  g.restore()
  if(still)return
  edges(g,520,274,.92)
  solid(g,"#230619",.07+.1*night,"multiply")
  glow(g,919,432,386,360,"#af0f15",.11*demon)
  // Paper fragments turn edge-on as they pass through the focal plane.
  for(let i=0;i<7;i++){
    const q=hash(i+688)
    const sec=(t-1.1)*(1.14+.47*q)+i
    const xx=(i%2?1017:4)+(i%2?-1:1)*(14+152*q+47*cos(sec))+(i%2?1:-1)*128*rush
    const yy=838-((q*837+t*(65+82*hash(i+272)))%995)
    page(g,xx-512,yy-288,680-95*q,23+44*q,42+50*q,sec,sec*2,sec*.31,sec,q>.78)
  }
  motes(g,t,45,"#fac882","#ef321c",.57,.41*rush)
  if(t<2.56)feather(g,156-116*(t-1),295*(t-1)+10,226,-.93-1.42*(t-1),true)
  if(t>3.58)feather(g,1096-87*(t-3.58),142+325*(t-3.58),236,-1.31-(t-3.58),true)
}
async function build(dir){
  const painting=await texture(require("node:path").join(dir,"verdict.png"),748)
  const clouds={map:nebula(39)},hero=focalPlane(painting)
  function draw(g,t){
    if(t<1.04){
      opening(g,t,clouds)
      sparks(g,t,227,67,.95,"#f4372f",.73)
      edges(g,543,256,.82)
      turn(g,t)
      return
    }
    const cam=lens(t)
    portrait(g,painting,t,cam,false,hero)
    turn(g,t)
    const flash=hit(t,impact,12),hold=ease(t,3.84,4.23)
    solid(g,"#04000c",.46*bell(t,3.56,3.705,3.78))
    inkTrail(g,t)
    solid(g,"#ffe8c5",.57*flash,"lighter")
    glow(g,705,103,547,323,"#ff9f38",.18*hold,-.44)
    fade(g,hold)
    fill(g,grad(g,47,400,476,246,"#0d050bed","#1c0414c7","#0a001100"))
    g.restore()
    signature(g,t-3.982,204,413,"최후의 한 줄","야가미 라이토",55,"#ffd393","#b91e24")
    solid(g,"#10030b",ease(t,5.19,5.50))
  }
  function poster(g){
    // 4:3 sheet. Keep the face large enough for the small album cell.
    g.save()
    g.translate(0,96)
    portrait(g,painting,2.1,{x:585,y:349,size:1.31,angle:0,depth:0,rush:0},true)
    g.restore()
  }
  return {draw,poster}
}
module.exports={build,ticks:264,impact,study:[.53,.92,1.16,1.55,1.89,2.22,2.85,3.28,3.58,3.83,4.12,4.84]}

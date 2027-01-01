// Backlight for the laugh. All cloud banks, sea glints and sky positions
// are registered to one horizon. The camera never scales the water with the face.
const {W,H,clamp,ease,mix,hash,frac,at,fade,canvas,ctx,fill,grad,radial,shape,
  oval,glow,noise,fbm}=require('./stage.cjs')
const {stars,strip,water}=require('./plates.cjs')
const {PI,sin,cos,abs}=Math
function cloudDeck(seed){
  // Design the contour at three scales, retaining thin streaks of sunlight
  // grazing the tops. Baking these planes once avoids temporal sparkle.
  const w=1490,h=288,c=canvas(w,h),g=ctx(c)
  const pix=g.createImageData(w,h),p=pix.data
  for(let x=0;x<w;x++)for(let y=0;y<h;y++){
    const u=x/146+seed,v=y/122
    const d=fbm(u*1.4,v*1.02+seed)
    const high=fbm(u*3+d*2.1,v*2.7+d*1.63)
    const grain=fbm(u*6+high,v*11-d)
    const h0=128+114*(d-.51)+78*(high-.38)+19*(grain-.37)
    const delta=y-h0
    const cover=ease(delta,0,2.7)*(1-ease(y,172,276))
    const rim=1-ease(delta,0,8+35*grain*grain)
    const light=clamp(.21+.91*rim+(1-ease(delta,0,65))*.48+high*.13)
    const a=4*(x+y*w)
    p[a]=mix(57,241,light)
    p[a+1]=mix(50,211,light)
    p[a+2]=mix(113,237,light)
    p[a+3]=cover*(128+95*light)
  }
  g.putImageData(pix,0,0)
  const gold=canvas(w,h),a=ctx(gold)
  a.drawImage(c,0,0)
  a.globalCompositeOperation='source-atop'
  fill(a,grad(a,0,43,0,211,'#fff4baee','#ffb15898','#bf486128'),0,0,w,h)
  return [c,gold]
}
function clouds(g,deck,t,x,y,z,alpha,sun){
  at(g,x,y,1,z*.041,z)
  fade(g,alpha)
  g.drawImage(deck[0],-198+27*t,-143)
  if(sun>.003){
    fade(g,sun)
    g.drawImage(deck[1],-198+27*t,-143)
    g.restore()
  }
  g.restore();g.restore()
}
function island(g,t,x,y,k){
  const pts=[]
  for(let j=0;j<142;j++){
    const u=j/141
    pts.push([-5+1035*u,y-((.16+fbm(j/10+k*3,19+k))*107*abs(u-x/W)**.76+4*sin(17*u+k))*(.84-k*.16)])
  }
  shape(g,[...pts.flat(),1040,y+32,-20,y+32],['#301d538f','#2b1646d4','#180e36d6'][k])
}
function sea(g,t,x,hor,r,day,beat,freedom){
  const top=grad(g,0,hor,0,576,'#634973','#201739','#130f20')
  fill(g,top,0,hor,W,H-hor)
  water(g,t,hor,x,r*1.24,'#786098','#151939','#ead7ff',.70)
  if(day>.001){
    fade(g,day)
    water(g,t,hor,x,r*1.27,'#ec986b','#3b2140','#ffdf82',1.12)
    g.restore()
  }
  // Ocean swell translated in perspective. The leading light breaks in
  // segments, so the reflection follows the moving crests.
  for(let j=0;j<12;j++){
    let v=frac(j/12+t*.047),z=v**1.81,base=hor+z*182
    const pts=[],b=.5+z*4.5,k=.005+(.016-.01*z)
    for(let i=0;i<=134;i++){
      const X=i*8-16
      const wave=sin(k*X+v*30-t*1.7)+.6*sin(.65*X*k+v*17+2*t)
      const roll=2.81*noise(k*X*.71+v*4,v*13+t*.52)-1.3
      pts.push([X,base+b*(wave+roll)-freedom*z*24])
    }
    strip(g,pts,u=>b*(1.28+cos(u*34+v*70)*.58),'#140b3182')
    const c=day>.46?'#ffe3a3ad':'#ddd3ff94'
    for(let a=0;a<4;a++){
      const start=Math.floor(clamp(x/W+z*.51*(hash(j*81+a)-.56)+.04*sin(t*1.7+j))*118)
      const plen=5+Math.floor(hash(j+a+312)*9)
      strip(g,pts.slice(start,start+plen),u=>sin(PI*u)*b*(.24+.45*beat),c)
    }
  }
}
function flock(g,t,day,drift){
  if(drift>.95)return
  fade(g,(1-drift)*.67)
  for(let j=0;j<5;j++){
    const a=hash(18+j),b=hash(41+j)
    const x=54+143*a+17*t,y=141+76*b-14*t
    const up=sin(t*4.18+4*a)*4.2
    at(g,x,y,.46+.70*a,-.17+sin(2*t+j)*.15)
    for(const side of [-1,1]){
      const pts=[]
      for(let k=0;k<=8;k++){
        const u=k/8
        pts.push([u*11*side,-3*sin(PI*u)+up*u*u])
      }
      strip(g,pts,u=>.96*(1-u*.77),day?'#75362d':'#352751')
    }
    g.restore()
  }
  g.restore()
}
function daylight(){
  const back=cloudDeck(17.3),sail=cloudDeck(4.6),front=cloudDeck(41.3)
  return function render(g,t,sx,sy,r,day,beat,pause,backlight,freedom){
    const horizon=432+12*pause-27*freedom
    fill(g,grad(g,0,0,0,horizon,'#090b2e','#2e2863','#996398','#e59891'))
    if(day>.001){
      fade(g,day)
      fill(g,grad(g,0,0,0,horizon,'#282452','#8b3c67','#ff8945','#ffd37f'))
      g.restore()
    }
    fade(g,.82*(1-day))
    stars(g,t*.5,88)
    g.restore()
    clouds(g,back,t,0,245,1.04,.53,day)
    const color=day>.45?'#ff8424':'#ae88ff'
    glow(g,sx,sy,r*2.51,r*2.54,color,.6+.16*beat)
    glow(g,sx,sy,r*1.28,r*1.29,color,.71)
    oval(g,sx,sy,r,r,radial(g,sx,sy-r*.46,r*1.49,'#fffdf0','#ffefca',day>.45?'#ffb765':'#b1bcef'))
    glow(g,sx,sy,r*1.08,r*1.08,'#ffe1c4',.27+.14*beat)
    // Slim clouds cross the light at two different parallaxes.
    clouds(g,sail,t,-3,sy+r*.47,.32,.52-.24*backlight,day)
    clouds(g,front,t*1.7,-54,348,.72,.83,day)
    for(let k=0;k<3;k++)island(g,t,sx,horizon+8*k-14,k)
    glow(g,sx,horizon-38,r*1.65,59,color,.53+.23*beat)
    flock(g,t,day,backlight)
    sea(g,t,sx,horizon,r,day,beat,freedom)
    if(freedom>.01)glow(g,sx,horizon,420,70,'#ff861c',.52*freedom)
  }
}
module.exports={daylight}

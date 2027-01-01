// One striking pose. Camera, air and paper change around it. No moving
// cut-out limbs, no duplicated silhouettes and no artificial eye colour.
const {H,clamp,mix,ease,out,hit,bell,hash,frac,canvas,ctx,at,fade,fill,solid,
  grad,shape,oval,glow,flare,edges,noise,fbm,legend}=require('./stage.cjs')
const {portrait,strip}=require('./plates.cjs')
const {titleShade,shade}=require('./portrait.cjs')
const {sin,cos,PI}=Math
const impact=187/48

// Full-frame ink separations. Keep the two red values from the painting
// registered with the full body through every change of camera or exposure.
function proof(im){
  const neutral=canvas(im.width,im.height),hard=canvas(im.width,im.height)
  const g=ctx(neutral),h=ctx(hard)
  g.drawImage(im,0,0)
  const source=g.getImageData(0,0,im.width,im.height),a=source.data,
    plate=h.createImageData(im.width,im.height),b=plate.data
  for(let i=0;i<a.length;i+=4){
    const x=(i/4)%im.width,y=Math.floor(i/4/im.width)
    const R=a[i],G=a[i+1],B=a[i+2]
    const v=R*.24+G*.67+B*.09,red=ease(R-G,53,136)*ease(R-B,55,150)
    const tone=ease(v,46,249),dither=(hash((i>>2)*109)-.5)*3
    a[i]=mix(11+205*tone,12+R*.92,red)+dither
    a[i+1]=mix(10+206*tone,3+G*.37,red)+dither
    a[i+2]=mix(18+208*tone,9+B*.44,red)+dither
    const grain=sin(x*1.3+y*.71)*sin(y*1.3-x*.71)*13
    const white=ease(v+grain,134,155)
    b[i]=mix(13+240*white,193+51*white,red)
    b[i+1]=mix(9+237*white,14,red)
    b[i+2]=mix(18+213*white,24,red)
    b[i+3]=255
  }
  g.putImageData(source,0,0);h.putImageData(plate,0,0)
  return {neutral,hard,original:im}
}

// Perspective streaks slow to a complete halt in the breath before the line.
// The still specks are a scale reference for how far the front moves.
function wind(g,t,force,stamp){
  const tm=t<2.41?t:2.41+Math.max(0,t-3.24)
  fade(g,force)
  for(let i=0;i<85;i++){
    const v=hash(i+131),depth=hash(i*19+70),u=frac(v+tm*(.20+.42*depth))
    const x=mix(-225,1310,u),y=-150+925*hash(i+315)
    const d=hash(i+330),s=.8+2.2*d*d
    const a=.40+.32*depth
    const length=(3+74*d*d)*(.26+stamp*3.6)
    if(y>118&&y<408&&x>317&&x<850)continue
    at(g,x,y,s,-.152-(y-332)*.00035)
    g.globalAlpha*=a*sin(PI*u)
    shape(g,[-length,0,-3,-.72,1,0,-1.5,1],i%5?'#ddd9cd':'#f83224')
    g.restore()
  }
  g.restore()
}

// Bristles carried round a dry, broken circle at the point of impact.
function makeSeal(){
  const stamp=canvas(510,510),g=ctx(stamp)
  g.translate(255,255)
  for(let i=0;i<83;i++){
    const pts=[],z=hash(i*7),p=hash(i*19+421)
    for(let j=0;j<=130;j++){
      const u=j/130,a=-1.08+u*(5.84+.52*z)-.12*p
      const r=171+(z-.41)*(38+19*cos(a*2.8))+(3+5*u)*noise(i*.012,u*30)+2*hash(i*101+j)
      pts.push([cos(a)*r,sin(a)*r])
    }
    strip(g,pts,u=>(.69+2*p)*(1-u**4)*(.33+.66*sin(u*PI)),
      ['#9b071493','#cc142083','#f7371981','#99061091'][i%4])
  }
  for(let i=0;i<143;i++){
    const a=i*2.399,r=150+hash(i*5+60)*96
    oval(g,r*cos(a),r*sin(a),.43+hash(i*101+12)**5*2,.55+hash(i+41),'#b4111bba')
  }
  return stamp
}

// Parting cloud banks. Perspective rays share a vanishing point on the
// horizon. Whorls advect outwards and the two sides uncurl at different rates.
function skyBank(seed){
  const field=canvas(1248,614),g=ctx(field),img=g.createImageData(1248,614),p=img.data
  for(let y=0;y<614;y++)for(let x=0;x<1248;x++){
    const U=x/144+seed,V=y/125
    const d=fbm(U*.73,V*1.4),n=fbm(U*1.54+d*2.3,V*1.25+d*1.81)
    const swirls=fbm(1.8+U*4.2-n*3.1,V*4.4+n*3.2)
    const edge=y-246+127*(d-.5)+95*(n-.43)+31*(swirls-.4)
    const value=clamp(.16+edge*.0022+1.52*(n-.44)+.61*(swirls-.5))
    const i=(y*1248+x)*4
    const shade=ease(value,.05,.87),rim=1-ease(edge,0,14+80*swirls**3)
    const scatter=(1-ease(edge,14,132))*(.19+.29*swirls)
    p[i]=mix(mix(122,11,shade)+scatter*152,255,rim)
    p[i+1]=mix(mix(61,9,shade)+scatter*73,174,rim)
    p[i+2]=mix(mix(65,22,shade)+scatter*32,125,rim)
    p[i+3]=255*ease(edge,-1.4,1.4)
  }
  g.putImageData(img,0,0)
  return field
}
function splitSky(g,t,banks){
  const q=t-impact
  if(q<0||q>.69)return
  const u=out(q,.015,.62),a=1-ease(q,.27,.62)
  if(a<=.001)return
  fade(g,a)
  fill(g,grad(g,0,0,0,H,'#0c0913',[.28,'#700612'],[.42,'#f4260e'],[.5,'#ffedd1'],[.66,'#9f0812'],'#1c0815'))
  const vx=661-221*u,vy=281-11*u
  at(g,vx,vy,1,-.161+.069*u)
  for(let k=0;k<2;k++){
    const side=k?-1:1,edge=11+u*(k?128:105)
    at(g,0,side*edge,1.20+.26*u,side*.104*u,side*(1+u*.34))
    g.drawImage(banks[k],-616-23*u,-251)
    g.restore()
  }
  // One shock front, widening behind the horizontal break.
  const wave=9+u*1045
  for(let k=0;k<13;k++){
    const pts=[]
    const theta=k*2.399
    for(let j=0;j<=90;j++){
      const v=j/90,ang=theta+v*(.41+hash(k+91)*.75)
      const r=wave*(.71+.026*k+.029*sin(ang*5)+.032*noise(ang*17,q*8))
      pts.push([cos(ang)*r*1.17,sin(ang)*r*.76])
    }
    const w=v=>sin(v*PI)*(1-u)**2*(1+27*noise(k+12,v*45))
    strip(g,pts,v=>w(v)*2.4,'#ffb38250')
    strip(g,pts,w,'#fff7dfd7')
  }
  for(let i=0;i<83;i++){
    const ang=i*2.399+hash(i+31)*.042
    const start=(33+638*hash(i+210)**1.3)*(.3+u)+214*u
    const end=start+37+260*hash(i*17+5)
    const width=(.81+6*hash(i+300)**3)*(1-u*.83)
    at(g,0,0,1,ang)
    shape(g,[start,0,end,-width,end+89,0,end,width*.36],grad(g,start,0,end,0,'#ffddd300',i%3?'#fff1de96':'#120610b2'))
    g.restore()
  }
  glow(g,0,0,682,33+33*(1-u),'#ff411b',.78)
  glow(g,0,0,581,5,'#ffeba1',.95*(1-u))
  flare(g,0,0,319,'#ff6140',1-u*.96)
  g.restore()
  g.restore()
}
async function build(restored){
  const im=restored?.portrait??await portrait('saitama')
  const art=proof(im),seal=makeSeal(),banks=[skyBank(12.72),skyBank(71.314)]
  return function draw(g,t){
    const lift=ease(t,.16,1.71),focus=ease(t,1.64,2.69),hush=bell(t,1.79,2.56,3.47)
    const pull=ease(t,3.22,3.73),strike=ease(t,3.69,impact),beat=hit(t,impact,13)
    const q=t-impact,release=out(q,.14,.68),after=ease(q,.43,1.34)
    const closeness=focus-pull,advance=strike-release
    const x=668-55*lift-100*closeness+53*pull+62*release-97*advance-14*after
    const y=341-29*lift-32*closeness+44*pull-121*release+13*advance+8*after
    const tilt=-.038-.015*lift-.063*closeness+.11*advance+.071*release-.015*after
    const zoom=1.14+.235*lift+1.59*closeness-.23*pull+.78*advance+.315*release+.053*after
    fill(g,'#0b0911')
    at(g,x,y,zoom,tilt);g.translate(-655,-424)
    g.drawImage(art.neutral,0,0)
    fade(g,.036+.082*lift+.15*pull+.65*release)
    g.drawImage(art.original,0,0)
    g.restore()
    // Two exposures of solid ink on contact. Kept legible at 24 Hz.
    fade(g,.086*lift+.07*closeness+.105*advance+.89*ease(t,impact-.085,impact-.022)*(1-release))
    g.drawImage(art.hard,0,0)
    g.restore()
    const top=mix(512,322,lift)-63*closeness
    fill(g,grad(g,612,top-117,630,top+40,'#090714da',[.5,'#100916a9'],'#0c081400'),0,0,im.width,im.height)
    const reflection=bell(t,3.15,3.37,3.76)+beat*.6
    for(const [ex,ey,alpha]of [[577,411,.72],[732,430,1]]){
      glow(g,ex,ey,57,15,'#ff4f2b',reflection*.28*alpha)
      glow(g,ex+2,ey,4,3,'#fff2db',reflection*.62*alpha)
    }
    g.restore()
    const settle=1-ease(t,.06,1.61)
    fill(g,grad(g,0,0,489,86,'#0e0918cd','#0d071321','#0a040c00'))
    fade(g,release)
    fill(g,grad(g,0,0,564,12,'#10040d',[.35,'#0e0711f9'],[.74,'#120413c2'],'#0a040d00'))
    g.restore()
    solid(g,'#0b0915',.39*settle+.17*hush)
    const silence=ease(t,2.05,2.64)*(1-ease(t,3.23,3.64))
    // A slit of light comes to rest on the unmodified ink of both eyes.
    fade(g,silence)
    fill(g,grad(g,0,66,5,531,'#04040ad7',[.20,'#09040d93'],[.44,'#07051100'],[.58,'#07051100'],[.81,'#0e0618ab'],'#06050adc'))
    g.restore()
    wind(g,t,.61-.5*silence,advance)
    edges(g,565,281,.84)
    shade(g,'#0a081195','#09051089')
    if(release>.02){
      glow(g,169,324,432,312,'#920311',.30*release)
      at(g,255,309,1.02+.037*after,-.22+.13*after)
      fade(g,release)
      g.drawImage(seal,-255,-255)
      g.restore();g.restore()
    }
    splitSky(g,t,banks)
    solid(g,'#fff9e8',beat*beat*.73)
    const f=ease(q,.28,.55)
    titleShade(g,260,310,260,127,'#10030d',.79*f)
    legend(g,q-.298,256,318,'진심 펀치','사이타마',65,'#a4171f','#ffb79c',false,.34)
  }
}
module.exports={build,ticks:252,impact,study:[.16,.68,1.38,1.98,2.46,2.86,3.14,3.44,3.65,3.81,3.91,3.99,4.1,4.34,4.62,5.14]}

// Two paintings in one orbit. The camera matches on the laugh, then the
// last beat throws fragments through the foreground and exposes the title.
const {sin,cos,PI}=Math
const {canvas,ctx,at,fade,fill,grad,solid,glow,flare,shape,path,oval,
  edges,ease,out,hit,bell,hash,frac}=require("./stage.cjs")
const {texture,signature,motes}=require("./album-stage.cjs")
const impact=203/48
const moonHead=[462,401], blastHead=[491,405]
const pulse=(t,b,w)=>Math.exp(-((t-b)**2)/(w*w))

// The far stars do not move at the same speed as the camera.
function horizon(g,t,warm,force){
  fill(g,grad(g,0,0,116,596,"#080c2b",[.44,"#151f56"],[.8,"#263969"],"#512450"))
  const mid=490+67*cos(.74*t)
  glow(g,mid,211,605,593,"#177cb7",.43)
  glow(g,474,516,831,164,"#638ee9",.32+.09*sin(t*3))
  if(warm)glow(g,467,441,717,481,"#ff741f",.37*warm)
  for(let i=0;i<86;i++){
    const d=hash(i+232),drift=(18*d+9)*t
    const x=1120*frac(hash(i+217)+drift/1120)-48
    const y=402*hash(i+103)-25+22*cos(i+t*.22)
    if(Math.abs(x-mid)<200)continue
    const k=.18+.41*sin(i+t*1.27)**2
    fade(g,k)
    if(d>.95)flare(g,x,y,22,"#93cdff",.65,-.08)
    else fill(g,"#fff9de",x,y,1.3*d+.5,1.3*d+.5)
    g.restore()
  }
  // Long cloud banks on different planes, front-lit by the blast.
  for(let j=0;j<3;j++){
    const col=j===0?"#768aca":j===1?"#394981":"#171f49"
    const delta=(1+j)*23*(t+.49*force)
    for(let i=0;i<20;i++){
      let q=hash(i*21+j),x=1390*frac((81*i-delta)/1390)-190
      const y=483+49*j+.07*x+54*sin((x+delta)*.008+2*j)-15*force
      glow(g,x,y,107+148*q,25+39*q,col,.51,0,"source-over")
    }
  }
}

// A tapered steam ribbon arcs through the frame on a tilted orbit.
// A back pass is occluded by the figure, and the front pass sweeps by
// as the lens pulls out. No fragments of the character are composited.
function vapor(g,cx,cy,rx,ry,phase,angularLength,w,angle,strength,warm){
  if(strength<.004)return
  at(g,cx,cy,1,angle)
  fade(g,strength)
  const outside=[],inside=[]
  for(let i=0;i<=54;i++){
    const f=i/54,a=phase+angularLength*f
    const pulse=sin(f*PI),ribbon=w*(.035+.965*pulse**1.7)*(.75+.20*cos(17*f-phase)+.105*cos(26*f+phase))
    const x=rx*cos(a),y=ry*sin(a)
    outside.push([x+ribbon*cos(a),y+ribbon*sin(a)])
    inside.unshift([x-ribbon*cos(a),y-ribbon*sin(a)])
  }
  shape(g,outside.concat(inside).flat(),
    grad(g,-rx,0,rx,0,"#d3eeff00",warm?"#ffd77c":"#bbddff","#fffdf0",warm?"#ffeab8":"#92c6e9","#f7f8ff00"))
  g.restore();g.restore()
}

function pulseRing(g,t,when,x,y,amount,angle){
  const age=t-when
  if(age<0||age>.74)return
  const u=1-(1-age/.74)**2,r=30+u*662
  at(g,x,y,1,angle,.85)
  fade(g,amount*(1-ease(age,.01,.68)),"lighter")
  oval(g,0,0,r,r,null,"#ffb454",6*(1-u)+.4)
  oval(g,0,0,r*.972,r*.972,null,"#fff9ca",1.6)
  g.restore();g.restore()
}

// A separate rock drawn in the art, used as a material on the flying
// chips. Flight uses perspective, angular momentum and downward gravity.
function chipTexture(art){
  const tex=canvas(147,143),g=ctx(tex)
  g.translate(-1000,-124)
  g.clip(path("M1011 172L1041 151L1086 141L1141 191L1120 218L1093 239L1051 241L1019 210Z"))
  g.drawImage(art,0,0)
  return tex
}
function eject(g,tex,t,start,cx,cy,amount,count){
  const age=t-start
  if(age<0||age>1.46)return
  for(let i=0;i<count;i++){
    const a=i*2.4+.08,q=hash(i+27)
    const time=age-.13*q
    if(time<=0)continue
    const radius=151+(144+280*q)*time
    const z=1-time*(.26+.62*hash(i+37))
    if(z<.11)continue
    const x=cx+cos(a)*radius/z, y=cy+(sin(a)*radius*.77+155*time*time-63*time)/z
    if(x<-130||y<-130||x>1154||y>706)continue
    const r=(.055+.21*hash(i+339))/z,spin=1.3*q+time*(1.7+3.6*q)
    fade(g,amount*ease(time,0,.05)*(1-ease(time,.76,1.39)))
    at(g,x,y,r,spin,r*(.25+.75*Math.abs(cos(time*3.6+i))))
    g.drawImage(tex,-73,-70)
    g.restore();g.restore()
  }
}
function sunburst(g,t,cx,cy,amount){
  if(amount<=0)return
  at(g,cx,cy)
  fade(g,amount,"lighter")
  for(let i=0;i<62;i++){
    const spin=2.4*i+.041*t,trav=frac(hash(i+6)+t*(.44+.67*hash(i+36)))
    const dist=197+447*trav,tail=dist*(1.21+.21*hash(i+91)),h=(.5+hash(i+440)*3.21)*trav
    at(g,0,0,1,spin)
    shape(g,[dist,0,tail,h,tail+153,0,tail,-h],grad(g,dist,0,tail+153,0,"#ffb12600",i%4?"#ff781a85":"#fff5e5c6","#ffdfae00"))
    g.restore()
  }
  g.restore();g.restore()
}
function drawPlate(g,plate,head,x,y,size,angle,shade){
  at(g,x,y,size,angle)
  g.translate(-head[0],-head[1])
  if(shade)g.drawImage(shade,0,0)
  else g.drawImage(plate,0,0)
  g.restore()
}
function moonStage(g,t,moon,silhouette,poster){
  const spirit=pulse(t,.62,.122)+pulse(t,1.12,.129)+pulse(t,1.93,.145)
  const reveal=out(t,0,.99),rush=ease(t,1.48,2.88),close=ease(t,2.74,3.27)
  const x=437+19*reveal+30*rush-19*close-9*sin(3.14*t)
  const y=201-7*reveal+58*rush-9*sin(4.2*t)-8*spirit
  const angle=-.10+.053*reveal+.108*rush+.032*sin(t*3.19)
  const scale=.524+.321*(1-reveal)+.512*rush+.48*close+.020*spirit
  const size=poster?1.33:scale
  const fx=poster?475:x,fy=poster?314:y
  const lit=poster?1:ease(t,.17,.67)
  const mx=fx+190*size,my=fy-25*size
  horizon(g,t,0,spirit)
  glow(g,mx,my,749*size,772*size,"#ffc03a",.42+.19*spirit)
  glow(g,mx,my,559*size,570*size,"#fff1ae",.37+.17*spirit)
  if(!poster){
    vapor(g,490,303,451,169,t*1.94,3.41,14,-.29,.77,false)
    for(const v of [.47,1.03,1.86])pulseRing(g,t,v,mx,my,.47,-.19)
  }
  if(!poster){
    vapor(g,500,327,602,256,2.39-t*1.57,3.74,12,.26,.55,false)
    vapor(g,520,298,563,226,-.47+t*2.37,2.2,8,-.41,.52,true)
  }
  drawPlate(g,moon,moonHead,fx,fy,size,poster?0:angle)
  if(poster)return
  if(lit<1){
    fade(g,.94*(1-lit))
    drawPlate(g,moon,moonHead,fx,fy,size,angle,silhouette)
    g.restore()
  }
  glow(g,fx-136*size,fy-164*size,173*size,147*size,"#b3bcff",.4*(1-lit)+.15)
  glow(g,mx+210*size,my-180*size,228*size,153*size,"#ffe787",.22+.21*spirit)
  flare(g,mx+230*size,my-177*size,269,"#ffce62",.31+.38*spirit,-.16)
  const cx=fx+84*size,cy=fy+191*size
  glow(g,cx,cy,160*size,165*size,"#ff8518",.40*spirit)
  // During the quiet beat hold on the grin and let the clouds overtake it.
  vapor(g,514,411,728,203,.3+t*2.73,2.61,10,-.116,.29*bell(t,1.64,2.19,2.90),false)
  motes(g,t,54,"#fff3ce","#ffcb53",.83,.14*rush)
  edges(g,514,279,.64)
  solid(g,"#050525",.75*(1-ease(t,0,.28)))
}
function burstStage(g,t,blast,rock){
  const reveal=out(t,3.08,3.79),pull=out(t,impact,4.79)
  const final=ease(t,4.62,5.50)
  const charge=ease(t,3.57,4.21),punch=hit(t,impact,9)
  const x=465+38*reveal+153*pull+12*final+sin(59*t)*punch*7
  const y=254-67*reveal+48*charge-92*pull-7*final+cos(65*t)*punch*8
  const zoom=1.33-.587*reveal+.401*charge-.510*pull+.074*final
  const angle=.11-.142*reveal-.067*charge+.145*pull-.044*final
  const cx=x+75*zoom,cy=y+214*zoom
  horizon(g,t,1,charge-pull)
  glow(g,cx,cy,712*zoom,763*zoom,"#ff3917",.91)
  glow(g,cx,cy,741*zoom,709*zoom,"#ffb322",.41)
  sunburst(g,t,cx,cy,.46+.49*punch)
  vapor(g,cx,cy,696,241,t*3.14,3.55,22,-.41,.56,true)
  drawPlate(g,blast,blastHead,x,y,zoom,angle)
  glow(g,x+9*zoom,y-151*zoom,231*zoom,151*zoom,"#f6eaff",.18)
  glow(g,cx,cy,579*zoom,479*zoom,"#ff8c17",.37*punch)
  flare(g,x-218*zoom,y+157*zoom,322,"#ff941f",.41+.38*charge,-.51)
  pulseRing(g,t,3.065,cx,cy,.66,-.22)
  pulseRing(g,t,impact,cx,cy,.93,-.22)
  eject(g,rock,t,3.06,cx,cy,.94,10)
  eject(g,rock,t,impact-.044,cx,cy,.93,14)
  motes(g,t,62,"#ffc737","#dc4e32",.94,.55*(charge-pull),-44)
  edges(g,540,248,.79)
  solid(g,"#ffdb89",.68*punch,"lighter")
  fade(g,ease(t,4.22,4.61))
  fill(g,grad(g,52,316,520,215,"#0f0b25fd","#1b0e30ea","#22174100"))
  g.restore()
  signature(g,t-4.28,228,371,"태양의 신 니카","몽키 D. 루피",51,"#ffdb86","#a64324")
  solid(g,"#110c28",ease(t,5.25,5.5))
}
async function build(dir){
  const root=require("node:path")
  const moon=await texture(root.join(dir,"dawn-moon.png"),1170,true)
  const blast=await texture(root.join(dir,"dawn-break.png"),1316,true)
  const rock=chipTexture(blast)
  const silhouette=canvas(moon.width,moon.height),sg=ctx(silhouette)
  sg.drawImage(moon,0,0)
  // In the first beat the warm moon shines through the cool silhouette.
  // Keep the moon texture visible even before the white steam is lit.
  const cover=sg.getImageData(0,0,1170,1170),data=cover.data
  for(let i=0;i<data.length;i+=4){
    const x=i/4%1170,y=Math.floor(i/4680)
    const warm=ease(data[i+1]-data[i+2],12,41)*ease(data[i+1],154,201)
    const moonlight=warm*(1-ease(Math.hypot(x-640,y-461),370,507))
    data[i]=21+moonlight*(data[i]-21)
    data[i+1]=18+moonlight*(data[i+1]-18)
    data[i+2]=56+moonlight*(data[i+2]-56)
  }
  sg.putImageData(cover,0,0)
  // Do not let similarly coloured highlights inside the figure punch holes
  // in the silhouette during the first few beats.
  sg.globalCompositeOperation="source-atop"
  oval(sg,461,407,96,89,"#151238")
  shape(sg,"M 296 556 Q 343 439 468 479 L 519 439 616 489 714 455 803 457 837 390 910 410 932 362 1043 345 1132 482 1098 769 808 760 701 891 731 1111 541 1110 223 944 185 774 324 741Z","#151238")
  function draw(g,t){
    if(t<3.104)moonStage(g,t,moon,silhouette,false)
    else burstStage(g,t,blast,rock)
    // A warm, single-peaked cloud wipe bridges the two different poses.
    const veil=bell(t,2.91,3.106,3.33)
    if(veil>0){
      glow(g,477,233,1096*veil,942*veil,"#ffcd6a",.82*veil)
      solid(g,"#fff9db",veil*.94)
    }
  }
  function poster(g){
    g.save();g.translate(0,96)
    fill(g,"#15204b",0,-96,1024,768)
    moonStage(g,1,moon,silhouette,true)
    g.restore()
  }
  return {draw,poster}
}
module.exports={build,ticks:264,impact,study:[.12,.51,.97,1.49,1.96,2.60,2.97,3.26,3.68,4.11,4.48,4.94]}

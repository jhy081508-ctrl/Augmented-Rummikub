// A pair of ink strokes is a graphic motif, never a player's secret number.
// Paper is hinged at the binding. Loose sheets bow and turn as they fall.
const {W,H,TAU,clamp,mix,ramp,ease,out,hit,bell,hash,frac,canvas,ctx,at,fade,fill,solid,
 grad,radial,path,shape,line,oval,glow,flare,edges,clipArt,sparks,nebula,atmosphere,legend}=require('./stage.cjs')
const {portrait,crop,colorize,curve,arc,strip,rayField,charge,bolt,stars,pulse}=require('./plates.cjs')
const {rotate,project,normal}=require('./space.cjs')
const {sin,cos,PI,abs,exp,pow}=Math
const mask='M305 0 L739 0 Q824 110 744 392 L747 436 L726 385 L704 490 L711 428 L670 544 L660 455 L652 475 L652 420 Q605 511 561 554 Q516 599 462 550 Q411 513 365 414 L379 530 L345 440 L349 462 Q191 195 305 0Z'
const shoulders='M381 400 L662 402 L672 528 Q729 551 754 620 L771 639 Q825 643 845 667 L868 691 L862 679 L1024 718 L1024 785 L0 785 L95 742 L219 696 L282 673 L352 570 L401 532Z'
const book='M145 742 L150 735 L597 591 L614 600 L664 759 L730 748 L755 768 L151 783Z'
const fringe='M384 0 Q383 189 564 337 Q479 314 452 272 L466 302 Q382 236 361 149 L371 250 L404 354 L385 334 L341 276 L362 317 L327 229 L359 19Z'
const hairTip='M590 2 L658 0 Q695 76 616 202 Q563 272 564 329 L552 317 Q566 284 626 171 Q687 43 590 2Z'
const ink='#270c15'
function page(g,x,y,z,w,h,angle,pitch,roll,phase,lit){
  const pts=[]
  for(let j=0;j<9;j++){
    let u=j/8-.5,row=[]
    for(let sign of [-1,1]){
      const pos=rotate([u*w,sign*h*.5,h*.19*sin(u*5+phase)+sign*h*.09*u],angle,pitch,roll)
      row.push(project([pos[0]+x,pos[1]+y,pos[2]+z],512,288,700))
    }
    pts.push(row)
  }
  for(let i=0;i<8;i++){
    const [a,b]=pts[i],[c,d]=pts[i+1]
    const body=lit?grad(g,...a,...b,'#e09c85','#8c4651','#3e1424'):grad(g,...a,...b,'#511e32','#190916','#120510')
    shape(g,[...a,...b,...d,...c],body)
    line(g,...a,...c,.93,lit?'#ffdcb6':'#bb1833')
    if(lit)for(let f=2;f<7;f+=2){
      const ab=[mix(a[0],b[0],f/8),mix(a[1],b[1],f/8)],cd=[mix(c[0],d[0],f/8),mix(c[1],d[1],f/8)]
      line(g,...ab,...cd,.48,'#4d243466')
    }
  }
}
function passage(g,t,front,force=0){
  let list=[]
  for(let i=0;i<40;i++){
    let v=hash(i*41+60),side=i%2===0?-1:1
    let z=444+v*1593-force*280
    if(z<212||front!==(z<713))continue
    let h=38+hash(871+i)*65
    let u=frac(hash(341+i)+t*(.18+.095*v))
    let x=side*(.21+.61*hash(i*11+87))*z+86*sin(t+i+u*3)+side*force*118
    if(front&&t>3.8&&side===1)x+=205
    if(front&&t>1&&t<2.6)x+=side*72
    list.push({i,z,h,x,y:z*(u-.48)*1.14-142*force})
  }
  for(let {i,z,h,x,y} of list.sort((a,b)=>b.z-a.z)){
    let a=t*(1+hash(40+i))+i
    page(g,x,y,z,h*.69,h,a*2,a*.4,sin(a*.8)*.93,a*4,cos(a*2)>.25)
  }
}
function feather(g,x,y,length,angle,blue=false){
  at(g,x,y,length/296,angle)
  for(let side of [-1,1]){
    const color=blue?'#100c1d':side<0?'#9b142b':'#580822'
    shape(g,'M-5 -30 C-10 -110 -84 -144 0 -296 Q37 -246 38 -151 Q39 -110 0 -49Z',color)
    for(let i=0;i<49;i++){
      const u=i/48,yy=-60-218*u,reach=side*(16+27*sin(u*PI))*(1-u*u)*(.75+.25*hash(i+17))
      const xx=-10*sin(u*PI)
      const ink=side===1||blue?'#150613':'#530717'
      shape(g,[xx,yy,xx+reach*.7,yy-13,xx+reach,yy-32-24*u,xx+reach*.68,yy-16,xx,yy+3],ink)
      if(i%4===0)line(g,xx,yy,xx+reach,yy-27,.83,side<0?'#ff465487':'#af293968')
    }
  }
  curve(g,'M0 0 Q-27 -156 0 -292',2.3,blue?'#930e36':'#e8575a')
  g.restore()
}
function city(g,t,clouds,x,y,moon){
  fill(g,grad(g,0,0,0,535,'#12091c','#5e092b','#f13a46','#290922'))
  glow(g,x,y,moon*2.1,moon*2,'#dd1233',.65)
  oval(g,x,y,moon,moon,radial(g,x-61,y-71,moon*1.5,'#ffd3b8','#ec5851','#d01e41'))
  atmosphere(g,clouds,t,'#ed2b4a',.68,-.08)
  for(let j=0;j<3;j++){
    let px=-34
    for(let k=0;k<35;k++){
      const id=k+j*63
      const w=24+hash(id+928)*65,xx=px+12*sin(t*.84+j)
      const py=(390+68*j)-hash(id*7+6)*146+.018*(xx-526)
      const fillInk=['#411131','#260d27','#0e0715'][j]
      fill(g,fillInk,xx,py,w+2,H-py)
      if(k%2===0)fill(g,fillInk,xx+w*.35,py-29,w*.34,31)
      if(k%4===0)line(g,xx+11,py,xx+11,py-89,1.8,fillInk)
      for(let f=0;f<19;f++){
        if(hash(f*65+id)<.4)continue
        fill(g,f%2?'#ffb48996':'#d6394b9b',xx+5+(f%3)*(w-11)/3,py+8+12*Math.floor(f/3),4,3)
      }
      px+=w
      if(px>1050)break
    }
  }
}
function eyes(g,t,px,side,v,heat){
  at(g,px,293,side,0)
  g.save()
  g.clip(path('M-51 5 Q14 -28 51 -9 Q35 24 -49 20Z'))
  if(v<1){
    fill(g,'#a48c86',-63,-37,133,82)
    const d='M-49 8 Q14 '+(15-47*v)+' 51 -9 Q28 '+(5+31*v)+' -49 8Z'
    g.clip(path(d));fill(g,'#fff0e8',-61,-44,127,87)
    oval(g,1,-2,23,20,'#21121a');oval(g,1,-3,19,18,'#d11620')
    oval(g,0,-5,11,12,'#0c0813')
  }
  glow(g,-1,0,61,34,'#ff0917',heat*(.45+.35*v))
  g.restore()
  if(v<.995)curve(g,'M-49 8 Q14 '+(22-53*v)+' 51 -9',3.6,ink)
  if(v>.3){
    oval(g,-7,-1,3.2,2.55,'#fff6ce')
    flare(g,-6,0,166,'#ff1a25',heat*1.2,-.15)
  }
  g.restore()
}
function master(g,t,m,x,y,scale,angle,light,smile){
  const breath=sin(3.52*t+.8),nod=bell(t,1.08,1.54,2.43)
  at(g,x,y,scale,angle)
  g.translate(-512,-290)
  at(g,513,562+3*breath,1,.017*breath);g.translate(-513,-562)
  g.drawImage(m.shoulders,0,0);g.restore()
  at(g,511,477-3*breath+8*nod,1,.024*breath+.041*(1-smile)-.023*nod);g.translate(-511,-477)
  g.drawImage(m.head,0,0)
  const v=ease(t,1.09,1.36)*(1-.98*bell(t,3.91,4.02,4.14))
  // The jaw line stays fixed while the corners of the smile lift.
  oval(g,518,462,86,24,'#d9c3b8')
  let mid=471+5*smile,s=456-8*smile
  let lip='M448 '+s+' Q471 454 508 465 Q524 467 545 462 Q585 '+(s+4)+' 592 '+s+' Q558 '+mid+' 516 '+(mid+3)+' Q477 '+(mid-4)+' 448 '+s+'Z'
  shape(g,lip,'#37232a','#1c111b',1.8)
  fade(g,ease(smile,.39,.72))
  shape(g,'M466 '+(s+9)+' Q517 479 570 '+(s+9)+' Q520 '+(479+3*smile)+' 466 '+(s+9)+'Z','#fff1e8')
  g.restore()
  eyes(g,t,420,-1,v,light)
  eyes(g,t,611,1,v,light)
  at(g,392,103,1,.017*sin(5*t-.41)+.02*bell(t,1.18,1.66,2.51));g.drawImage(m.locks,-392,-103);g.restore()
  at(g,650,18,1,-.019*sin(5*t-1.04));g.drawImage(m.tip,-650,-18);g.restore()
  g.save();g.clip(path(mask))
  fill(g,grad(g,515,160,520,523,'#04041573','#16021823','#260b1959'),174,0,680,590)
  g.restore()
  for(let side of [-1,1])glow(g,513+side*96,293,121,51,'#ff121a',light*.58,-.08*side)
  g.restore()
  const z=out(t,2.93,3.71)
  at(g,565,634,1,-.18*z+.022*breath)
  g.drawImage(m.book,-565,-634-74*z);g.restore()
  g.restore()
}


// Draw the bound volume in perspective. The nib and its trail both live
// on the curved paper surface, even when the camera tilts down the spine.
function journal(g,t,open,pan,roll,dist,phase=0){
  const proj=(u,v,turn=0,depth=0)=>{
    const z=20*cos(Math.PI*u/377)+depth+abs(u)*sin(turn)
    const q=rotate([cos(turn)*u,v,-z],-.12+.22*pan,-.41+.25*pan,roll)
    return project([q[0]-pan*149,q[1]+16,q[2]+dist],512,299,710)
  }
  function leaf(side,ang,layer,color,ruled){
    let p=(u,v)=>proj(u*side,v,ang,layer)
    const top=[],btm=[]
    for(let i=0;i<=20;i++){
      top.push(p(351*i/20,-219))
      btm.push(p(351*i/20,219))
    }
    const p1=p(0,0),p2=p(347,0)
    const tone=color||grad(g,...p1,...p2,'#6c3c4c',[.1,'#d99a82'],[.33,'#ffe4bf'],[.85,'#f7b885'],'#8c3d44')
    shape(g,top.concat(btm.reverse()).flat(),tone,'#300814',1.6)
    if(ruled){
      for(let i=-7;i<=7;i++){
        const pts=Array.from({length:16},(_,j)=>p(21+20*j,i*24-3))
        strip(g,pts,i===-7?.94:.48,'#6037398d')
      }
      for(let i of [42,44])line(g,...p(i,-189),...p(i,196),.83,'#a53142b5')
      for(let i=0;i<34;i++){
        let x=58+hash(i+156)*244,y=(Math.floor(hash(i+193)*15)-7)*24-7
        if(side>0&&y>-94&&y<87)continue
        let end=Math.min(x+3+hash(i+972)*22,314)
        line(g,...p(x,y),...p(end,y-2),1.5,'#3604178a')
      }
    }
  }
  for(let s of [-1,1]){
    for(let j=-3;j<=0;j++){
      leaf(s,0,j*6,j===-3?'#19081a':j===0?null:'#c78779',j===0)
    }
  }
  for(let i=0;i<5;i++){
    let v=ease(open,.08*i,.65+.08*i)
    if(v>0&&v<1)leaf(1,PI*v,4+i,null,abs(v-.5)>.12)
  }
  if(!phase)return
  const u1=ease(phase,.07,.441),u2=ease(phase,.571,.95)
  // Tapered strokes trace a non-numeric emblem and a diagonal seal.
  let nib
  for(let i=0;i<2;i++){
    const r=i?u2:u1,pts=[]
    if(i&&r===0)continue
    const pos=v=>i?proj(90+221*v,78-153*v+17*sin(v*PI),0,2):
       proj(49+231*v+12*sin(v*PI*5),-96+146*v+16*sin(v*PI*4),0,2)
    for(let k=0;k<=62;k++)pts.push(pos(k/62*r))
    nib=pos(r)
    if(r>0){
      strip(g,pts,v=>10.5*pow(sin(PI*v),.62),i?'#940c1c':'#1e0915')
      strip(g,pts,v=>3.5*sin(PI*v),i?'#ff4045':'#110d1b')
      for(let n=0;n<37;n++){
        const f=hash(n+152)
        if(f>r)continue
        const [x,y]=pos(f),s=hash(n+309)
        oval(g,x+26*sin(n)*s,y+36*cos(n)*s,.4+s**3*3.3,.5+s**3*3.6,i?'#820d16':'#1e0915')
      }
    }
  }
  if(nib){
    // Track the nib between strokes in page space. No ink is deposited
    // while the wrist carries it back to the start of the red stroke.
    const travel=ease(phase,.441,.571)
    const lift=sin(PI*travel)+ease(phase,.95,1.06)
    if(travel>0&&travel<1)nib=proj(280-190*travel,50+28*travel,0,2)
    const x=nib[0],y=nib[1]-67*lift
    const f=.44+.29*phase+.05*sin(phase*18)+.16*lift
    glow(g,x+23+34*lift,nib[1]+21,95+25*lift,16+11*lift,'#5f2027',.51-.27*lift,.46,'source-over')
    at(g,x,y,1.14,f)
    feather(g,0,-97,456,.04,true)
    shape(g,'M0 0 L-18 -50 L-12 -82 L13 -82 L18 -50 Z',grad(g,-16,0,19,0,'#852f29','#ffcca3','#fdf5be','#6b311e','#26091c'),'#160718',2)
    line(g,0,0,0,-46,1.6,ink);oval(g,0,-46,3.5,5,ink)
    for(let i=0;i<4;i++)fill(g,i%2?'#fbc487':'#742537',-14,-89-5*i,28,4)
    g.restore()
    flare(g,x,y,138,'#fa1c33',(.64+.23*sin(phase*24))*(1-.84*lift),-.1)
  }
}
function seal(g,t){
  const u=t-3.75
  if(u<-.08||u>.67)return
  const r=out(u,-.08,.42)
  fade(g,1-ease(u,.09,.47))
  for(let k=0;k<100;k++){
    const a=k*2.4,d=70+hash(k+813)*790,w=1+27*hash(k+678)**4
    const x=518+cos(a)*r*d,y=270+sin(a)*r*d*.72
    at(g,x,y,1,a)
    oval(g,0,0,w*(2.6-1.56*r),w*.56,k%4?'#160713':'#dd1536')
    g.restore()
  }
  g.restore()
  for(let s of [-1,1]){
    let v=out(u,s===1?-.07:-.02,.08)
    at(g,512,296,1,.42*s)
    fade(g,1-ease(u,.05,.3))
    shape(g,[-710,0,0,-26*v,1410*v-708,0,-81,16*v],'#f2273a')
    line(g,-710,0,1410*v-708,0,5,'#ffefce')
    g.restore();g.restore()
  }
}
// Keep the journal independent of the following portrait.
function opening(g,t,clouds){
  city(g,t,clouds,491,170,111+19*t)
  passage(g,t,false)
  const z=out(t,.02,1.12)
  journal(g,t,ease(t,.06,1.12),0,-.24+.36*z,1760-966*z)
  passage(g,t,true)
  feather(g,148+33*cos(4*t),96+t*336,352,.91+.98*t)
  feather(g,938-65*t,631-590*t,326,-.77+t*1.3,true)
  if(t>.79)page(g,-324+(t-.79)*3020,0,290,323,405,.23,.04,-.12,t*5,false)
  solid(g,'#12040e',1-ease(t,0,.2))
}
async function build(restored){
  const img=restored?.portrait??await portrait('light'),clouds={map:nebula(39)}
  const m={head:crop(img,mask),shoulders:crop(img,shoulders),tip:crop(img,hairTip),locks:crop(img,fringe),book:crop(img,book)}
  return (g,t)=>{
    const impact=hit(t,3.75,9)
    if(t<1.04){
      opening(g,t,clouds)
    }else if(t<2.51){
      const z=out(t,1.04,1.55),rush=ease(t,1.81,2.59)
      city(g,t,clouds,421,243,179)
      passage(g,t,false)
      master(g,t,m,505-174*rush,228+44*rush,.91+.41*z+1.76*rush,.094*(1-z)-.04*rush,
        .33+.53*hit(t,1.39)+.64*rush,.14+.5*rush)
      passage(g,t,true,rush)
      flare(g,644+122*rush,232,420,'#e21d43',hit(t,1.4,4),-.045)
      solid(g,'#140612',1-ease(t,1.04,1.21))
      solid(g,'#ff1022',rush*.21,'lighter')
    }else if(t<3.82){
      fill(g,grad(g,80,0,939,550,'#22081a','#92243f','#130717'))
      const v=out(t,2.51,3.46),s=ramp(t,2.59,3.78)
      journal(g,t,1,.13+.89*v,.11-.48*v,694-292*v,(t-2.55)/1.08)
      solid(g,'#ad0026',.14+.28*s,'multiply')
      if(t<2.76)solid(g,'#fffad4',hit(t,2.51,21))
      edges(g,556,283,.94)
    }else{
      const z=out(t,3.81,4.42)
      city(g,t,clouds,366,212,184+14*z)
      passage(g,t,false,1-z)
      glow(g,666,323,496,451,'#e80d26',.53)
      master(g,t,m,682+34*z,219+20*z,1.32-.37*z+.043*(t-4.53),-.046+.1*z,.62,1)
      passage(g,t,true,(1-z))
      feather(g,36+51*sin(t*.91),292+(t-4)*219,365,-.39+sin(t*1.77)*.95,true)
      feather(g,419+103*sin(t),15+(t-3.84)*203,181,.96+.91*sin(3*t))
      feather(g,1039,542+sin(t*2)*146,221,-.22-.48*sin(3*t))
      glow(g,161,284,482,477,'#080617',.96,0,'source-over')
      flare(g,818,240,333,'#fe191c',.51+.18*sin(t*7),-.05)
    }
    seal(g,t)
    solid(g,'#ffddaf',impact*.52,'lighter')
    sparks(g,t,227,67,.95,'#f4372f',.73,impact*.39)
    edges(g,543,256,.82)
    legend(g,t-4.04,257,304,'최후의 한 줄','야가미 라이토',58,'#fe123a','#ffac89')
    solid(g,'#10030b',ease(t,5.17,5.5))
  }
}
module.exports={build,opening,feather,page,ticks:264,impact:180/48,study:[.19,.56,.86,1.16,1.48,2.06,2.43,2.67,2.96,3.34,3.6,3.75,3.91,4.25,4.77,5.16]}

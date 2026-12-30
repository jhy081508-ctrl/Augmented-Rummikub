// Brass astrolabe in an azure nebula. Teeth, orbit tracks and glass shards
// share a camera. The shatter is evaluated backwards when time turns.
const {W,H,TAU,clamp,mix,ramp,ease,out,hit,bell,hash,frac,canvas,ctx,at,fade,fill,solid,
 grad,radial,path,shape,line,oval,glow,flare,edges,sparks,noise,fbm,nebula,atmosphere,legend}=require('./stage.cjs')
const {portrait,crop,colorize,curve,arc,strip,rayField,charge,bolt,stars,pulse}=require('./plates.cjs')
const {rotate,project,normal}=require('./space.cjs')
const {PI,abs,sin,cos,exp,sqrt}=Math
const ink='#061022',aqua='#63fff6',old='#734129',brass='#ffd476'
const body='M126 576 L254 532 L351 451 L377 382 L431 354 L476 275 L555 206 L639 165 L702 166 L670 274 L636 310 Q663 380 638 476 L811 553 L757 576Z'
const head='M370 157 C407 155 478 264 530 172 Q458 159 473 78 L508 34 L511 70 Q537 -2 598 0 Q631 3 642 40 L657 24 Q692 9 700 43 Q732 55 758 32 L751 65 Q786 38 818 75 Q801 167 692 187 L649 151 L583 228 L519 267 L474 249 L386 219Z'
const left='M284 249 L326 259 L359 239 L371 289 L418 304 L478 252 L534 249 L457 338 L356 415 L320 431 L331 393 L375 307 L328 295 L283 293Z'
const right='M644 195 L694 165 L742 224 L816 178 L842 178 L839 119 L813 90 L828 79 L862 109 L842 63 L853 54 L895 112 L878 28 L905 29 L927 96 L963 76 L962 34 L979 34 L980 99 L931 131 L892 176 L887 211 L949 309 L958 422 L862 389 L742 308 L680 291 L638 248Z'
const beard='M239 228 Q233 118 386 117 L429 142 Q477 206 522 203 L575 157 L614 183 Q582 189 541 250 Q390 263 365 192 L389 143 Q274 103 239 228Z'
const sash='M20 471 L82 460 L224 454 L432 416 Q495 396 696 499 L734 518 L749 521 L818 503 L779 536 L612 571 L386 448 L227 496 L125 551Z'
const nums=['XII','I','II','III','IV','V','VI','VII','VIII','IX','X','XI']
const point=(a,r)=>[r*cos(a),r*sin(a)]
function brassTone(p,n,cool=false){
  return cool?grad(p,-n,-n,n,n,'#12a6b7','#bdffff','#186386','#64fbff','#136c8c','#b1ffff'):
    grad(p,-n*.71,-n,n*.71,n,'#8e4222','#ffec91','#fff7db','#a75323','#fbd975','#66341e','#ffbe51')
}
function ring(p,r,w,c){arc(p,0,0,r,r,0,0,TAU,w,c)}
function gear(p,x,y,k,a,teeth,cold=false,slant=1){
  at(p,x,y,k,0,k*slant)
  p.rotate(a)
  const tone=brassTone(p,131,cold),d=cold?'#073a54':old
  const outer=[],ringWidth=83
  for(let i=0;i<teeth;i++)for(let [u,r] of [[0,108],[.08,125],[.45,125],[.54,108]])outer.push(...point((i+u)*TAU/teeth,r))
  const rim=path(outer)
  rim.moveTo(ringWidth,0)
  rim.arc(0,0,ringWidth,0,-TAU,true)
  p.save();p.translate(3,5)
  p.fillStyle=ink;p.fill(rim,'evenodd')
  p.restore()
  p.fillStyle=d;p.fill(rim,'evenodd')
  p.strokeStyle=tone;p.lineWidth=2.2;p.stroke(rim)
  ring(p,96,13,tone);ring(p,89,2,ink)
  for(let i=0;i<7;i++){
    at(p,0,0,1,TAU*i/7)
    shape(p,[17,-12,90,-7,89,7,16,12],tone,d,1.3)
    line(p,33,0,79,0,1.7,d)
    oval(p,96,0,3,3,ink)
    p.restore()
  }
  oval(p,0,0,27,27,d,tone,5)
  oval(p,0,0,14,14,ink,tone,1.6)
  p.restore()
}
function dial(g,angle,rev,quiet=false){
  const tone=brassTone(g,225)
  oval(g,0,0,247,247,radial(g,0,0,247,'#0b5365','#043447','#05182b','#030c1a'),tone,9)
  ring(g,237,1.7,brass);ring(g,231,3.2,tone)
  ring(g,208,1.7,'#37b3b7');ring(g,148,2.7,tone);ring(g,141,.9,brass)
  for(let i=0;i<120;i++){
    let q=point(i*TAU/120,226),v=point(i*TAU/120,i%10===0?199:i%2===0?211:219)
    line(g,...q,...v,i%10===0?4.3:i%2?1.2:2,i%10===0?'#fff6b9':tone)
  }
  g.font='bold 37px "Georgia",serif';g.textAlign='center';g.textBaseline='middle'
  for(let i=0;i<12;i++){
    at(g,0,0,1,i*PI/6)
    g.fillStyle='#edd595';g.fillText(nums[i],0,-176)
    shape(g,[0,-158,-4,-148,0,-139,4,-148],'#ffe5a3')
    g.restore()
  }
  if(!quiet){
    gear(g,-66,-47,.402,-angle*.66,21)
    gear(g,52,12,.76,angle*.33,39,true)
    gear(g,-60,56,.31,-angle*.89,16)
    gear(g,22,-84,.164,-angle*1.64,9)
    ring(g,113,1,'#ffe1a16c')
    for(let i=0;i<12;i++){
      const a=i*TAU/12+angle*.041
      line(g,...point(a,129),...point(a+PI*.77,129),.88,'#65eeff87')
    }
  }
  for(let [a,r,w,c] of [[angle*.0833,136,13,tone],[angle,191,9,tone],[rev,208,3,aqua]]){
    at(g,0,0,1,a)
    shape(g,[0,58,-w*1.3,34,-w*.38,20,-w*.43,-r*.69,-w*1.35,-r*.76,0,-r,w*1.35,-r*.76,w*.44,-r*.69,w*.38,20,w*1.3,34],c,ink,1.6)
    line(g,0,32,0,-r*.81,Math.max(1,w*.21),'#fff3bf')
    if(w>5)shape(g,[0,-r*.71,-w*.47,-r*.75,0,-r*.84,w*.47,-r*.75],ink)
    if(w===3)flare(g,0,-r,116,aqua,.92,.13)
    g.restore()
  }
  oval(g,0,0,19,19,tone,ink,3)
  oval(g,0,0,12,12,ink,'#f8db75',1.4)
  oval(g,0,0,6,6,aqua)
  glow(g,0,0,52,52,'#3bded7',.83)
}
function orbit(g,t,x,y,r,a,b,roll,fore,cool=false){
  const projectAt=(angle,rad)=>{
    let [u,v,w]=rotate([cos(angle)*rad,sin(angle)*rad,0],a,b,roll)
    return [x+u*905/(w+905),y+v*905/(w+905),w]
  }
  for(let i=0;i<112;i++){
    const q=i*TAU/112+t*.28,p=projectAt(q,r),n=projectAt(q+TAU/112,r)
    if(fore!==(p[2]<0))continue
    const [px,py]=p,[nx,ny]=n,w=1.98*905/(p[2]+905)
    line(g,px,py,nx,ny,w*2.9,cool?'#0b5978':'#7b482c')
    line(g,px,py,nx,ny,w,cool?'#8dffff':'#ffe5a7')
    if(i%4===0){
      let [u,v]=projectAt(q,r-10)
      line(g,px,py,u,v,1.6,cool?aqua:brass)
    }
    if(i%28===0){
      const k=6.5*w
      oval(g,px,py,k,k,radial(g,px-k*.32,py-k*.44,k*1.31,'#fffff3',cool?'#26e1ed':'#ffc54b',cool?'#102342':'#43191d'))
      flare(g,px,py,k*6,cool?aqua:'#ff9124',.6)
    }
  }
}
function cosmos(g,t,m,beat){
  fill(g,radial(g,537,277,626,'#126377','#06253a','#030919','#060717'))
  atmosphere(g,m.mist,t,'#23bccc',.64,.28)
  stars(g,t,194)
  for(let i=0;i<8;i++){
    const x=hash(124+i)*1432-253,y=hash(352+i)*730-74
    fade(g,.27+.18*beat)
    gear(g,x+sin(t*.38+i)*68,y,.48+hash(177+i)*1.34,.16*t*(i%2?1:-1)+i,19+i,i%3===2)
    g.restore()
  }
  glow(g,524,284,552,364,'#00b9d2',.58+.19*beat)
}
function dialGlass(g,t,x,y,r,force){
  if(force<.001)return
  for(let i=0;i<78;i++){
    const rad=187*sqrt(hash(547+i))+27,a=i*2.4
    const depth=hash(165+i),s=7+21*hash(15+i)
    const xx=cos(a)*rad*(1+force*(.6+depth*1.4)),yy=sin(a)*rad*(1+.83*force)-force*146+force*force*115
    const zz=730-553*force*depth
    const pts=[[0,-1.4,.1],[1,-.6,-.1],[.4,1.7,.06],[-.76,.23,-.05]].map(p=>{
      const [u,v,w]=rotate(p,t*.51+i+force*5,force*7+i*.42,a+force*2)
      return [xx+u*s,yy+v*s,zz+w*s]
    })
    const n=normal(...pts.slice(0,3)),reflect=abs(n[0]*.45+n[1]*.72+n[2]*.5)**4
    const q=pts.map(p=>project(p,x,y,730*r))
    fade(g,clamp(force*6)*(.65+reflect*.33))
    shape(g,q.flat(),grad(g,...q[0],...q[2],'#d3fffa','#39caf073','#1039555d',reflect>.18?'#fff5be':'#47cbd6a9'),'#88fcff',.93)
    line(g,...q[0],...q[1],1.7,'#fffdc9')
    if(reflect>.46)flare(g,...q[0],58,aqua,reflect,.45)
    g.restore()
  }
}
function caster(g,t,m,x,y,k,roll,call,light,close=false){
  at(g,x,y,k,roll)
  g.translate(-587,-143)
  const lift=sin(4*t),wind=sin(4*t-.46)
  if(close)g.drawImage(m.soft,-204,-115,1352,762)
  at(g,555,304,1,.05*lift)
  g.drawImage(m.left,-555,-304)
  glow(g,-226,-24,106,115,'#0bfeff',.68)
  g.restore()
  g.drawImage(m.body,0,0)
  at(g,599,192,1,.037*lift+.059*call)
  g.translate(-599,-192)
  shape(g,'M587 19 Q613 -13 668 30 Q643 32 677 36 Q702 35 720 15 Q711 46 765 36 Q793 59 793 82 L727 172 L637 143 L575 57Z',grad(g,556,52,768,125,'#092c4e','#103e62','#0b7c91'))
  g.drawImage(m.head,0,0)
  at(g,588,167,1,.063*wind+.087*call)
  g.drawImage(m.beard,-588,-167)
  g.restore()
  glow(g,590,137,38,18,'#67fbff',.16+.19*light,-.41)
  flare(g,597,134,103,aqua,.19+.34*light,-.41)
  g.restore()
  at(g,446,419,1,-.058*sin(4*t-1.08)-.021*call)
  g.drawImage(m.sash,-446,-419)
  g.restore()
  at(g,657,227,1+call*.22,-.085*lift+.147*call)
  g.translate(-657,-227)
  orbit(g,t*2,906,121,136,.88+.13*lift,.25,-.32,false,true)
  g.drawImage(m.right,0,0)
  orbit(g,t*2,906,121,136,.88+.13*lift,.25,-.32,true,true)
  charge(g,t,904,99,145,light*.86,'#10faff',81)
  glow(g,908,106,130,118,'#20dbff',.62+.28*light)
  // Hand-driven arcs overlap as the discharge travels. Stagger them
  // around the dial instead of flicking the entire aura at once.
  if(light>.19)for(let i=0;i<4;i++){
    const a=t*.8+i*TAU/4,v=.49+.4*sin(t*8+i)**2
    const cycle=t*6.5+.27*i,seed=Math.floor(cycle),u=ease(cycle-seed,0,1)
    for(let j=0;j<2;j++){
      fade(g,ease(light,.19,.56)*light*v*(j?u:1-u))
      bolt(g,912,101,a,137+47*v,seed+j+i*161,1.6,'#fafddf','#1896f1')
      g.restore()
    }
  }
  g.restore();g.restore()
}
function spindle(g,t,x,y,r,phase,angle,rev,lean=1,quiet=false){
  for(let front of [false,true]){
    orbit(g,t*1.3,x,y,r*311,.98+.23*sin(phase),.53,phase,front)
    orbit(g,-t*1.2,x,y,r*294,-1.23,.22,-.92-phase*.67,front,true)
    if(!front){
      at(g,x,y,r*lean,.09*cos(phase),r)
      dial(g,angle,rev,quiet)
      g.restore()
    }
  }
}
async function build(restored){
  const src=restored?.portrait??await portrait('zilean'),m={src,mist:{map:nebula(33)}}
  m.soft=canvas();const p=ctx(m.soft)
  p.drawImage(src,0,0);p.globalCompositeOperation='destination-in'
  fill(p,radial(p,502,288,515,'#ffffff',[.42,'#ffffffa9'],'#ffffff00'))
  fill(p,grad(p,0,0,0,576,'#ffffff00',[.14,'#ffffff'],[.72,'#ffffff'],'#ffffff00'))
  for(let [key,d] of Object.entries({head,body,left,right,beard,sash}))m[key]=crop(src,d)
  return (g,t)=>{
    const impact=hit(t,140/48,7)
    cosmos(g,t,m,impact)
    if(t<1.16){
      const s=out(t,.03,.97),turn=ease(t,.76,1.23)
      const r=.63+.31*s+turn*.54
      spindle(g,t,509,286,r,-.33+1.16*s,2.91+2.16*t,4.06+9*t,.29+.71*s)
      for(let side of [-1,1]){
        gear(g,512+side*(395+turn*227),268+side*189,1.84-side*.39,t*1.21*side,31,side<0)
      }
      rayField(g,t,519,268,turn*.61,'#8bffef',134,72)
      solid(g,'#040919',1-ease(t,.01,.31))
    }else if(t<2.304){
      const s=out(t,1.16,1.87),v=out(t,1.83,2.31)
      const light=ease(t,1.54,2.21)
      const k=1.66+.87*(1-s)+.27*v
      caster(g,t,m,521-245*s-177*v,191+17*s+22*v,k,.08-.1*s-.057*v,v,light,true)
      solid(g,'#0f9ccc',hit(t,1.16,8)*.57,'lighter')
      rayField(g,t,711,238,.35*light,'#fff5c0',164,73)
      glow(g,704,214,332,316,'#25bfff',.37*light)
      solid(g,'#dffff9',ease(t,2.22,2.37)*.93,'lighter')
    }else if(t<3.56){
      // Ease through the rewind, then let the second hand pass and
      // spring back to its detent. Keep the fastest turn legible.
      const s=ease(t,2.304,2.96)
      const v=bell(t,2.304,2.56,140/48)
      const f=out(t,2.97,3.66)
      const after=t-140/48
      const angle=3*TAU*(1-s),sec=angle*1.5+PI/6-.27*impact*sin(34*after)
      const x=504+3*sin(31*after)*impact,y=288+5*sin(37*after)*impact
      spindle(g,t,x,y,1.3-.58*s+.36*f,5.57*(1-s)+f*.32,angle,sec,1-v*.33)
      dialGlass(g,2.4+v*.28,x,y,1.65,v)
      rayField(g,-t*2,x,y,.51*v,'#6bfffc',275,137)
      pulse(g,t-140/48,x,y,'#bafff8',921)
      solid(g,'#afefff',impact*.6+hit(t,2.304,9)*.72,'lighter')
    }else{
      const s=out(t,3.56,4.12)
      const x=678+19*s,y=263
      at(g,x,y,1.53-.55*s+.03*sin(t*3),.09-.1*s)
      dial(g,.25*(1-s),PI/6+.64*(1-s),true)
      g.restore()
      orbit(g,t,x,y,312,.96+.11*sin(t*2),.34,.26*t,false)
      glow(g,x,y,385,396,'#12d4dc',.65)
      caster(g,t,m,x,177+12*s,1.36-.4*s+.019*(t-4.07),-.12+.15*s,.34-.21*s,.53)
      orbit(g,t,x,y,312,.96+.11*sin(t*2),.34,.26*t,true)
      gear(g,23,544,1.32,.32-t*.72,27,true)
      gear(g,145,-28,1.14,.41+t*.38,24,false)
      glow(g,219,279,494,352,'#050719',.96,0,'source-over')
      solid(g,'#ffdc92',hit(t,3.56,13)*.74,'lighter')
    }
    sparks(g,t,512,78,.69,'#74fbfe',.72,impact)
    edges(g,532,283,.73)
    legend(g,t-3.68,258,298,'시간의 특이점','질리언',55,'#15d8ff','#ffd98a')
    solid(g,'#02091a',ease(t,4.72,5))
  }
}
module.exports={build,ticks:240,impact:140/48,study:[.15,.43,.77,1.07,1.29,1.72,2.05,2.28,2.4,2.55,2.81,2.98,3.31,3.78,4.28,4.73]}

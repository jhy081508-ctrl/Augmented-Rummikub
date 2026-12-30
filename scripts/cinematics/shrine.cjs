// Shrine. Three depth planes for the seal, a moving eye socket with an
// independently tracked iris, and a spatial cut across the outgoing picture.
const {
  W,H,TAU,clamp,mix,ramp,sm,ease,out,hit,bell,hash,frac,canvas,ctx,art,at,fade,fill,solid,
  grad,radial,path,shape,line,oval,glow,flare,edges,clipArt,sparks,nebula,atmosphere,legend
}=require('./stage.cjs')
const {makeDomain,petals}=require('./domain.cjs')
const {cos,sin,PI,abs}=Math
const dark='#290419'
function iris(g,x,y,r,t,power){
  at(g,x,y,r)
  oval(g,0,0,1,1,radial(g,0,.49,1.18,'#ffa27f','#ff3b42','#9c031f','#340317','#080215'),'#210416',.08)
  for(let i=0;i<35;i++){
    let a=i*TAU/35+.06*sin(t*5),l=.61+.33*hash(i+3)
    line(g,.42*cos(a),.42*sin(a),l*cos(a),l*sin(a),.025,i%3?'#3f0417aa':'#ffac78b0')
  }
  oval(g,0,0,.31,.44,'#130312')
  oval(g,0,0,.72,.72,null,'#ffaf9160',.036)
  oval(g,.4,-.34,.2,.129,'#fff0d8')
  oval(g,.61,-.08,.063,.053,'#ffffff')
  glow(g,.42,-.36,1.7,.8,'#ff1234',power)
  g.restore()
}
function grin(g,pic,t){
  const open=out(t,.52,.809)-.34*ease(t,1,1.38)
  const power=hit(t,.606,5)+.48*open
  const m=ease(t,.19,.83)-.28*ease(t,.88,1.21)
  const focus=ease(t,.15,.75),push=ease(t,1.06,1.47)
  let scale=.722+.057*focus+.77*push
  const x=734-21*focus-187*push,y=171+7*focus+104*push
  at(g,x,y,scale,-.113+.053*focus+.058*push)
  g.translate(-796,-489)
  g.drawImage(pic,0,0)
  // The eyelid is painted over the supplied socket. A closed pose suppresses
  // every specular layer, including the glint already on the drawing.
  shape(g,'M604 524 C640 448 751 416 862 423 L993 417 Q974 504 895 568 Q792 586 648 569 L615 565Z',
    grad(g,748,430,770,577,'#470618','#9e3044','#7b1c35','#571125'))
  let lid='M632 554 Q686 '+(561-118*open)+' 793 '+(551-114*open)+' Q868 '+(539-117*open)+' 972 '+(446-18*open)+' Q924 550 865 564 Q775 584 661 563Z'
  if(open>.008){
    g.save();g.clip(path(lid))
    fill(g,radial(g,813,532,167,'#ffe5d5','#ffabb6','#9b344b','#501021'),595,386,411,216)
    const u=839-50*ease(t,.55,.81)+4*sin(t*8),v=467+24*ease(t,.44,.82)
    iris(g,u,v,36,t,power);g.restore()
    shape(g,lid,null,'#390715',4.2)
  }
  shape(g,'M619 568 Q684 '+(555-111*open)+' 793 '+(551-121*open)+' Q878 '+(543-121*open)+' 1004 '+(421)+' L970 '+(451-20*open)+' Q865 '+(554-114*open)+' 793 '+(564-123*open)+' Q674 '+(573-116*open)+' 619 568Z','#26030e')
  shape(g,'M664 570 Q795 597 886 559 Q824 589 664 570Z','#440819')
  if(!open)shape(g,'M625 558 Q826 604 980 437 Q881 568 781 575 Q662 583 625 558Z','#270313')
  glow(g,817,489,136,85,'#ff0e2b',.29*power)
  flare(g,807,481,160,'#ff2741',power*.91,-.035)
  // Animate the corner of the smile and the jaw independently.
  const lip='M196 704 Q250 672 308 733 Q376 795 480 809 Q562 819 622 808 Q785 785 846 752 L870 815 L823 875 L603 964 L498 973 L399 948 Q277 885 196 704Z'
  // A growing window in the actual inked smile reveals the tooth row.
  g.save()
  const mouthPath=path(lip)
  g.clip(mouthPath)
  fill(g,radial(g,464,809,372,'#ffc5b4','#ffaeab','#db6c78'),182,652,734,357)
  let smile='M221 '+(785-50*m)+' Q483 '+(934+13*m)+' 855 '+(814-12*m)+' Q647 '+(863+148*m)+' 490 '+(875+83*m)+' Q350 '+(860+81*m)+' 221 '+(785-50*m)+'Z'
  g.save();g.clip(path(smile));g.drawImage(pic,0,0);g.restore()
  shape(g,'M219 '+(786-51*m)+' Q483 '+(934+13*m)+' 858 '+(814-12*m),null,'#710c20',5)
  shape(g,'M215 '+(787-53*m)+' L284 '+(804-64*m)+' L241 '+(793-47*m)+' L325 '+(849-21*m)+'Z M858 '+(814-12*m)+' L772 '+(776+7*m)+' L824 '+(812-9*m)+' L771 '+(865-12*m)+'Z','#8b2030')
  g.restore()
  shape(g,'M210 729 L271 734 L342 777 Q464 837 640 805 Q451 855 210 729Z','#f99f994a')
  g.restore()
  fill(g,grad(g,0,0,W,0,'#0a010fff','#120313ef',[.41,'#20021766'],[.72,'#26001213'],[.937,'#27021572'],'#12010deb'))
  fill(g,grad(g,0,0,0,H,'#09031383','#18000a00','#25021027','#0c0112aa'))
  edges(g,x-145,y+30,.88)
  if(t<1.3){
    fade(g,1-ease(t,.96,1.26))
    legend(g,t-.13,229,324,'영역전개','',48,'#ff1d3a','#ffb6a7',true);g.restore()
  }
}
const {sealShot}=require('./seal.cjs')

// Settle on the supplied smile. The final shot is the untraced portrait.
// Edge feathering happens outside the eye and cheek, in the dark margin.
function finalPortrait(pic){
  const c=canvas(pic.width,pic.height),g=ctx(c)
  g.drawImage(pic,0,0)
  g.globalCompositeOperation='destination-in'
  fill(g,grad(g,0,0,210,0,'#00000000',[.19,'#00000031'],[.61,'#000000e2'],'#000000'),0,0,c.width,c.height)
  g.globalCompositeOperation='source-atop'
  fill(g,grad(g,0,0,0,1200,'#20011366','#39081820','#15021300','#14041420'),0,0,1200,1200)
  return c
}
function holdPortrait(g,portrait,t,x,y,s,angle,q){
  const settle=ease(q,.73,2.24)
  at(g,x+13,y+13+sin(t*3)*1.7,s*.523,angle-.064+.021*settle)
  g.translate(-555,-483)
  g.drawImage(portrait,0,0)
  const energy=.72+.29*sin(q*4.15)**2+.65*hit(q,.62,4.1)
  glow(g,791,490,162,72,'#ff1239',energy*.48,-.07)
  glow(g,786,490,33,31,'#c10829',energy*.55)
  flare(g,836,489,202,'#ff2545',energy,-.044)
  glow(g,835,487,27,12,'#ffbdc8',energy*.61,-.06)
  g.restore()
}
function divide(poly,cut,side){
  const d=p=>(p[1]-cut.y-cut.slope*(p[0]-512))*side
  const out=[]
  for(let i=0;i<poly.length;i++){
    const a=poly[i],b=poly[(i+1)%poly.length],u=d(a),v=d(b)
    if(u>=0)out.push(a)
    if((u>=0)!==(v>=0))out.push([mix(a[0],b[0],u/(u-v)),mix(a[1],b[1],u/(u-v))])
  }
  return out
}
function cleave(g,pic,t,cuts,release,span){
  let shards=[{poly:[[-32,-32],[W+32,-32],[W+32,H+32],[-32,H+32]],dx:0,dy:0,r:0}]
  for(let c of cuts){
    let q=t-c.time
    if(q<.044)continue
    let splits=[],k=out(q,.042,.163)
    for(let shard of shards)for(let side of [-1,1]){
      let poly=divide(shard.poly,c,side)
      if(poly.length>2)splits.push({poly,dx:shard.dx+side*k*c.direction*12,dy:shard.dy+side*k*(4+c.slope*c.direction*12),r:shard.r+side*k*.008})
    }
    shards=splits
  }
  let fly=ramp(t,release,release+span)
  for(let i=0;i<shards.length;i++){
    const shard=shards[i],p=shard.poly
    const x=p.reduce((u,v)=>u+v[0],0)/p.length,y=p.reduce((u,v)=>u+v[1],0)/p.length
    const a=fly**1.48*(.66+.78*hash(i+13)),angle=Math.atan2(y-288,x-512)
    at(g,x+shard.dx+850*a*cos(angle),y+shard.dy+740*a*sin(angle),1+a*.53,shard.r+(hash(i+89)-.5)*1.22*a)
    g.globalAlpha=clamp(1-fly**2)
    g.translate(-x,-y);let edge=path(p.flat())
    g.clip(edge);g.drawImage(pic,0,0)
    if(shards.length>1){
      shape(g,edge,null,grad(g,0,0,W,H,'#7e001e','#ffbd9f','#fff1e2','#b50028'),2.6+fly*6)
      if(fly)solid(g,'#fd1733',fly*.47,'lighter')
    }
    g.restore()
  }
  for(let c of cuts){
    let q=t-c.time
    if(q<0||q>.38)continue
    let u=ramp(q,0,.0833),x0=c.direction>0?-20:W+20,x1=mix(x0,W-x0,u)
    let y0=c.y+c.slope*(x0-512),y1=c.y+c.slope*(x1-512)
    const f=1-ease(q,.058,.34)
    fade(g,f)
    line(g,x0,y0,x1,y1,12,'#410016')
    g.shadowColor='#ff0a28';g.shadowBlur=16
    line(g,x0,y0,x1,y1,6,'#fa1234');line(g,x0,y0,x1,y1,2.8,'#fffbe4')
    g.shadowBlur=0
    glow(g,x1,y1,260,38,'#ff1536',.96,Math.atan(c.slope))
    flare(g,x1,y1,166,'#ff9b9c',1,Math.atan(c.slope))
    g.restore()
  }
}
const first=[{time:1.17,slope:-.38,y:272,direction:1},{time:1.26,slope:.58,y:259,direction:-1}]
const slices=[
  {time:2.27,slope:-.36,y:330,direction:-1},
  {time:2.38,slope:.63,y:233,direction:1},
  {time:2.47,slope:-.44,y:137,direction:1},
  {time:2.53,slope:.55,y:449,direction:-1},
  {time:2.58,slope:-.53,y:477,direction:-1},
  {time:2.64,slope:1.59,y:84,direction:1},
  {time:2.69,slope:1.54,y:521,direction:-1}
]
function slashWake(g,q){
  if(q<0||q>.9)return
  for(let i=0;i<62;i++){
    const angle=i*2.4+.27,t=ramp(q-.08*hash(i+4),0,.43+.35*hash(i+13))
    if(!t||t>=1)continue
    const r=48+(1-(1-t)**3)*(225+610*hash(i+311))
    const x=512+cos(angle)*r,y=282+sin(angle)*r*.71
    const s=3+22*hash(i+73)**3
    at(g,x,y,s,angle+q*2,s*cos(i+q*8));g.globalAlpha=1-t
    shape(g,[-1.1,-.05,.5,-.5,1.9,.16,-.2,.44],grad(g,-1.1,-.05,1.9,.16,'#10000b','#8b0b2a','#f71b48','#fff8df'))
    line(g,-1.1,-.05,.5,-.5,.09,'#ffe8b1')
    g.restore()
  }
}
// When repairing a private place, only the middle exposure needs new art.
// The original smile, text and last shot stay in the owner's existing film.
async function build(restored){
  const [grinning,praying]=restored?[null,restored.portrait]:await Promise.all([art('sukuna-grin'),art('sukuna')])
  const final=grinning&&finalPortrait(grinning),closeup=sealShot(praying)
  const outgoing=restored&&restored.picture(56/48)
  const clouds={map:nebula(144)},domain=makeDomain(clouds)
  const layer=canvas(),a=ctx(layer),single=canvas(),b=ctx(single)
  function opening(t){
    a.save()
    fill(a,'#110211')
    if(outgoing){
      // Continue the original camera push across the first two cuts.
      const pose=v=>{
        const move=ease(v,1.06,1.47)
        return [713-187*move,178+104*move,.779+.77*move,-.060+.058*move]
      }
      const [cx,cy,cs,angle]=pose(56/48),[x,y,s,r]=pose(t)
      at(a,x,y,s/cs,r-angle)
      a.drawImage(outgoing,-cx,-cy,W,H)
      glow(a,236-cx,330-cy,226,71,'#190517',ease(t,1.16,1.26),0,'source-over')
      glow(a,214-cx,330-cy,190,42,'#180416',ease(t,1.16,1.24),0,'source-over')
      a.restore()
    }else{
      grin(a,grinning,t)
      petals(a,t,.5,0,true,22)
    }
    a.restore()
  }
  return function draw(g,t){
    const impact=hit(t,2.792,6.8),q=t-2.792
    if(restored&&(t<1.281||q>=.15)){
      g.drawImage(restored.picture(t),0,0,W,H)
      return
    }
    if(t<1.56){
      opening(t)
      if(t<1.17)g.drawImage(layer,0,0)
      else{closeup(g,t);cleave(g,layer,t,first,1.281,.276)}
    }else if(t<2.27){
      closeup(g,t)
    }else{
      const move=out(q,.145,.99),drift=ease(q,1,2.2)
      const x=512-265*move+9*drift,y=295-4*move-20*impact
      const z=449+161*out(q,0,.85)+22*drift
      const ang=.105-.23*ease(q,0,1.57)
      domain(g,t,x,y,z,ang,.78+.18*move)
      petals(g,t,.97,move,false,13)
      if(t<3.08){
        b.save();closeup(b,t);b.restore()
        cleave(g,single,t,slices,2.708,.345)
      }
      slashWake(g,q+.035)
      if(q>=.15){
        const enter=out(q,.15,.88)
        const x=1259-526*enter-14*drift,y=255-42*enter+7*drift
        const s=1.49-.36*enter+.04*drift
        glow(g,x-34,y,392,336,'#fa0e28',.6)
        holdPortrait(g,final,t,x,y,s,-.038+.047*enter,q)
        fill(g,grad(g,0,0,W,0,'#00000c00','#0e011000','#49001917','#14001732'))
        fill(g,grad(g,0,0,0,H,'#0b021945',[.39,'#13011400'],[.67,'#2601151a'],'#050516a1'))

      }
      edges(g,566,264,.88)
      petals(g,t,1,move,true,6)
      sparks(g,t,4,78,.94,'#fd2852',.71,.03*move)
      glow(g,356,268,219,155,'#ff2032',.19)
      if(q>.29){
        glow(g,242,412,378,192,'#0a010f',.95,0,'source-over')
        glow(g,243,412,287,126,'#100213',.86,0,'source-over')
        legend(g,q-.298,251,416,'복마어주자','료멘 스쿠나',68,'#ff163e','#ffa597')
      }
      solid(g,'#ffc7a6',.63*impact,'lighter')
      flare(g,503,289,700,'#ff1937',impact,.04)
      if(restored&&q>.08){
        fade(g,ease(q,.08,.15))
        g.drawImage(restored.picture(t),0,0,W,H)
        g.restore()
      }
    }
  }
}
module.exports={build,ticks:240,impact:2.792,study:[.17,.53,.81,1.09,1.28,1.44,1.65,1.81,2,2.28,2.51,2.83,3.04,3.33,3.92,4.78]}

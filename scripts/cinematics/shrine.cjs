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
const handL='M378 675 L448 613 L462 590 L482 572 Q512 543 530 490 L534 442 L552 420 L570 353 L576 340 L584 310 Q591 298 601 312 L611 328 L616 369 L615 442 L627 675Z'
const handR='M611 369 L610 318 L619 303 Q632 283 650 303 L657 334 L668 342 L687 422 Q703 465 725 482 L732 529 L755 574 L775 600 L826 623 L857 675 L608 675 L612 470Z'
const coat='M43 708 L56 637 Q81 600 120 583 L140 518 L177 492 L228 455 Q251 441 311 433 L335 423 L358 377 Q336 369 354 335 Q367 288 475 301 L785 300 Q894 282 922 306 Q940 308 940 356 L954 402 L946 417 L964 448 Q1021 456 1046 503 L1049 528 Q1142 539 1159 598 L1164 711Z'
const headShape=`M404 -2 H848 Q839 33 834 55 L845 47 L834 85 L859 73 L842 106
  L856 102 Q839 139 806 130 L796 164 Q813 145 827 155 Q833 162 815 207
  Q815 239 796 296 Q791 312 767 304 Q758 342 743 365 L692 411
  Q622 466 604 445 L555 411 Q500 369 486 356 L472 306 Q440 307 437 300
  Q421 258 417 194 Q409 137 424 146 L443 173 L437 115 L416 112 L400 120
  L414 97 L392 82 L416 69 L404 57 L426 47 L400 27Z`
// The source portrait already has both temple markings and cheek contours.
// Only the small patch behind the moving fingers has to be reconstructed.
function skinPlate(pic,width,height,ox,oy,d,soft){
  const layer=canvas(width,height),p=ctx(layer),mask=canvas(width,height),m=ctx(mask)
  // Sample an unobscured part of this same cheek, including its paper grain.
  p.drawImage(pic,525,294,45,42,0,0,width,height)
  m.translate(ox,oy)
  m.filter='blur('+soft+'px)'
  for(let i=0;i<3;i++)shape(m,d,'#ffffff')
  p.globalCompositeOperation='destination-in'
  p.drawImage(mask,0,0)
  return layer
}
function separate(pic){
  return {
    art:pic,
    skin:skinPlate(pic,184,170,-524,-278,
      'M536 421 Q560 359 574 312 Q579 297 602 300 Q638 273 658 298 Q667 322 693 410 L614 462 Z',4),
    lids:skinPlate(pic,126,104,62,54,
      'M-43 -30 Q-20 -16 37 -7 Q41 1 46 16 Q32 33 -7 34 Q-46 32 -43 -30Z',2.9),
  }
}
function sealFace(g,plate,t,open,energy){
  const pic=plate.art
  g.save()
  g.clip(path(headShape))
  g.drawImage(pic,0,0)
  g.drawImage(plate.skin,524,278)
  shape(g,'M611 284 Q612 289 614 295 Q611 291 611 284Z M538 354 Q611 380 690 364 Q618 384 538 354Z','#69181b')
  fill(g,grad(g,580,78,610,435,'#29061835','#ff4c140c','#46021942'),390,0,483,460)
  for(let side of [-1,1]){
    const x=side<0?531:701
    at(g,x,238,-side,0,1)
    if(open<.99){
      const o=ease(open,.18,.95)
      const lid='M-40 '+(5-o*32)+' Q-11 '+(38-53*o)+' 39 '+(16-8*o)
      fade(g,1-ease(open,.69,.97))
      g.drawImage(plate.lids,-62,-54)
      glow(g,-4,7,54,25,'#952922',.24*(1-o),.21,'source-over')
      if(o>.03){
        g.save();g.clip(path(lid+' Q-10 49 -40 '+(5-32*o)+'Z'))
        g.scale(-side,1);g.drawImage(pic,-x,-238);g.restore()
      }
      shape(g,lid+' Q-9 '+(45-53*o)+' -42 '+(1-32*o)+'Z','#490c18')
      shape(g,'M-29 '+(-9-18*o)+' Q-9 '+(10-16*o)+' 23 6 Q-11 '+(13-16*o)+' -29 '+(-9-18*o)+'Z','#9b442ecf')
      g.restore()
    }
    const light=energy*ease(open,.53,.98)
    glow(g,0,1,36,27,'#ff1424',light*.73)
    glow(g,0,2,12,11,'#ef082f',light*.86)
    flare(g,4,-3,95,'#ff2042',light*1.11)
    g.restore()
  }
  g.restore()
}
function fingers(g,i){
  const d=i?handR:handL
  const tone=i?grad(g,622,377,752,582,'#ffbe7f','#fa864c','#cc432a'):grad(g,591,332,471,565,'#ffd287','#fa9755','#eb4929')
  g.save();g.clip(shape(g,d,tone,'#650f19',2.8))
  if(i){
    shape(g,'M613 381 Q628 351 647 365 L655 403 L686 476 L722 508 L780 614 L655 608 L610 565Z','#e27545')
    shape(g,'M610 401 L632 492 Q637 555 657 576 L705 647 L625 635 L601 649Z','#aa221c')
    shape(g,'M611 381 Q618 359 641 366 L651 411 L675 492 L701 523 L732 559 L797 610 L826 619 L845 657 Q721 656 692 634 L656 582 L635 506 L627 431Z',grad(g,654,384,717,584,'#ffbd75','#ff9551','#ed4c2b'),'#781a18',1.65)
    shape(g,'M650 306 L657 340 L650 336 L645 318 L646 305Z M644 365 L649 399 L640 393 L637 376 L639 364Z','#761325')
    shape(g,'M718 602 L758 621 L804 629 L765 627Z M703 485 L721 497 L716 497Z M709 494 L719 500 L722 504Z','#82211c')
    shape(g,'M613 380 Q619 364 634 365 L644 375 L641 367 Q621 357 613 380Z','#ffe7ac')
  }else{
    shape(g,'M571 387 Q582 351 605 366 L614 381 L610 450 L596 549 L554 640 L465 614Z',grad(g,580,365,516,548,'#ffbf76','#fb9e56','#f76733'),'#792318',1.7)
    shape(g,'M613 376 Q608 444 579 544 L541 631 L617 655 L633 396Z','#b6221e')
    shape(g,'M579 346 L582 312 L590 306 L591 331 L586 340Z M578 401 L578 373 L586 366 L586 399Z','#801327')
    shape(g,'M478 594 Q528 522 533 484 Q526 557 507 564Z M548 475 L558 452 L549 491Z M455 619 L479 606 L502 615 L478 609Z','#8a1b1b')
    shape(g,'M579 363 L567 407 L541 463 L525 512 L540 440 L560 411 L570 363Z','#ffda89')
  }
  shape(g,'M535 628 Q594 643 606 635 L615 675 L608 634 Q626 619 695 638 L762 653 L689 646 L625 638 L612 682 L603 642Z','#790e17')
  g.restore()
}

function seal(g,plate,t,x,y,s,join,energy,open,angle){
  const pic=plate.art
  at(g,x,y,s,angle);g.translate(-615,-238)
  const breath=sin(5*t)*3
  at(g,616,426+breath,1+.012*cos(5*t),angle*-.28);g.translate(-616,-426)
  clipArt(g,pic,coat)
  shape(g,'M329 446 L358 377 Q336 369 354 335 Q377 298 474 301 L775 299 Q903 278 928 311 L955 402 L945 417 L961 448 Q970 478 905 516 L842 555 L590 554 L372 486Z',grad(g,372,307,829,541,'#ee211e','#be0c1b','#980415','#5d0613'),'#330317',2)
  shape(g,'M353 338 Q396 310 481 321 L513 336 L745 318 Q944 289 912 349 Q883 379 759 399 L498 397Z','#750416')
  shape(g,'M354 339 Q447 462 719 403 L867 377 Q692 436 579 461 Q407 418 354 339Z','#ce0e19')
  shape(g,'M435 410 L567 502 L431 457 L472 479 L405 450 L503 510Z M858 515 L946 417 L943 441Z','#5f031b')
  shape(g,'M754 402 Q903 384 922 329 L929 346 Q919 378 844 390Z M372 316 L404 308 L481 307 L424 313Z','#ff593aa8')
  shape(g,'M447 685 L455 595 Q496 542 509 506 L538 411 L561 363 L647 359 L689 424 L744 535 L769 611 L852 685Z','#190612')
  shape(g,'M494 367 L662 354 L791 336 L740 480 L670 540 L525 507Z',grad(g,615,381,618,533,'#7a0211','#dd0c17','#530417'))
  shape(g,'M398 392 Q452 467 572 486 L592 527 Q437 482 398 392Z M638 469 L774 439 L838 389 L775 446 L692 493Z','#810211')
  g.restore()
  at(g,617,243-12*join+10*(1-open)+breath,1.01,angle*.2+.012*cos(t*4));g.translate(-616,-238)
  sealFace(g,plate,t,open,energy)
  // Locks sweep in opposite directions with the wind from the first cut.
  for(let i=0;i<10;i++){
    let q=i/9,side=i<5?-1:1,root=431+q*365,base=48+34*abs(q*2-1),dx=side*(24+39*hash(i+5))+8*sin(t*6+i),dy=64+88*hash(i+75)
    shape(g,'M'+(root-25)+' '+(base-36)+' Q'+(root+dx*.61-22)+' '+(base-65)+' '+(root+dx)+' '+(base-dy)+' Q'+(root+dx*.53+14)+' '+(base-42)+' '+(root+15)+' '+base+'Z',grad(g,root,base,root+dx,base-dy,'#be151c00','#a91220','#ef4843'))
    shape(g,[root,base-17,root+dx*.61+8*side,base-.67*dy,root+dx*.54,base-.61*dy],'#ff997251')
  }
  g.restore()
  // The left and right hands pivot independently at the wrist. They meet
  // at the index pads and continue together on a single plane.
  let settle=14*hit(t,1.96,12)
  for(let i=0;i<2;i++){
    let side=i?1:-1
    at(g,614+side*((1-join)*42-1.1*join),674+(1-join)*84+settle+breath*.5,1,side*(1-join)*.185)
    g.translate(-614,-674)
    fingers(g,i)
    shape(g,i?'M613 318 Q635 271 653 315 L660 340 L686 421 Q702 461 725 482 L731 518':'M454 607 Q512 546 530 490 L534 442 L553 412 L572 348 L584 310 Q599 292 610 327',null,'#6e1720',1.6)
    g.restore()
  }
  flare(g,614,343+settle,184,'#ff3351',hit(t,1.96,7)*.9)
  g.restore()
}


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
async function build(){
  const [grinning,praying]=await Promise.all([art('sukuna-grin'),art('sukuna')])
  const final=finalPortrait(grinning),sealPlate=separate(praying)
  const clouds={map:nebula(144)},domain=makeDomain(clouds)
  const layer=canvas(),a=ctx(layer),single=canvas(),b=ctx(single)
  function closeup(g,t){
    fill(g,radial(g,510,216,633,'#ff3432','#b80c33','#2a0218','#040111'))
    atmosphere(g,clouds,t,'#c32342',.79,-.2)
    for(let i=0;i<17;i++){
      const x=frac(hash(i+245)+t*.024)*1440-200
      const size=8+38*hash(i+71)
      shape(g,[x,600,x+325,-50,x+325+size,-50,x+size,600],i%2?'#25031b9c':'#100412dd')
    }
    petals(g,t,.88,0,false,12)
    const meet=out(t,1.52,1.96),power=hit(t,1.96,8)+out(t,1.85,2.18)*.68
    const z=1.51+.57*ease(t,1.48,2.16)-.44*out(t,2.16,2.72)
    seal(g,sealPlate,t,508+7*sin(5*t),232+58*meet-53*ease(t,2,2.4),z,meet,power,1-bell(t,1.46,1.79,1.98)*.93,-.065+.079*meet)
    fill(g,grad(g,0,0,0,H,'#1600196e','#27021917','#41072042','#100113aa'))
    solid(g,'#150314',.42-.36*meet+.38*bell(t,1.52,1.81,2))
    glow(g,512,434,427,76,'#ec1029',.83*hit(t,1.96,7))
    petals(g,t,.78,0,true,6)
    edges(g,515,252,.87)
  }
  return function draw(g,t){
    const impact=hit(t,2.792,6.8),q=t-2.792
    if(t<1.56){
      a.save()
      fill(a,'#110211')
      grin(a,grinning,t)
      petals(a,t,.5,0,true,22)
      a.restore()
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
    }
  }
}
module.exports={build,ticks:240,impact:2.792,study:[.17,.53,.81,1.09,1.28,1.44,1.65,1.81,2,2.28,2.51,2.83,3.04,3.33,3.92,4.78]}

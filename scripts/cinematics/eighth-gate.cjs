// Eighth Gate. The eyes, jaw and brows are keyed independently of the camera.
// Coordinates for the face and the dragon are half-scale drawing units.
const {
  W,H,TAU,clamp,mix,ramp,sm,ease,out,hit,bell,hash,frac,canvas,ctx,art,at,fade,fill,solid,
  grad,radial,path,shape,line,oval,glow,flare,edges,clipArt,sparks,fbm,noise,nebula,atmosphere,legend
}=require('./stage.cjs')
const {debris,kick}=require('./space.cjs')
const {sin,cos,abs,exp,PI}=Math
const INK='#340914'
const mirror=g=>{g.translate(960,0);g.scale(-1,1)}
const brow='M451 332 Q401 319 362 272 Q325 229 314 184 L314 213 L286 184 Q280 155 258 141 L265 174 L236 143 L242 194 L221 175 Q239 252 284 282 Q331 328 398 361 L439 372 Q450 352 451 332Z'
const mask='M207 177 L235 77 L278 102 L309 37 L365 60 L418 11 L463 53 L505 39 L532 69 L606 27 L667 75 L692 50 L737 131 L750 216 Q788 234 752 328 L708 396 L687 384 L660 456 L633 549 L595 588 L536 648 Q514 668 480 666 Q440 669 422 647 L365 589 L317 526 L272 386 L245 396 L193 321 Q168 289 199 234Z'
const faults=[
  [[331,133],[336,184],[343,215],[345,243],[357,264]],
  [[382,155],[392,194],[401,255],[414,280],[423,324]],
  [[537,147],[529,191],[513,246],[520,257],[514,326]],
  [[657,135],[651,179],[639,204]],
  [[266,271],[274,330],[299,413],[312,443],[333,455],[317,490],[327,538]],
  [[392,401],[375,419],[363,449],[337,463],[323,501]],
  [[694,260],[703,307],[670,352],[643,369],[600,390],[622,415],[640,469],[633,528]],
  [[642,391],[658,412],[667,450],[653,495]],
  [[357,512],[344,550],[349,577],[366,598]],
  [[545,570],[544,607],[519,652]],[[418,573],[427,615],[442,660]]
]
function crack(g,list,t,progress,s=1){
  if(progress<=0)return
  g.save();g.lineCap='round';g.lineJoin='round'
  let pieces=(list.length-1)*clamp(progress)
  for(let i=0;i<pieces;i++){
    let [x,y]=list[i],[u,v]=list[i+1],k=clamp(pieces-i)
    u=mix(x,u,k);v=mix(y,v,k)
    let mx=(x+u)*.5+(hash(x)-.5)*6,my=(y+v)*.5+(hash(y)-.5)*3
    let a=.51+.49*sin(t*11+i*3+x)**2
    let r=s*(2+3*hash(i+x))*a
    let d='M'+x+' '+y+' L'+mx+' '+my+' L'+u+' '+v
    shape(g,d,null,'#550812',r*1.95)
    g.shadowColor='#ff471c';g.shadowBlur=14*s
    shape(g,d,null,'#ff5827',r*1.25)
    g.shadowBlur=4;shape(g,d,null,'#ffdb7a',r*.69);g.shadowBlur=0
    shape(g,[x,y,mx-1.9*s,my,u,v,mx+1.9*s,my+1.6*s],'#fff6b4')
    glow(g,mx,my,27*s,30*s,'#ff4923',a*.71)
  }
  g.restore()
}
function eye(g,open,power,t){
  // A lid follows the upper contour. The hot core is clipped inside the opening.
  shape(g,'M267 262 Q363 246 451 336 L437 371 C408 401 329 415 287 352 Z',
    grad(g,310,284,349,392,'#72202c','#832730','#ae4242','#ca594900'))
  const low='Q354 389 331 363 Q323 354 319 326'
  const aperture='M319 326 Q'+(323+20*open)+' '+(352-17*open)+' '+(331+24*open)+' '+(361-21*open)+' Q'+(354+21*open)+' '+(387-40*open)+' 410 '+(371-open*5)+' '+low+'Z'
  shape(g,aperture,'#3c101d','#390b1b',3.3)
  if(open>.035){
    shape(g,aperture,grad(g,342,322,357,377,'#fb905b','#fff7c9','#fffef1'))
    glow(g,364,353,88,48,'#ff7a42',open*.56,.18)
  }
  at(g,452,354,1,-.126*(1-open)+.013*sin(t*9));g.translate(-452,-354)
  shape(g,brow,grad(g,273,170,395,357,'#441121','#b4262c','#ed3c2c','#ad2726'),INK,1.5)
  shape(g,'M236 143 L266 180 L260 151 Q291 209 304 225 L294 193 Q346 280 424 332 L457 326 Q368 312 317 178 L312 220 L283 180 L254 141 L264 170Z','#5c1126b0')
  shape(g,'M248 218 Q279 274 336 302 Q383 338 445 355 L438 371 Q369 340 321 309 Q264 265 248 218Z',
    grad(g,264,222,412,365,'#ff462400','#ff7337aa','#ffae6dd9'))
  shape(g,'M287 183 Q293 228 315 231 L303 218 Q299 192 287 183Z','#f6432b')
  g.restore()
  shape(g,'M315 356 Q341 403 413 378 Q352 400 315 356Z','#5d1528')
  if(open>.01){
    const e=power*open
    glow(g,360,355,125,69,'#ff582b',.62*e,.25)
    glow(g,363,353,61,26,'#ffdeb9',.83*e,.35)
    flare(g,365,355,186,'#ff723e',e*.85,0)
  }
}
function mouth(g,roar){
  const d=roar
  if(d<.012)return
  fade(g,ease(d,.01,.22))
  const bottom=576+48*d
  shape(g,'M377 578 Q476 '+(587+84*d)+' 586 577 L569 '+bottom+' Q488 '+(bottom+33)+' 393 '+bottom+'Z','#6d1b23')
  let outline='M377 565 Q374 537 391 519 C427 517 490 537 561 518 Q585 512 584 557 L575 '+bottom+' Q482 '+(bottom+10)+' 387 '+bottom+'Z'
  g.save();g.clip(shape(g,outline,'#220814','#3a0712',4))
  oval(g,482,bottom-5,74,32,'#73202b');oval(g,485,bottom-10,51,22,'#bf3d40')
  shape(g,'M376 517 L591 509 L580 544 L561 543 L551 555 L541 545 L531 550 L504 548 L489 552 L471 549 L456 552 L430 547 L416 554 L409 543 L383 540Z','#ffe0c5','#5c2226',1.5)
  at(g,0,bottom-575);shape(g,'M376 551 L402 542 L411 555 L425 547 L448 551 L460 548 L481 551 L500 547 L536 551 L550 546 L558 554 L567 542 L587 549 L597 599 L361 598Z','#efb1a4','#501221',1.6);g.restore()
  g.restore();g.restore()
}
function mane(g,t,heat){
  // Each flame is anchored to the skull. Successive points trail the root.
  for(let band=0;band<3;band++)for(let i=0;i<24;i++){
    let f=i/23,s=f*2-1,seed=i+band*51,x=480+s*(262-16*band),y=194+s*s*103+18*band
    let a=sin(t*6+seed*2.4),b=sin(t*9+seed*3.8)
    let len=(136+hash(seed+54)*175+44*heat)*(1-band*.24)+16*a-68*s*s
    let w=22+hash(seed+55)*27,dx=s*(60+54*hash(seed+27))+a*28
    let tip=x+dx+b*14,py=y-len
    let d='M'+(x-w)+' '+y+' C'+(x-w-35*a)+' '+(y-.42*len)+' '+(tip-19)+' '+(py+58)+' '+tip+' '+py+
      ' Q'+(tip-4+22*b)+' '+(py+57)+' '+(x+dx*.69+9)+' '+(y-.46*len)+
      ' L'+(x+dx*.66+w)+' '+(y-.61*len)+' Q'+(x+w+12*b)+' '+(y-.29*len)+' '+(x+w)+' '+y+'Z'
    const layers=[['#ffdf7f','#ff3924','#8b0d29'],['#ff5d28','#bd122a','#460d1c'],['#ff3728','#911125','#330a18']]
    shape(g,d,grad(g,tip,py,x,y,...layers[band]))
  }
}
function shoulders(g,t,heat){
  for(let s=0;s<2;s++){
    g.save();if(s)mirror(g)
    shape(g,'M481 345 L326 335 Q198 306 127 349 L60 387 Q-61 383 -116 467 L-202 862 L492 877 L492 557Z',
      radial(g,216,455,433,'#f27054','#b33231','#501021','#170315'),'#6c1a21',1.2)
    shape(g,'M194 393 Q226 519 385 655 L293 496 L293 421 L321 376 Q96 431 43 552 L106 417 Q168 356 270 361Z','#7b1426')
    shape(g,'M248 404 Q275 581 478 691 L452 764 L293 623 Q127 579 23 645 Q133 541 246 582 L186 487 L273 562Z','#3608199c')
    shape(g,'M316 358 Q255 303 153 355 Q95 388 108 412 Q152 379 211 383 L183 405 Q249 362 316 358Z',grad(g,189,342,250,366,'#ff965e','#e6543b','#92202c'))
    shape(g,'M-65 484 Q-27 384 107 390 Q69 408 35 455 Q48 415 61 411 Q-19 435 -65 484Z','#ff9e68a3')
    shape(g,'M411 703 L151 655 L349 672 L388 692 L482 700Z',INK)
    crack(g,[[63,409],[85,486],[127,517],[147,563],[195,574],[229,645],[298,674]],t,heat,1.8)
    crack(g,[[241,359],[215,416],[226,491],[268,562],[291,611]],t+.28,heat,1.3)
    g.restore()
  }
}
function head(g,face,t,open,power,roar){
  mane(g,t,power)
  // Lower extension under the original cropped chin.
  g.save();g.clip(path(mask))
  fill(g,grad(g,0,552,0,675,'#df644e','#bb3b34','#641421'),90,-30,810,720)
  const scale=face.width/1920
  const original=()=>g.drawImage(face,6*scale,6*scale,1908*scale,1178*scale,3,3,954,589)
  original()
  // Clear the embedded foreground rock on the left. Only the animated
  // particles cross the face, never a stationary copy of that fragment.
  g.save();g.clip(path('M125 35 H316 L309 220 L302 278 L332 337 L315 401 L255 427 L156 483Z'));mirror(g);original();g.restore()
  shape(g,'M334 562 L366 592 L428 635 L469 640 L548 622 L628 558 L579 652 L472 719 L372 664Z',grad(g,435,572,459,651,'#8a212900','#761c2a'))
  fill(g,grad(g,0,582,0,601,'#b0383000','#bf4838'),332,582,295,23)
  fill(g,grad(g,250,0,715,0,'#8b14213b','#d6272300','#3d001443'),100,82,780,614)
  shape(g,'M204 279 L191 61 L729 44 L724 213 L666 145 Q583 152 478 189 Q383 151 303 144 L273 213Z',
    grad(g,470,8,480,183,'#730b25','#ec271f','#8e1123'))
  for(let j=0;j<faults.length;j++)crack(g,faults[j],t,clamp(power*1.5-.35*hash(j+8)),.96)
  mouth(g,roar)
  for(let s=0;s<2;s++){
    g.save();if(s)mirror(g);eye(g,open,power,t+.04*s);g.restore()
  }
  shape(g,'M447 331 Q455 346 438 373 L480 367 L522 373 Q501 354 511 339 L523 370 L481 359 L448 367 Z','#742022')
  // Receding hairline, with a hard broken rim against the face.
  shape(g,'M210 207 Q209 161 196 98 L228 126 Q196 52 226 8 L251 86 Q279 7 260 -18 L307 59 Q306 10 356 -46 L369 28 Q416 4 397 -31 L435 15 L472 -77 L487 -9 L521 -45 L533 37 Q610 -6 600 -72 Q648 -10 625 53 L681 -4 L678 49 L707 23 Q704 93 749 227 L733 248 L713 182 L708 218 L659 136 L623 139 L639 132 Q574 142 529 167 L546 151 L478 185 L471 171 L471 179 Q397 151 311 133 L317 149 L290 127 L259 207 L247 197 L249 252 Z',
    grad(g,481,41,480,197,'#f52c21','#ed2522','#6a1324'))
  shape(g,'M304 131 Q370 140 471 178 L462 167 L478 182 Q510 162 545 150 L528 166 Q568 143 646 131 L627 138 L660 135 L705 209 L662 125 Q591 102 535 134 L544 113 Q505 128 478 156 Q411 122 352 112 L372 125Z','#8b1022')
  for(let i=0;i<20;i++){
    const x=246+i*24,y=134-abs(10-i)*4,dx=(i-10)*6+11*sin(t*6+i),dy=95+hash(i+25)*110
    shape(g,[x,y,x+dx*.57-15,y-dy*.53,x+dx,y-dy,x+dx*.41+13,y-dy*.46],grad(g,x,y,x,y-dy,'#9e0f2200','#ed37265b','#ffc35eaf'))
  }
  g.globalCompositeOperation='multiply'
  fill(g,grad(g,474,175,487,656,'#feccbd','#ffc3af','#f3a48f','#bd746d'),100,0,760,720)
  fill(g,radial(g,480,346,431,'#ffffff','#ffebe0','#b26574','#381432'),97,0,790,707)
  g.restore()
  // Plumes above the receding hairline move with the hot air.
  for(let i=0;i<15;i++){
    const seed=i+353,x=252+32*i,f=(i-7)/7,base=158-49*hash(seed)-Math.abs(f)*13
    const dx=60*f+18*sin(t*6+i),w=26+12*hash(seed+124),h=95+93*hash(seed+72)+17*sin(t*7+i)
    shape(g,`M${x-w} ${base} Q${x-w*1.12} ${base-h*.55} ${x+dx-28} ${base-h*.73} L${x+dx-13} ${base-h*.66} Q${x+dx-5} ${base-h*.85} ${x+dx} ${base-h} C${x+dx+14} ${base-h*.64} ${x+w} ${base-h*.55} ${x+w} ${base}`,grad(g,x,base,x+dx,base-h,'#bf0a1600',[.47,'#f4211acd'],'#ffbb5c'))
  }
  shape(g,'M246 388 L272 375 L312 512 L366 587 L425 646 Q446 671 493 666 Q527 665 544 642 L633 550 L693 376 L709 392',null,'#4c1026',3)
  if(power>.02)for(let x of [360,600]){
    glow(g,x,353,138,59,'#ff5227',open*power*.52)
    glow(g,x,353,67,23,'#ffe2bb',open*power,Math.sign(480-x)*.29)
    flare(g,x,352,215,'#ff853b',power*open*.87)
  }
}


function vapor(){
  const tex=canvas(384,216),g=ctx(tex),pixels=g.createImageData(tex.width,tex.height)
  return function draw(dst,t,strength,cx,cy,w,foreground){
    if(strength<.01)return
    const k=tex.width/W,p=pixels.data
    let n=0
    for(let y=0;y<tex.height;y++)for(let x=0;x<tex.width;x++){
      let dx=(x/k-cx)/w,dy=(y/k-cy)/w
      let u=x*.017+Math.sin(y*.032+t*3)*.17,v=y*.011+t*1.26
      let f=fbm(u+noise(u*2+11,v)*.84,v+noise(u*2,v*2)*.63)
      let d=abs(dx+.115*sin(dy*4+12*f+t*2))
      let band=foreground?ease(d,.59,.98)+ease(dy,.71,1.3):1-clamp(abs(d-.83)*.56)
      let val=clamp((f*.9+noise(u*2.3,v*.85+t*.41)*.42-.48)*1.62+.22*dy)*clamp(band)
      p[n++]=255;p[n++]=20+val*val*144;p[n++]=18+val*val*48;p[n++]=255*val
    }
    g.putImageData(pixels,0,0)
    fade(dst,strength,'lighter');dst.drawImage(tex,0,0,W,H);dst.restore()
  }
}
function dragon(g,beast,t,power,yawn){
  // The dragon's mandible follows the upper plate, lagging behind the rush.
  g.save()
  g.clip(path('M0 0 H960 V540 H0 Z'))
  g.drawImage(beast,0,0,960,540)
  fill(g,grad(g,0,0,0,537,'#4e031f69','#56052825','#6b09263b','#100311be'),-5,-5,980,560)
  g.globalCompositeOperation='multiply'
  fill(g,'#ffb183',0,0,960,540)
  g.globalCompositeOperation='source-over'
  let jaw='M271 326 L315 340 Q436 476 681 351 L654 436 L601 '+(484+45*yawn)+' Q477 '+(543+96*yawn)+' 345 '+(487+57*yawn)+'Z'
  shape(g,jaw,radial(g,488,550,231,'#d13117','#6e0914','#170413','#0c030c'))
  for(let i=0;i<9;i++){
    let f=i/8,x=302+f*355,y=377+49*sin(PI*f),s=hash(i+70)
    shape(g,[x-19,y-13,x+12,y+17+(i===1||i===7?63:s*34),x+22,y-15],grad(g,x,y,x-10,y+66,'#56111f','#f35629','#ffd672'),'#ff73489c',1.3)
  }
  shape(g,'M265 302 Q328 312 334 368 Q364 396 410 396 Q456 391 468 382 Q535 424 605 388 Q654 360 682 309 L652 370 Q628 427 568 433 Q506 445 466 405 Q411 431 356 411 Q307 387 265 302Z',grad(g,490,324,482,432,'#390614','#7b1220','#280513'),'#fc6025',1.6)
  glow(g,481,544,217,145,'#ff320c',power*.71)
  for(let i=0;i<2;i++){
    let x=i?620:370,y=i?189:146
    let d=i?'M593 214 Q613 179 656 163 Q668 233 593 214Z':'M354 94 L398 174 Q328 210 354 94Z'
    shape(g,d,'#ffe481')
    glow(g,x,y,105,77,'#ff6413',power)
    glow(g,x,y,47,44,'#ffd343',power)
    flare(g,x,y,162,'#ff4f1c',power,.068)
    at(g,x,y,1,i?-.5:.55)
    shape(g,[-3,-19,2,3,-4,24,-7,4],'#d84b12')
    g.restore()
  }
  g.restore()
}
function wind(g,t,focus,y,scale,count,alpha){
  if(alpha<=.002)return
  fade(g,alpha,'lighter')
  for(let i=1;i<=count;i++){
    let a=i*2.3999+.09*sin(t+i*3),p=frac(t*1.64+hash(265+i)),r=scale*(.21+p*.94)
    let x=cos(a),v=sin(a)*.67,d=scale*(.25+hash(i*2)*.55),w=.5+hash(i*3)*2.6
    shape(g,[focus+x*r,y+v*r,focus+x*(r+d)-v*w,y+v*(r+d)+x*w,focus+x*(r+d)+v*w,y+v*(r+d)-x*w], i%4?'#ff552471':'#fff095ed')
  }
  g.restore()
}
function heatwave(g,x,y,t){
  if(t<0||t>.46)return
  for(let i=0;i<3;i++){
    let a=ramp(t-i*.044,0,.33),r=22+a*819
    fade(g,(1-a)*.7);oval(g,x,y,r,r*.8,null,i===1?'#fff3bb':'#ff7436',1+15*(1-a));g.restore()
  }
}
function hero(g,face,t,x,y,s,angle,open,power,roar){
  at(g,x,y,s,angle);g.translate(-480,-350)
  const breath=sin(t*4.1)
  const inhale=bell(t,.69,1.55,1.98),exhale=bell(t,1.82,2.23,2.55)
  at(g,480,374+6*breath-16*inhale+13*exhale,1+.02*breath+.034*inhale,-angle*.48);g.translate(-480,-350)
  shoulders(g,t,power);g.restore()
  const dip=bell(t,1.03,1.64,1.97)
  at(g,480,352+4*breath+9*dip-7*exhale,1,.012*breath-.017*dip);g.translate(-480,-350)
  head(g,face,t,open,power,roar);g.restore()
  g.restore()
}
async function build(restored){
  const [face,beast]=restored?[restored.portrait,null]:await Promise.all([art('guy'),art('guy-dragon')])
  const clouds={map:nebula(33)},smoke=vapor()
  const close=restored&&require('./gate-closeup.cjs').gatePortrait(face,smoke)
  return function draw(g,t){
    if(restored){
      if(t<2.48)return close(g,t)
      if(t>=3.125)return close(g,t,restored.picture(t))
      g.drawImage(restored.picture(t),0,0,W,H)
      return
    }
    const focus=ease(t,1.01,1.68),coil=ease(t,1.64,2.41),rise=ease(t,0,1.18)
    const blink=ease(t,1.12,1.42)-out(t,1.72,1.92)
    const ignite=out(t,1.73,2.19),impact=hit(t,3.125,7),rumble=hit(t,1.75,9)
    const roar=bell(t,1.93,2.39,2.75),rush=ramp(t,2.46,3.125)
    fill(g,radial(g,536,220,646,'#921227','#380619','#0b0310','#040108'))
    atmosphere(g,clouds,t,'#ed290f',.69,.02*sin(t))
    if(t<2.48){
      // A single damped recoil has the same phase at 24 and 48 Hz.
      const punch=ease(t,2.33,2.5),recoil=t-1.75
      const shake=rumble*11+roar*2
      const x=505+12*rise+sin(recoil*34)*shake
      const y=219+33*(1-rise)+46*focus-138*roar-sin(recoil*41)*shake
      const s=.754+.035*rise+1.04*focus-.44*coil+.76*punch,angle=-.024*rise+.05*focus-.105*coil
      const power=.18+.29*rise+.52*ignite-.14*blink
      glow(g,x,y,496,395,'#fa3a17',.62)
      smoke(g,t,.91,x,y,s*279,false)
      debris(g,t,false,punch,3,power)
      hero(g,face,t,x,y,s,angle,(1-blink)*(.35+.4*rise+.25*ignite),power,roar)
      smoke(g,t+.2,.73,x,y,s*274,true)
      const dusk=.61-.245*rise+.35*blink-.35*ignite
      solid(g,'#100414',dusk,'source-over')
      for(let side of [-1,1]){
        let a=side*118*s
        glow(g,x+a,y+a*angle+6*s,107*s,53*s,'#ff4925',(1-blink)*(.36+.45*ignite))
        flare(g,x+a,y+a*angle+4*s,225*s,'#ff5b21',(.23+.46*ignite+rumble)*(1-blink),angle)
      }
      sparks(g,t,22,175,1.4,'#ff5724',.68+.32*ignite,punch)
      debris(g,t,true,1.65*focus,3,power)
      edges(g,x,y,.97)
      if(t<1.33){
        fade(g,1-ease(t,.96,1.28))
        legend(g,t-.12,512,490,'사문개방','제8문',46,'#f7431b','#ffbe8d',true)
        g.restore()
      }
      wind(g,t,x,y,570,104,punch)
      solid(g,'#ffd797',.32*rumble+.71*punch,'lighter')
    }else if(t<3.125){
      let u=rush
      let z=Math.max(1.15,1.15+.34*out(u,0,.38)+.4*u*u)
      let cx=503+11*sin(u*9),cy=251+39*u
      at(g,cx,cy,z,-.13+.044*cos(t*12));g.translate(-483,-246)
      dragon(g,beast,t,1,u)
      g.restore()
      smoke(g,t,1,512,252,386,true)
      glow(g,508,419,324,179,'#ff4717',.75)
      wind(g,t,504,318,487,185,.84)
      kick(g,u,(x,y,s,angle)=>{at(g,x,y,s/294,angle);g.translate(-480,-350);head(g,face,t,1,1,.75);g.restore()})
      if(u>.821){
        const a=ease(u,.821,1),cx=338+135*a,cy=184+67*a
        glow(g,cx,cy,467*a,410*a,'#ff6717',.74)
        glow(g,cx,cy,409*a,354*a,'#ffe58a',a)
        wind(g,t,cx,cy,290,123,a)
        for(let i=1;i<=13;i++){
          let angle=i*2.399+sin(i)*.29
          at(g,cx,cy,1,angle)
          const len=150+470*hash(i+6)
          fade(g,a)
          shape(g,[0,0,99,-25,245,-12,len,-33,179,15,72,14],grad(g,0,0,len,0,'#fffbd8','#ffca6b','#ff710600'))
          g.restore();g.restore()
        }
      }
      sparks(g,t,51,153,2.2,'#ff7136',.96,1.2*u)
      debris(g,t,true,1.28*u,3,1)
      edges(g,512,310,.86)
      solid(g,'#ffe79d',.49*hit(t,2.48,17)+.57*ease(t,3.02,3.125),'lighter')
    }else{
      // Recoil settles on a two-plane portrait: red beast behind the title,
      // lit fighter on the right. Both retain independent breathing motion.
      let q=t-3.125,settle=out(q,0,.6)
      let x=717+114*impact-16*ease(q,.52,1.62)+14*impact*sin(q*98),y=268-47*impact+10*impact*cos(q*87)
      let s=.983+.43*impact+.014*sin(t*5)
      at(g,199+55*settle,214,.737+.16*impact+.017*sin(t*4),-.164);g.translate(-480,-245)
      dragon(g,beast,t,1,1);g.restore()
      fill(g,grad(g,0,20,0,433,'#22051698','#33031725','#120313c1','#090211'))
      glow(g,431,272,405,401,'#f43a14',.8)
      debris(g,t,false,1.55*settle,4,.77)
      smoke(g,t,.72,x,y,s*292,false)
      hero(g,face,t,x,y,s,-.096+.019*settle,1,.83+.12*cos(17*t),.44*impact)
      smoke(g,t,.61,x,y,s*348,true)
      atmosphere(g,clouds,t+4,'#ff451e',.34,.032)
      wind(g,t,x,y,446,110,impact)
      heatwave(g,517,301,q)
      sparks(g,t,6,163,1.2,'#ff5d1a',.97,settle*.52)
      debris(g,t,true,1.49*settle,1,.79)
      edges(g,568,281,.93)
      glow(g,174,451,447,282,'#06020e',.78,0,'source-over')
      glow(g,230,355,270,201,'#0b010b',.92,0,'source-over')
      legend(g,q-.125,241,369,'밤가이','마이트 가이',87,'#ff5426','#ffb16b')
      solid(g,'#ffdb95',impact*.86,'lighter')
    }
  }
}
module.exports={build,ticks:228,impact:3.125,study:[.22,.76,1.25,1.53,1.84,2.12,2.35,2.51,2.74,2.91,3.06,3.16,3.36,3.67,4.07,4.55]}

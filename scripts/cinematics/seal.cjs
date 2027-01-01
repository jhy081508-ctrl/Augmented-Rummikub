// The praying portrait is a single cel. Rig three planes from that same
// exposure. Paths are holdout mattes, never replacement hands or costume.
const {
  W,H,canvas,ctx,at,fade,fill,solid,grad,glow,flare,edges,path,shape,
  ease,bell,hit,mix,clamp,radial,
}=require('./stage.cjs')
const {reflection,flecks}=require('./portrait.cjs')
const {sin}=Math

const hands=path(`M318 578 C347 552 387 524 396 503 Q400 496 415 487
  C434 462 449 430 453 409 L455 381 Q456 372 466 361 L484 314
  Q487 295 492 292 L498 267 Q502 252 517 265 L521 270
  Q530 243 545 253 C561 257 557 267 561 286 Q567 298 570 319
  L581 354 Q597 397 618 412 L625 448 C648 512 664 517 703 533
  Q711 536 735 578Z`)
const seam='M522 239 L521 276 Q523 298 523 317 C518 342 523 364 522 390 Q515 445 520 497 L522 581'
const face=path(`M409 -3 H718 L711 54 728 40 721 77 736 73 Q710 91 710 112
  L690 115 674 160 692 131 Q700 124 710 133 L690 188 Q700 194 678 251
  Q673 265 653 260 C646 276 641 303 634 312 C614 330 545 382 525 382
  C496 381 445 331 420 308 Q412 300 403 260 Q388 253 378 257 Q358 221 361 193 C339 78 365 129 387 179
  L390 97 370 104 371 95 360 96 363 90 350 79 352 74 341 65 354 65 349 44 398 19 389 23Z`)
const coat=path(`M45 577 Q13 488 65 441 L117 445 Q127 381 209 379 L283 367
  L304 319 Q287 304 306 277 Q310 254 390 254 L510 266 653 254
  C784 243 792 250 802 287 L815 345 808 358 Q822 370 825 383
  C905 406 896 439 919 449 Q1014 470 981 522 L960 577Z`)
// One socket per side in face coordinates. Preserve the lower pair of eyes.
const eyes=[
  {x:453,y:203,side:1,mask:'M416 175 Q447 191 485 196 L496 221 Q480 230 448 232 Q408 227 416 175Z'},
  {x:598,y:203,side:-1,mask:'M641 177 Q610 190 571 196 L561 222 Q585 234 612 232 Q638 228 641 177Z'},
]

function isolate(pic,contour){
  const part=canvas(),g=ctx(part)
  g.clip(contour)
  g.drawImage(pic,0,0)
  return part
}

// Underpaint only pixels hidden by the source silhouette. Extend the
// neighbouring fabric into the tiny gap uncovered by a moving wrist.
function underpaint(src){
  const coatPlate=isolate(src,coat),g=ctx(coatPlate)
  const matte=canvas(),m=ctx(matte)
  for(const p of [face,hands])shape(m,p,'white','white',7)
  const a=m.getImageData(0,0,W,H).data,buf=g.getImageData(0,0,W,H),d=buf.data
  for(let y=244;y<H;++y){
    let l=522,r=522
    const at=x=>(y*W+x)*4
    while(l>0&&a[at(l)+3])--l
    while(r<W-1&&a[at(r)+3])++r
    for(let x=l+1;x<r;++x){
      const i=at(x),j=at(x<522?l-2:r+2)
      const shadow=.9-.56*ease(Math.min(x-l,r-x),0,46)
      for(let c=0;c<3;c++)d[i+c]=d[j+c]*shadow
    }
  }
  g.putImageData(buf,0,0)
  return coatPlate
}

// Register the ink on either cheek along a single continuous arc. Keep
// the original double markings, cheek colour, eyes, smile and fingers.
// Only the strip running from the ear down to the hand is affected.
function cheekPlane(plate){
  const p=ctx(plate),im=p.getImageData(0,0,W,H),src=im.data.slice()
  const ink=[
    [412,413.7,415.5,417.25,418.2,419.25,420,421,422,424.7,430.5,436,441,446.75,452,457.5,463,468.25,473.8,479.5,485],
    [644.6,642,640,639,638,636.3,635.1,633.6,632,630,627.5,625.75,620,614,607,600.8,594.5,588.5,583.5,577.5,571.5],
  ]
  for(let i=0;i<2;i++){
    const side=i===0?1:-1
    for(let y=256;y<355;y++){
      const h=y-255,j=Math.floor(h/5)
      const arr=ink[i],v=h/5-j,a=arr[j],b=arr[j+1]
      const p=(b-(arr[j-1]??a))*.5,q=((arr[j+2]??b)-a)*.5
      const from=a+v*(p+v*(3*(b-a)-2*p-q+v*(2*(a-b)+p+q)))
      const aim=arr[0]+side*(.31*h+.00332*h*h+.000010*h**3)
      const d=(aim-from)*ease(h,0,24)*(1-ease(h,77,99))
      const edge=mix(from-10.1*side,from-11.7*side,ease(h,35,78))
      for(let k=-34;k<41;k++){
        const x=Math.floor(from+d)+side*k
        const px=x-d*(1-ease(k,4,37))
        const f=Math.floor(px),u=px-f
        const a=(y*W+f)*4,b=(y*W+x)*4
        for(let c=0;c<4;c++)im.data[b+c]=mix(src[a+c],src[a+c+4],u)
        // The original outline is not parallel to its inner ink on either
        // side. Use the same half-pixel contour throughout the active arc.
        const coverage=ease(h,8,27)*(1-ease(h,76,97))
        const inside=(x-edge-d)*side
        if(inside<4){
          im.data[b+3]=mix(im.data[b+3],255*ease(inside,-.7,.7),coverage)
          const w=(1-ease(inside,1,3.5))*coverage
          for(let c=0;c<3;c++)im.data[b+c]=mix(im.data[b+c],[46,9,23][c],w)
        }
      }
    }
  }
  p.putImageData(im,0,0)
}

function prepare(pic){
  const src=canvas(),g=ctx(src)
  g.imageSmoothingQuality='high'
  g.drawImage(pic,0,0,W,H)
  // Separate values into a cool ink floor and a warm pool of lantern light.
  // Preserve the ink's texture, including the red linework in the shadows.
  const image=g.getImageData(0,0,W,H),d=image.data
  for(let i=0;i<d.length;i+=4){
    const r=d[i],v=d[i+1],b=d[i+2]
    d[i]=6+r*.94-v*.04
    d[i+1]=2+v*.72+b*.10
    d[i+2]=12+r*.115+v*.075+b*.81
  }
  g.putImageData(image,0,0)
  const head=isolate(src,face),fingers=isolate(src,hands)
  const left=isolate(fingers,path(seam+' H295 V239Z'))
  const right=isolate(fingers,path(seam+' H747 V239Z'))
  const back=canvas(),b=ctx(back)
  b.filter='blur(10px)';b.drawImage(src,-32,-20,1088,616)
  b.filter='none'
  fill(b,radial(b,519,202,570,'#27000bd5','#49021f88','#0c0013ca'))
  // Complete only the occluded patch between the two existing smile corners.
  // It is exposed for a fraction of a second as the real hands lift.
  const f=ctx(head)
  f.save()
  f.clip(face)
  f.clip(path('M463 339 Q477 303 493 263 Q496 246 509 246 L536 245 Q557 245 561 257 Q570 293 588 351 L522 407Z'))
  f.drawImage(src,437,253,43,36,456,242,138,169)
  fill(f,grad(f,510,250,511,391,'#a3211605','#dc464410','#5d0b2388'),453,242,153,174)
  shape(f,'M521 244 L522 259 524 244Z M460 305 C505 320 548 324 591 312 Q530 334 460 305Z','#56111d')
  shape(f,'M511 329 Q525 335 541 330 Q523 340 511 329Z','#80142062')
  shape(f,'M464 339 Q527 397 586 341 Q529 406 464 339Z','#53101a')
  f.restore()
  cheekPlane(head)
  const lids=eyes.map(({mask,x})=>{
    const layer=canvas(),m=ctx(layer)
    m.filter='blur(3.2px)'
    shape(m,mask,'white','white',6)
    m.filter='none'
    shape(m,mask,'white')
    m.globalCompositeOperation='source-in'
    m.drawImage(src,437,253,40,34,x-52,164,106,82)
    m.globalCompositeOperation='source-atop'
    fill(m,grad(m,x,177,x,237,'#540c2912','#ab3e3818','#76142930'),x-52,166,106,80)
    return layer
  })
  return {back,coat:underpaint(src),head,fingers,left,right,lids}
}

function gaze(g,plates,t,open,strength){
  for(const [i,{x,y,side}] of eyes.entries()){
    const v=clamp(open+i*.026*sin(Math.PI*open))
    if(v<.995){
      // Move the inked top lash over the unmodified eye. There is no
      // second copy of the sclera below the lid, even on the closed hold.
      const lid=mix(6,-25,v),k=mix(39,-9,v),end=mix(15,-3,v)
      at(g,x,y,side,0,1)
      fade(g,1-ease(v,.78,1))
      g.save()
      g.clip(path(`M-55 -47 H58 V${end} L41 ${end} Q-11 ${k} -37 ${lid} L-55 ${lid}Z`))
      g.scale(side,1)
      g.drawImage(plates.lids[i],-x,-y)
      g.restore()
      // Close the remaining slit completely on contact.
      if(v<.53){
        fade(g,1-ease(v,.26,.53))
        g.scale(side,1)
        g.drawImage(plates.lids[i],-x,-y)
        g.restore()
      }
      glow(g,-1,3,47,25,'#510720',.32,.08,'source-over')
      shape(g,`M-38 ${lid-5} Q-12 ${k-1} 41 ${end} Q-11 ${k+6} -38 ${lid-5}Z`,'#3a0b18')
      shape(g,`M-32 ${lid-11} Q-11 ${k-10} 28 ${end-5} Q-12 ${k-8} -32 ${lid-11}Z`,'#6b0f2260')
      g.restore();g.restore()
    }
    const a=strength*ease(v,.51,.96)
    reflection(g,x,y,9,t,'#ff102b',a,.04*side)
    glow(g,x+side*2,y,66,22,'#fb0225',a*.32,side*.11)
  }
}

function sealShot(pic){
  const plates=prepare(pic)
  return function closeup(g,t){
    const bow=bell(t,1.27,1.79,2.16),join=ease(t,1.34,1.94)
    const open=1-ease(t,1.418,1.68)+ease(t,1.836,1.97)
    const strike=hit(t,1.958,10)
    const power=.19*open+ease(t,1.86,1.99)*.67+strike*.66
    // Wide entrance, short anticipation, then open into a controlled dolly.
    const push=ease(t,1.36,2.19),release=ease(t,2.43,2.79)
    // Open the eyes in close-up and settle back on the hand seal before
    // the blade makes contact. Keep the entire jawline in the held frame.
    const lock=ease(t,1.76,2.012)*(1-ease(t,2.095,2.365))
    const s=1.043+.563*push-.333*release+.055*strike+.87*lock
    const roll=-.058+.069*join-.068*lock-.028*release
    const x=514+14*(1-join)-11*release-8*lock,y=258-27*(1-join)-14*release+102*lock
    fill(g,'#0f0212')
    at(g,512,288,1.04+.24*push,-.012*join)
    g.drawImage(plates.back,-512,-288)
    g.restore()
    // Keep the pressure wave behind the silhouette. The glowing edge
    // belongs to the moving light, so the cel doesn't acquire a hard keyline.
    glow(g,506,165,440,309,'#fa032b',.2+.34*join+.35*strike)
    flecks(g,t,792,57,'#fc2a34',.69,98+22*push,true)
    at(g,x,y,s,roll)
    g.translate(-526,-244)
    // The coat follows the shoulders with a delay. The second layer
    // pivots at the nape and casts a moving shadow below the jaw.
    at(g,526,370+7*bell(t,1.36,1.86,2.29),1.025,-roll*.34)
    g.drawImage(plates.coat,-526,-370)
    g.restore()
    fill(g,grad(g,0,178,W,255,'#0f0318a6','#2a001620','#2a001617','#1a021887'))
    glow(g,519,308,254,150,'#170012',.82,0,'source-over')
    const lift=12*bow-5*ease(t,1.92,2.25)
    at(g,524+5*bow,332+lift,1.024+.009*push,-.011-.026*bow+.016*join,1.028-.022*bow)
    g.translate(-524,-332)
    g.drawImage(plates.head,0,0)
    glow(g,525,340,185,66,'#4c0618',.19,.012,'source-over')
    // The lantern's shadow falls across the jaw first, leaving a quiet,
    // narrow pool of reflected red light along the original eye line.
    g.save()
    glow(g,522,133,247,79,'#200115',.42,.02,'source-over')
    g.restore()
    gaze(g,plates,t,open,power)
    g.restore()
    // Pivot the two original hands around the wrists. Once the index
    // fingers touch, draw the continuous source to leave no hairline seam.
    const gap=1-ease(t,1.385,1.805)
    const rise=35*(1-join)-10*join+7*ease(t,1.94,2.54)
    const handZoom=1.127+.021*push
    for(const side of [-1,1]){
      glow(g,523+side*(12+gap*26),334+rise,59,104,'#250216',.42,0,'source-over')
    }
    at(g,524+2*(1-join),252+rise,handZoom,roll*-.45)
    g.translate(-522,-252)
    if(gap>.001){
      for(const side of [-1,1]){
        at(g,522,495,1,side*gap*.167)
        g.drawImage(side<0?plates.left:plates.right,-522,-495)
        g.restore()
      }
    }else g.drawImage(plates.fingers,0,0)
    glow(g,523,272,105,29,'#ff3137',.43*strike)
    glow(g,521,307,58,155,'#ff1d25',power*.19)
    g.restore()
    g.restore()
    fill(g,grad(g,0,0,0,H,'#12011998',[.38,'#24001509'],[.60,'#4e061623'],'#090113c4'))
    solid(g,'#130015',.035+.23*bow+.09*(1-join))
    glow(g,505,174,439,185,'#160016',bow*.8,-.04,'source-over')
    const streak=bell(t,1.82,1.99,2.24)
    const eyeLine=y-47*s
    glow(g,512,eyeLine,434,58,'#fc1037',.21*streak,roll)
    flare(g,512,eyeLine,484,'#fa254b',.14*streak+.38*strike,roll)
    flecks(g,t,439,39,'#ff3442',.62+power*.24,68+41*push,true)
    edges(g,514,235,.98)
  }
}
module.exports={sealShot}

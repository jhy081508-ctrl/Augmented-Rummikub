// Projected shrine, procession of gates, reflected sky and suspended petals.
const {W,H,TAU,clamp,mix,frac,hash,at,fade,canvas,ctx,fill,grad,radial,shape,line,oval,glow,flare,atmosphere,noise}=require('./stage.cjs')
const {rotate,project}=require('./space.cjs')
const {sin,cos,abs,pow,floor,PI}=Math
const ink='#090313',wall='#3a071b',cherry='#aa122b',rim='#ff4c42'
function architecture(){
  const list=[]
  const face=(p,c,s,b)=>list.push({p,c,s,b})
  function block(x,y,z,w,h,d,col,cap,edge=ink){
    const u=x+w/2,v=x-w/2,a=z-d/2,b=z+d/2
    face([[v,y,a],[v,y,b],[v,y+h,b],[v,y+h,a]],edge)
    face([[u,y,a],[u,y,b],[u,y+h,b],[u,y+h,a]],edge)
    face([[v,y,a],[u,y,a],[u,y+h,a],[v,y+h,a]],col)
    face([[v,y,a],[v,y,b],[u,y,b],[u,y,a]],cap||ink)
    face([[v,y+h,a],[v,y+h,b],[u,y+h,b],[u,y+h,a]],ink)
  }
  // Pagoda base and approach.
  for(let i=0;i<7;i++){
    block(0,-28+4*i,0,238+i*7,4,179+i*4,i%2?wall:ink,'#80101f')
    block(0,-28+4*i,-102-i*10,101+i*5,4,23,wall,'#d2242f')
  }
  block(0,-133,0,182,105,119,'#150514','#0d0212')
  for(let s of [-1,1]){
    for(let i=0;i<5;i++){
      let x=s*(45+i*10)
      block(x,-107,-59,4,80,6,i%2?cherry:'#6d0923')
      block(x,-107,-62,.8,80,2,i%2?'#f04938':'#ff9166')
    }
    for(let x of [47,96]){
      block(s*x,-135,-73,11,107,12,'#730c23',ink,'#310817')
      block(s*x+3,-121,-79,1,90,1,rim)
      block(s*x,-40,-74,14,12,15,ink)
      block(s*x,-47,-74,13,3,13,cherry)
    }
    // Paired outer finials at the foot of the steps.
    for(let j=0;j<3;j++){
      let x=s*(69+j*17),z=-120-j*37,y=-64+12*j
      block(x,y,z,6,-y,6,ink)
      block(x,y-5,z,21,5,21,ink,cherry)
      block(x,y-22,z,13,17,13,cherry)
      block(x,y-20,z-7,9,13,1,'#ffc97a')
      block(x,y-26,z,23,5,22,ink,wall)
      face([[x-13,y-26,z-12],[x,y-39,z-6],[x+13,y-26,z-12]],ink)
      face([[x-3,y-32,z],[x,y-45,z],[x+3,y-32,z]],ink)
    }
  }
  // Recessed jaws and inset ribs, visible through the façade.
  for(let j=0;j<8;j++){
    let a=j*PI/4
    let x=34*cos(a),y=-76+34*sin(a)
    face([[x-5,y,-61],[x+5,y,-61],[x*.48,-76+(y+76)*.35,-65]],wall,'#c72436',.8)
  }
  for(let i=0;i<3;i++){
    let s=[1,.78,.47][i],y=-128-48*i
    block(0,y-34,0,162*s,35,105*s,'#230416',wall)
    for(let j=-5;j<=5;j++)block(j*13*s,y-33,-54*s,5*s,25,5, j%2?'#9f1528':cherry)
    block(0,y+3,-10,242*s,8,147*s,wall,ink)
    for(let j=-11;j<=11;j++){
      block(j*10*s,y+7,-65*s,6*s,6,19*s,ink,wall)
      block(j*10*s,y+10,-76*s,4*s,2,2,cherry)
    }
    // Swept eaves described by parallel ribs rather than a flat silhouette.
    function roof(u,v){
      let w=s*(94+72*v)
      return [w*u,y-38+42*v-(10+v*19)*u**6-5*sin(v*PI),-v*91*s]
    }
    for(let j=-22;j<22;j++){
      let a=j/22,b=(j+1)/22
      for(let m=0;m<4;m++){
        let l=m/4,r=l+.25,A=roof(a,l),B=roof(b,l),C=roof(b,r),D=roof(a,r)
        face([A,B,C,D],j%2?'#130516':'#1e0617','#130312',.62)
        face([A,D],j%2?'#570e25':'#7e0f24',null,.7)
        if(!m)face([A,B],'#ff7551',null,1)
        if(m===3){
          const down=p=>[p[0],p[1]+6,p[2]+.05]
          face([D,C,down(C),down(D)],ink,ink,.75)
          face([D,C],rim,null,1.8)
          face([down(D),down(C)],'#9f0d24',null,.85)
        }
      }
    }
    for(let side of [-1,1]){
      let [x,h,d]=roof(side,1)
      face([[x-17*side,h+8,d],[x+side*5,h-4,d],[x+side*12,h-29,d],[x-4*side,h-13,d],[x-18*side,h-7,d]],ink)
      face([[x-4*side,h-9,d],[x+side*10,h-23,d]],rim,null,.7)
      for(let j=0;j<2;j++){
        let b=x-side*(j*9+6)
        face([[b,h+5,d],[b,h+43+10*j,d]],ink,null,1)
        face([[b-2,h+24,d],[b,h+20,d],[b+3,h+24,d],[b+2,h+36+j*10,d],[b-2,h+35+j*10,d]],j?cherry:ink)
      }
    }
  }
  block(0,-303,0,5,52,8,ink)
  for(let j=0;j<7;j++)block(0,-263-5*j,0,31-3*j,2,11,ink,cherry)
  face([[-4,-287,0],[0,-317,0],[4,-288,0]],ink)
  // Detached gates converge at the altar. Each is a separate volume.
  for(let j=0;j<6;j++)for(let side of [-1,1]){
    const x=side*(257+j*39),z=-44-j*74,y=-126-j*9
    for(let n of [-1,1]){
      block(x+47*n,y,z,9,-y,9,'#6e091d',ink)
      block(x+47*n,y+3,z-5,1,-y,1,cherry)
      block(x+47*n,-21,z,12,21,13,ink)
    }
    block(x,y,z,149,9,14,cherry)
    block(x,y+26,z,120,6,10,wall)
    block(x,y+6,z,12,20,8,ink)
    face([[x-82,y-12,z-10],[x-51,y-6,z-10],[x+51,y-6,z-10],[x+82,y-12,z-10],[x+72,y,z-10],[x-72,y,z-10]],ink)
  }
  return list
}
function petals(g,t,amount,burst,near,seed=0){
  if(amount<.002)return
  let pts=[]
  for(let i=seed;i<seed+123;i++){
    let depth=frac(hash(i+62)+t*(.034+.06*hash(i+33))+burst*.17)
    let z=156+depth*1300
    if(near!==(z<415))continue
    let f=frac(hash(i+123)+t*.12+burst*.15),a=i*2.4+t*2
    let x=hash(i+389)*1690-860+sin(a+f*3)*77+104*t-238
    let y=(.63-f)*996+cos(a)*23-65*burst
    let center=project([x,y,z],512,288,710)
    if(center[0]<-120||center[0]>1150||center[1]<-150||center[1]>700)continue
    pts.push({x,y,z,i,a})
  }
  for(let {x,y,z,i,a} of pts.sort((a,b)=>b.z-a.z)){
    let size=(4+hash(i+544)**3*11)*(near?1.27:.8)
    let p=(u,v,w)=>{
      let [X,Y,Z]=rotate([u*size,v*size,w*size],a*1.9,a*.94,i+.67*t+burst*4)
      return project([X+x,Y+y,Z+z],512,288,710)
    }
    fade(g,amount*(near?.8:.69))
    const A=p(-1,.05,.12),B=p(-.32,-.7,.39),C=p(.82,-.58,.14),D=p(1,.38,.17),E=p(.34,.55,.16),F=p(-.22,.12,-.36)
    shape(g,[...A,...B,...C,...D,...E,...F],grad(g,...A,...D,'#3d021d','#f01c48','#ff7061'))
    shape(g,[...F,...B,...C,...p(.14,-.18,-.32)],'#860a30')
    line(g,...B,...C,near?1.4:.64,'#ffcca0')
    g.restore()
  }
}
function makeDomain(clouds){
  const model=architecture(),back=canvas(),b=ctx(back)
  return function draw(g,t,cx,cy,distance,angle,eclipse,amount=1){
    const lens=615,level=cy+lens*113/distance
    const moon=lens*133/distance
    fill(b,grad(b,0,0,0,level,'#24031c',[.4,'#9b0627'],[.82,'#fc322d'],'#320419'))
    const mx=cx+angle*237,my=cy-lens*138/distance
    glow(b,mx,my,moon*2.75,moon*2.32,'#ff4029',.87)
    oval(b,mx,my,moon,moon,radial(b,mx,my,moon,'#e52b38','#ff5843','#ff9a54','#fff6b8'),'#ffecb0',2)
    if(eclipse>.03)oval(b,mx+moon*(1-eclipse)*.2,my-1,moon*eclipse*.937,moon*eclipse*.937,grad(b,0,my-moon,0,my+moon,'#1d0319','#6b081e'))
    for(let k=1;k<=4;k++)oval(b,mx,my,moon*(1+k*.028),moon*(1+k*.028),null,'#ffa5765e',k%2?.62:1.4)
    atmosphere(b,clouds,t,'#8d1025',.48,-.12)
    for(let i=0;i<42;i++){
      let x=frac(hash(i+433)+t*.023)*1600-303,y=my+moon*(hash(i+211)*2.5-1)
      let w=62+hash(i+141)*277,h=(1+hash(i+659)*9)
      shape(b,[x-w,y,x-.34*w,y-h,x,y-h*.53,x+.26*w,y-h*1.38,x+w,y-2,x+.19*w,y+h*.5],i%4?'#50041a45':'#2a021747')
    }
    for(let j=0;j<3;j++){
      let ridge=[]
      for(let x=-24;x<1060;x+=8){
        let h=noise(.014*x+j*56+angle,22.3+j)*.6+.4*noise(x*.045,44.67)
        ridge.push(x,level-(.5+.4*Math.min(1,abs(x-cx)/302))*h*(207-j*56)-31)
      }
      shape(b,[...ridge,W+15,H,-12,H],['#7f0726','#4c0621','#1b0418'][j])
    }
    const projectView=([x,y,z])=>[x*cos(angle)-z*sin(angle),y+113,distance+x*sin(angle)+z*cos(angle)]
    const visible=[]
    for(let surface of model){
      const p=surface.p.map(projectView)
      if(p.some(v=>v[2]<55))continue
      const points=p.map(v=>project(v,cx,cy,lens))
      if(points.every(v=>v[0]<-5)||points.every(v=>v[0]>W+4))continue
      visible.push({surface,points,z:p.reduce((a,v)=>a+v[2],0)/p.length})
    }
    visible.sort((a,b)=>b.z-a.z)
    for(let {surface:s,points} of visible){
      if(points.length===2)line(b,...points[0],...points[1],s.b,s.c)
      else shape(b,points.flat(),s.c,s.s||s.c,s.b||.53)
    }
    function light(x,y,z,width,alpha){
      const a=projectView([x,y,z])
      if(a[2]<80)return
      let [u,v]=project(a,cx,cy,lens),r=width*lens/a[2]
      glow(b,u,v,r,r*1.14,'#ff2516',alpha);glow(b,u,v,r*.26,r*.13,'#ff8d52',alpha*.93)
    }
    for(let s of [-1,1])for(let j=0;j<3;j++)light(s*(69+j*17),-77+12*j,-129-j*37,36,.75+.17*sin(t*10+j))
    light(0,-76,-62,88,.86)
    flare(b,cx,level-79*lens/distance,98,'#ff3636',.74)
    // Narrow horizontal bands reflect the real projection. Phase velocity
    // varies by depth. Nearest ripples travel fastest.
    const water=Math.floor(Math.min(H,level+2))
    fill(b,grad(b,0,water,0,H,'#8c0326','#120319','#05020b'),0,water,W,H-water)
    g.drawImage(back,0,0)
    for(let y=0;y<H-water;y+=2){
      let p=y/(H-water),dy=Math.floor(noise(y*.63,t*2)*(2+p*16))
      const source=water-y-dy-2
      if(source<0)break
      const offset=Math.round((noise(y*.16,t*3)-.5)*(3+p*56))
      fade(g,amount*(.81-.56*p))
      g.drawImage(back,0,source,W,2,offset,water+y,W,2)
      g.restore()
      if(y%6===0){
        let x=cx+(hash(y+31)-.5)*(540+p*550)
        line(g,x,water+y,x+8+hash(377+y)*90,water+y,.9,'#fa2b3c8e')
      }
    }
    glow(g,cx,water,330,23,'#e81238',.52)
    for(let i=0;i<4;i++){
      const phase=frac(t*.59+i*.25)
      fade(g,(1-phase)*.77)
      oval(g,cx,water+25,562*phase,70*phase,null,'#ff4a44',1.4);g.restore()
    }
  }
}
module.exports={makeDomain,petals}

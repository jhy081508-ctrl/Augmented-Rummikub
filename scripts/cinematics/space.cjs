// Perspective geometry shared by the two shots. Meshes use a right-handed
// camera looking into positive Z, and are lit in camera space.
const {at,shape,glow,hash,frac,ease,ramp,mix,clamp,grad,fade,line,oval,TAU} = require('./stage.cjs')
const {sin,cos,sqrt,abs,hypot}=Math
function rotate([x,y,z],a,b,c){
  let X=x*cos(a)-z*sin(a),Z=x*sin(a)+z*cos(a)
  let Y=y*cos(b)-Z*sin(b);Z=y*sin(b)+Z*cos(b)
  return [X*cos(c)-Y*sin(c),X*sin(c)+Y*cos(c),Z]
}
function project([x,y,z],cx,cy,lens){const k=lens/z;return [cx+k*x,cy+k*y]}
function side(p,q,r){return (q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0])}
const sub=(a,b)=>a.map((v,i)=>v-b[i]),cross=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x]
function normal(a,b,c){const n=cross(sub(b,a),sub(c,a)),mag=hypot(...n)||1;return n.map(v=>v/mag)}
function rubble(seed){
  const n=5+seed%3,vertices=[],faces=[]
  const v=.8+.5*hash(seed+43),w=.7+.55*hash(seed+190)
  for(let j=0;j<2;j++)for(let i=0;i<n;i++){
    const angle=TAU*(i+.28*hash(i+seed*7))/n
    const k=.7+.4*hash(i+seed*57)-j*.18
    vertices.push([cos(angle)*v*k,sin(angle)*w*k,j?.54:-.51])
  }
  const ring=Array.from({length:n},(_,i)=>i)
  faces.push(ring,ring.map(i=>2*n-1-i))
  for(let i=0;i<n;i++){let j=(i+1)%n;faces.push([j,i,i+n,j+n])}
  return {vertices,faces}
}
const stones=Array.from({length:32},(_,i)=>rubble(i+23))
function rock(g,x,y,z,size,angles,n,heat){
  const mesh=stones[n%stones.length]
  const verts=mesh.vertices.map(p=>rotate(p,...angles).map(v=>v*size))
  const pts=verts.map(([a,b,c])=>project([x+a,y+b,z+c],512,288,700))
  const colors=['#0c0610','#1b0b18','#31111d','#4b1722','#792028','#b42b26','#f66331','#ffc072']
  for(let f of mesh.faces){
    let [a,b,c]=f.map(i=>pts[i])
    if(side(a,b,c)<0)continue
    const [nx,ny,nz]=normal(...f.map(i=>verts[i]))
    let value=nx*Math.sign(x)*.69+ny*.47-nz*.24
    let color=colors[Math.floor(clamp((value+.37)*(.62+.21*heat))*7)]
    shape(g,f.flatMap(i=>pts[i]),color,'#180716',Math.min(1.75,size*300/z*.05))
    if(value>.25)line(g,...a,...b,Math.max(.95,size*700/z*.045),value>.5?'#ffbb69':'#f04934')
  }
}
// Angular velocity is independent from the projectile's position. A pressure
// front first suspends the fragments and then accelerates them toward camera.
function debris(g,t,front,burst,seed=0,heat=1){
  const list=[]
  for(let j=0;j<62;j++){
    let i=j+seed*29,k=hash(80+i),s=hash(15+i),direction=j%2===0?-1:1
    let z=490+2100*hash(130+i)-burst*(180+230*hash(250+i))
    if(z<185||front!==(z<780))continue
    let x=direction*(.127+.704*k)*(z+325*burst)+sin(i+t*1.9)*18
    let f=frac(hash(i+1324)+t*(.08+.12*s)),y=(.54-1.13*f)*(z+burst*190)-burst*103
    let size=(10+38*hash(i+30)**3)*(1+.19*burst)
    if(abs(x)>z*.79+size||abs(y)>z*.49+size)continue
    list.push({i,x,y,z,size,spin:t*(.7+s*1.5)+burst,a:clamp((.08+heat)*Math.min(1,z>1350?.62:1))})
  }
  for(let {i,x,y,z,size,spin,a} of list.sort((a,b)=>b.z-a.z)){
    fade(g,a);rock(g,x,y,z,size,[i+spin*.73,spin*1.18+i*9,i-spin*.68],i,heat);g.restore()
  }
}
// A projected joint pair carries a local drawing plane. The two transverse
// widths vary with perspective, so a shin can pass in front of the thigh
// without scaling the whole figure. Contours are continuous through joints.
function muscle(g,a,b,widthA,widthB,side,skin,phase){
  let dx=b[0]-a[0],dy=b[1]-a[1],len=hypot(dx,dy)
  let r=widthA*a[2],v=widthB*b[2],h=Math.min(.4*len,.67*r)
  at(g,a[0],a[1],1,Math.atan2(dy,dx),side)
  const n=len
  const d=`M${-h} 0 Q${-.35*r} ${-r} 0 ${-r} C${.34*n} ${-1.37*r} ${.61*n} ${-1.29*v} ${.86*n} ${-.93*v} Q${n+v} ${-.48*v} ${n+.55*v} ${.62*v} Q${n} ${1.28*v} ${.79*n} ${.93*v} L${n*.58} ${v*.99} Q${n*.25} ${1.4*r} 0 ${r} Q${-h} ${.75*r} ${-h} 0 Z`
  let lit=skin?'#f4673f':'#832333',mid=skin?'#c72e2e':'#421428',dark=skin?'#580b20':'#100619'
  const p=shape(g,d,grad(g,0,-r,0,r,'#ffcb63',lit,mid,dark,'#2c0816'), '#280214',1.25)
  g.clip(p)
  shape(g,[-r,r*.17,n*.28,r*.08,n*.44,-r*.44,n*.39,-r*.08,n*.71,-v*.3,n*.85,-v*.24,n+v,-v*.46,n+v,v*1.7,-r,r*2],dark+'c7')
  shape(g,[0,-r,n*.34,-.84*r,n*.75,-v*1.3,n*.31,-r*1.24],'#ffd889')
  shape(g,[n*.11,-r*.35,n*.28,-r*.62,n*.61,-v*.68,n*.3,-r*.42],lit)
  shape(g,[n*.68,v*.6,n*.83,v*.15,n*.58,v*.59,n*.78,-v*.05,n*.81,v*.2,n*.9,v*.54,n*.88,v*.67],'#200311')
  if(skin){
    const x=n*(.28+.06*sin(phase*4))
    shape(g,[x-r*.28,-r*1.1,x,-r*.34,x-.14*r,-r*.18,x+.32*r,r,x+.14*r,-r*.22,x+.23*r,-r*.41],'#ffe969')
    glow(g,x,0,r*1.2,r,'#ff4012',.56)
  }else{
    for(let j=0;j<3;j++)shape(g,[n*.61+j*2,v,n*.79+j*2,-v*.63,n*.7+j*2,v*.8],'#110417')
  }
  g.restore()
}
function fist(g,[x,y,k],angle){
  at(g,x,y,k,angle)
  shape(g,'M-8 -3 L-7 -8 L-1 -10 L5 -9 L10 -5 L11 4 L7 11 L-1 12 L-10 7Z','#9a2129','#220615',1.35)
  shape(g,'M-8 -3 L-8 -9 L0 -12 L8 -9 L11 -5 L1 -3 L-1 1Z','#ffac54')
  for(let i=0;i<4;i++){let a=-8+i*4;shape(g,[a,-6,a+3,-4,a+5,4,a+3,6,a,5,a-1,0],'#ce3e2c','#5b0c1b',.72)}
  shape(g,'M-9 1 L-1 3 L4 1 L6 4 L-2 8 L-8 8 Z','#e0482f','#580f21',1);g.restore()
}
function boot(g,a,b,near,u){
  let [x,y,k]=b,angle=Math.atan2(y-a[1],x-a[0]),len=hypot(x-a[0],y-a[1])
  const s=near?1:-1
  at(g,x,y,k,angle,s*k)
  // Leg warmers, wrapped straps, heel, open toe and the projected sole.
  const cuff=Math.min(29,len/k*.64)
  shape(g,[-cuff,-11,-cuff+3,-13,-2,-9,2,9,-cuff,11,-cuff+2,3],grad(g,0,-12,0,10,'#ffdf7b','#ef6d1d','#96351c','#51111b'),'#3e0a17',1.1)
  for(let i=0;i<3;i++){let n=-(.33*i+.19)*cuff;shape(g,[n-2,-11,n,4,n-2,11,n+1,11,n+1,1,n,-11],'#3c0a1c')}
  let o=near?ease(u,.36,.93):.1
  at(g,0,0,1+.33*o,-.16-.78*o)
  shape(g,'M-5 -8 Q6 -12 11 -9 L13 -3 L10 7 L10 21 Q8 28 1 30 Q-6 29 -5 20 L-4 14 Q-3 8 -11 6 Z',grad(g,-8,0,11,0,'#662327','#2d1524','#100715'),'#ffac4d',1.1)
  shape(g,'M-4 18 L4 20 L5 26 L2 29 L-4 26Z','#ff8047')
  for(let i=0;i<4;i++)line(g,-4,19+i*2,1+i*.23,20+i*2,.68,'#48101c')
  shape(g,'M-4 6 L5 11 L5 14 L-4 10Z','#d54826')
  at(g,11,7,.15+o*.93,.04)
  shape(g,'M-9 -13 Q-6 -20 3 -18 Q8 -18 10 -11 L9 -4 L6 1 L9 10 Q9 24 -2 23 Q-11 22 -11 15 L-10 8 L-7 3 L-9 -4Z',grad(g,-9,0,8,0,'#752229','#231325','#190812'),'#ff9840',1.05)
  for(let j of [-12,-8,-4,7,11,15,18])line(g,-7,j,6,j+.52,1.4,'#100514')
  g.restore();g.restore();g.restore()
}
function torso(g,hip,neck){
  const [x,y,k]=hip
  at(g,x,y,k,Math.atan2(neck[1]-y,neck[0]-x)+Math.PI/2,hypot(x-neck[0],y-neck[1])/64)
  shape(g,'M-17 9 Q-22 -7 -18 -16 L-31 -41 Q-40 -54 -31 -67 L-15 -76 L-15 -101 L16 -103 L17 -76 Q30 -73 36 -59 Q42 -48 25 -31 L18 -14 L19 8Z',grad(g,-26,-63,27,-18,'#ffac57','#e4402d','#880d25','#30091e'),'#49071d',1.2)
  shape(g,'M-32 -62 Q-17 -71 -4 -57 L-2 -43 Q-6 -38 -21 -41 L-28 -45 L-13 -42 L-7 -46 L-10 -57 L-22 -63Z','#811526')
  shape(g,'M0 -59 Q18 -69 27 -58 L15 -61 L5 -55 L2 -43 L16 -43 L29 -53 L23 -39 L4 -40 L11 -32 L21 -38 L15 -29 L6 -28 L14 -24 L5 -13 L-16 -16 L-26 -39 L-15 -30 L-1 -31Z','#4f0b1e')
  shape(g,'M-13 -37 L-1 -38 L-4 -32 L-14 -33 M-12 -29 L-1 -29 L-3 -22 L-12 -23 M0 -38 L9 -35 L11 -31 L0 -32Z','#ee5334')
  shape(g,'M-24 -70 L-17 -54 L-22 -49 L-13 -40 L-14 -26 L-17 -40 L-25 -48 L-21 -55Z M16 -66 L10 -58 L13 -46 L8 -52 L6 -60Z','#ffdc64')
  shape(g,'M-21 -18 L-11 -16 L-8 -23 L13 -17 L19 -24 L22 -2 L10 12 L-14 14 L-23 7Z','#1c0819')
  shape(g,'M-22 -15 L-6 -12 L14 -14 L23 -19 L23 -12 Q9 -6 -18 -9Z','#ad2521')
  g.restore()
}
const bones=[
  // head, sternum, pelvis, rear knee, rear heel, lead knee, lead ankle,
  // far elbow, far hand, near elbow, near fist
  [[-6,-72,8],[0,-45,0],[26,6,6],[75,28,60],[116,74,92],[-24,-5,-49],[-44,68,-18],[47,-70,33],[90,-49,80],[3,-11,-53],[-31,-29,-57]],
  [[-13,-92,30],[-9,-59,9],[13,0,10],[78,16,62],[99,61,117],[-39,-27,-72],[-44,38,-100],[37,-38,58],[69,-62,103],[-44,-26,-39],[-64,-58,-63]],
  [[40,-98,54],[25,-70,34],[2,-15,22],[67,-3,56],[108,37,95],[-35,-38,-55],[-65,-63,-129],[78,-50,73],[110,-82,94],[-22,-66,19],[-55,-97,1]]
]
function kick(g,u,drawHead){
  const e=ease(u,0,.48),f=ease(u,.45,.92),push=ramp(u,0,1)
  const z=1040-290*e-427*f-105*push, cx=511+50*e-30*f,cy=377-62*e+7*f
  let xyz=bones[0].map((p,i)=>rotate(p.map((v,k)=>mix(mix(v,bones[1][i][k],e),bones[2][i][k],f)),.18-.43*f,.05,-.34+.63*push))
  const lens=608,screen=xyz.map(([x,y,w])=>[...project([x,y,z+w],cx,cy,lens),lens/(z+w)])
  let point=(i,r)=>[screen[i][0],screen[i][1],r*screen[i][2]]
  const P=screen,scale=lens/z
  const arrival=ease(u,.8,1)
  P[6][0]=mix(P[6][0],467,arrival);P[6][1]=mix(P[6][1],260,arrival)
  P[6][2]*=1+arrival*1.85
  let shoulder=(side)=>[P[1][0]+side*24*scale,P[1][1]+side*6*scale,P[1][2]]
  function arm(side,j,k){
    muscle(g,shoulder(side),P[j],13.2,8,side,true,u)
    muscle(g,P[j],P[k],9,7.2,-side,true,u+.2)
    fist(g,P[k],Math.atan2(P[k][1]-P[j][1],P[k][0]-P[j][0]))
  }
  function leg(a,b,near){
    const root=[P[2][0]+(near?-6:6)*scale,P[2][1],P[2][2]]
    muscle(g,root,P[a],18,12.5,near?1:-1,false,u)
    muscle(g,P[a],P[b],12.4,8,near?1:-1,false,u)
    boot(g,P[a],P[b],near,u)
  }
  const foot=point(6,12)
  // Hot leading edge trails the accelerating foot.
  const [x,y,r]=foot
  at(g,x,y,r,.13)
  for(let i=0;i<14;i++){
    let q=hash(i+72),h=(i-7)*.25,w=2+8*q
    shape(g,[-.6,h*.43,1,h-.42,w,h*.8+sin(i+u*9),2,h+.29],grad(g,0,0,w,0,'#fff4a7','#ff5a16cc','#fe170000'))
  }
  g.restore()
  arm(1,7,8);leg(3,4,false)
  torso(g,P[2],P[1]);arm(-1,9,10)
  drawHead(...point(0,20.5),.26+u*.34)
  leg(5,6,true)
  glow(g,x,y,r*2.58,r*2,'#ff6719',f*.86)
  glow(g,x-r*.45,y,r*1.31,r*1.7,'#ffcf61',f*.85)
}
module.exports={rotate,project,normal,rock,debris,kick}

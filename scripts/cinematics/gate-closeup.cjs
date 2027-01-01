// The texture is the actor. Only projected light, focus, air and parallax
// change. Preserve the ink on the eyebrows, teeth, nose and temples.
const {W,H,canvas,ctx,at,fade,fill,grad,radial,glow,flare,edges,clamp,ease,out,bell,hit,solid,legend}=require('./stage.cjs')
const {titleShade,flecks,shade}=require('./portrait.cjs')
const {sin}=Math

function separateLight(portrait){
  const cell=canvas(1024,640),p=ctx(cell),high=canvas(1024,640),h=ctx(high)
  p.drawImage(portrait,0,0,1024,640)
  const im=p.getImageData(0,0,1024,640),src=im.data,lit=h.createImageData(1024,640),rim=lit.data
  for(let y=0;y<640;y++)for(let x=0;x<1024;x++){
    const i=(y*1024+x)*4,r=src[i],g=src[i+1],b=src[i+2]
    const side=x<512?1:-1
    const eye=ease(g,163,225)*(1-ease(Math.abs(x-(side>0?390:625)),49,69))*
      (1-ease(Math.abs(y-374),31,50))
    // Derive heat only from fissures already in the original ink.
    const fire=ease(r,146,244)*ease(g-b,5,43)*(1-ease(b,130,181))
    const shadow=1-.75*eye
    src[i]=(r*1.24-42)*shadow+9
    src[i+1]=(g*1.16-28)*shadow+5
    src[i+2]=(b*1.07-24)*shadow+9
    rim[i]=244;rim[i+1]=112+114*eye;rim[i+2]=35+157*eye
    rim[i+3]=255*clamp(.91*eye+.82*fire)
  }
  p.putImageData(im,0,0);h.putImageData(lit,0,0)
  return {cell,high}
}
function litCel(g,art,t,strength,flash,breath){
  // Keep a 4px bleed beyond every visible edge of the drawing.
  g.drawImage(art.cell,5,5,1014,630,5,5,1014,630)
  const shadowY=325+104*breath-144*strength
  fill(g,grad(g,0,shadowY-237,0,shadowY+123,'#1a051fdd','#1a071477','#37051600'),0,0,1024,640)
  fill(g,radial(g,507,375,573,'#2707170a',[.53,'#39041328'],'#0d0310b4'),0,0,1024,640)
  fade(g,.11+.91*strength+.4*flash,'lighter')
  g.drawImage(art.high,0,0)
  g.restore()
  // Hot spots travel up the existing cracks. Glows expand into the air
  // but never replace the narrow dark lines separating the original cells.
  const pressure=ease(t,1.74,2.08)
  for(const [x,y,phase] of [[354,473,.08],[681,481,1.8],[425,274,2.5],[560,302,.53]]){
    const heat=(.55+.45*sin(6.6*t+phase))*(.12+.4*pressure)*strength
    glow(g,x,y-25*sin(t*4.5+phase),44,94,'#ff4815',heat,x<510?-.25:.25)
  }
  for (const [side,x] of [[1,391],[-1,627]]){
    glow(g,x,373,126,62,'#ff4410',.45*strength+.62*flash,.36*side)
    glow(g,x,372,75,25,'#ffb154',.23*strength+.62*flash,.44*side)
    flare(g,x-4*side,374,239,'#ff6624',strength*.18+flash*.64,-.043*side)
  }
}
function gatePortrait(portrait,steam){
  const art=separateLight(portrait)
  const layer=canvas(),p=ctx(layer);p.imageSmoothingQuality='high'
  return function draw(g,t,previous){
    const ending=t>=3.125,q=Math.max(0,t-3.125)
    const rise=ease(t,0,1.16),wait=bell(t,.98,1.58,1.82)
    const push=ease(t,.85,1.56),strike=hit(t,1.75,9.1),light=ease(t,1.645,1.858)
    const blast=hit(t,3.125,7.8),surge=ease(t,2.16,2.51)
    const settle=out(q,0,.79),still=ease(q,.57,1.6)
    const strength=ending?.84+.035*sin(7*q):.25+.24*rise-.48*wait+.48*light
    const breath=bell(t,.74,1.57,2.24)
    const lean=ease(t,1.79,2.26),d=t-1.75
    const s=ending?1.075+.48*(1-settle)+.036*still:
        1.19+.114*rise+.96*push-.55*lean+.48*surge+.052*strike
    const x=ending?744+56*(1-settle)-10*still:
        670-20*rise-134*push+11*lean+8*strike*sin(d*30)
    const y=ending?253+12*(1-settle)+1*still:
        245+11*rise+24*breath-38*lean-45*surge-7*strike*sin(d*38)
    const roll=ending?-.034-.101*(1-settle)+.015*still:
        .036-.022*rise-.057*push+.064*lean-.084*surge
    p.clearRect(0,0,W,H)
    fill(p,'#12030e')
    at(p,x,y,s,roll)
    p.translate(-509,-372)
    litCel(p,art,t,strength,ending?blast:strike,breath)
    fill(p,grad(p,0,502,0,634,'#12030e00',[.55,'#12030e2e'],[.82,'#12030eb8'],'#12030eff'),0,501,1024,146)
    p.restore()
    const opening=1-ease(t,.81,1.35)
    if(ending)glow(p,x,587,530,69,'#9c1716',.18+.1*still,-.037)
    if(!ending){
      fade(p,opening)
      fill(p,grad(p,54,30,517,145,'#0e0311fa',[.32,'#1e0316da'],[.62,'#2203157d'],'#1d011200'))
      p.restore()
    }
    // Different depths of rising air move at different rates around
    // the face. The inner gap leaves the brow untouched at maximum glow.
    steam(p,t*.86,.31+.34*strength,x,y,267*s,true)
    const hush=ending?.064+.04*still:.146+.42*(1-rise)+.26*wait-.117*light
    solid(p,'#170414',hush)
    shade(p,'#16031574','#1203156b')
    edges(p,x,y,.74)
    if(ending){
      // Keep the existing left-hand dragon and typesetting. Fade to the
      // supplied cel before the edge of the former foreground figure.
      fade(p,1,'destination-in')
      fill(p,grad(p,285,0,503,0,'#0000',[.36,'#0001'],[.7,'#000e'],'#000'))
      p.restore()
      g.drawImage(previous,0,0,W,H)
    }
    g.drawImage(layer,0,0)
    const swing=ending?blast:surge
    flecks(g,t+.10*swing,549,52,'#ff7334',.49+.4*strength,73+102*swing,true)
    if(!ending&&t<1.34){
      fade(g,opening)
      titleShade(g,218,327,290,151,'#160112',.69)
      legend(g,t-.12,218,327,'사문개방','제8문',54,'#e5481e','#ffcb9a',true)
      g.restore()
    }
    if(ending){
      glow(g,x,y,430,321,'#ff4222',.27*blast)
      fill(g,grad(g,330,0,673,0,'#ffdb9300','rgba(255,220,154,'+(.82*blast)+')'))
    }else{
      flare(g,x,y,690,'#ff5722',.55*strike,roll)
      solid(g,'#ffb66b',strike*.29+.61*ease(t,2.36,2.51),'lighter')
    }
  }
}
module.exports={gatePortrait}

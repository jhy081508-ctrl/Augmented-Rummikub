// A small screen-space antialiasing filter for the high-contrast artwork.
// The figures, eye highlights, opening notebook, and the baked lettering
// stay at the focus plane. Only peripheral texture is softened.
"use strict";
function focusFrame(frame,w,h,tick,key) {
  const t=tick/48, light=key==="light";
  if(light && tick<51)return frame;
  const clamp=x=>x<0?0:x>1?1:x;
  const curve=(lo,hi)=>{let p=clamp((t-lo)/(hi-lo));return p*p*(3-2*p)};
  const zoom=curve(2.94,3.68)-curve(3.8,4.18);
  const final=curve(4.22,4.63);
  // The primary lens tracks the face. The second plane follows the two-shot
  // until the push in. Fade the lettering into focus just before it appears.
  const fx=light ? .44+.074*zoom : .439+.198*final;
  const fy=light ? .39 : .343+.058*curve(1.7,2.7)-.097*curve(3.1,3.62);
  const rx=light ? .235+.14*zoom : .265, ry=light ? .343+.103*zoom : .396;
  const demon=light ? 1-zoom : 0;
  const title=light ? curve(3.85,4.09) : curve(4.18,4.44);
  const out=Buffer.from(frame),pitch=w*4;
  for(let y=1;y<h-1;y++){
    const dy=((y/h-fy)/ry)**2;
    const line=((y/h-.68)/.26)**2;
    const second=((y/h-.732)/.26)**2;
    for(let x=1;x<w-1;x++){
      const k=(y*w+x)*4;
      let distance=((x/w-fx)/rx)**2+dy;
      if(title>0) distance=Math.min(distance,((x/w-.210)/.351)**2+line+2*(1-title));
      if(light)distance=Math.min(distance,((x/w-.728)/.177)**2+second+2*(1-demon));
      const blur=clamp((distance-.15)*.76);
      const weight=.092+.896*blur*blur*(3-2*blur);
      for(let p=k;p<k+3;p++){
        const avg=4*frame[p]+2*(frame[p-4]+frame[p+4]+frame[p-pitch]+frame[p+pitch])+
          frame[p-4-pitch]+frame[p+4-pitch]+frame[p-4+pitch]+frame[p+4+pitch];
        out[p]=Math.round(frame[p]+weight*(avg/16-frame[p]));
      }
    }
  }
  return out;
}
module.exports={focusFrame};

# the eight frames cut out of the owner's video -> app format: 40 WebPs (4 s, 10 a second) of 448 px in a zip + one 320 px still
import sys,io,zipfile,os
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor as PE
s=open('/tmp/c/vs3.py').read(); s=s[:s.index("if __name__")].replace("range(0,120,2)","range(0,120,3)"); exec(s)
A=sys.argv[-1] if sys.argv[-1].endswith('/') else '/home/user/second-app/assets/'
def one(k):
    fr,asp=load(k); al=np.max([np.asarray(f)[...,3] for f in fr],0); ys,xs=np.where(al>24); cx,cy=(xs.min()+xs.max())/2,(ys.min()+ys.max())/2
    side=max(np.ptp(xs),np.ptp(ys))*1.02; side=int(min(side,700)); x0,y0=round(cx-side/2),round(cy-side/2); box=(x0,y0,x0+side,y0+side); K0=K[k]; q=640/480
    hx,hy,hr=K0[0]*q,K0[1]*asp*q,K0[2]*q; hole=[round((hx-x0-side/2)/side,3),round(-(hy-y0-side/2)/side,3),round(2*hr/side,3)]
    n='frame_pulse_v'+k[1]; b=0
    with zipfile.ZipFile(A+n+'.zip','w',zipfile.ZIP_STORED) as z:
        for i,im in enumerate(fr):
            im=im.crop(box).resize((448,448),Image.LANCZOS); o=io.BytesIO(); im.save(o,'WEBP',quality=88,alpha_quality=92,method=4); z.writestr(zipfile.ZipInfo(f'{i:03d}.webp',(2027,1,2,0,0,0)),o.getvalue()); b+=o.tell()
    j=dict(f2=12,f6=12).get(k,11); fr[j].crop(box).resize((320,320),Image.LANCZOS).save(A+n+'.png',optimize=True)
    return f"  '{n}': {hole},  // {b/1e6:.2f} MB side {side}"
if __name__=='__main__':
    with PE(4) as ex: print('\n'.join(ex.map(one,sorted(K))))

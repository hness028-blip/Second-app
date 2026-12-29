# frames -> app format: 32 WebPs 448 px in a zip + one 320 px still
import sys,io,zipfile
from PIL import Image
A='/home/user/second-app/assets/'
import numpy as np,re
def side(k): # how much of the picture the design needs (same all round, so the photo stays in the middle)
    m=0
    for i in range(0,32,2):
        a=np.asarray(Image.open(f'/tmp/b/out2/{k}/{i:03d}.png'))[...,3]; n=a.shape[0]; ys,xs=np.where(a>24); m=max(m,n/2-xs.min(),xs.max()-n/2,n/2-ys.min(),ys.max()-n/2)
    return min(1,m/(n/2)*1.01)
for k in sys.argv[1:]:
    c=side(k); e=round(768*(1-c)/2); box=(e,e,768-e,768-e); hole=.468*768/(768-2*e)
    n='frame_pulse_'+(k if k[0]=='s' else 'vipx'+k[3:]); b=0
    with zipfile.ZipFile(A+n+'.zip','w',zipfile.ZIP_STORED) as z:
        for i in range(32):
            im=Image.open(f'/tmp/b/out2/{k}/{i:03d}.png').crop(box).resize((448,448),Image.LANCZOS); o=io.BytesIO(); im.save(o,'WEBP',quality=90,alpha_quality=95,method=4); z.writestr(zipfile.ZipInfo(f'{i:03d}.webp',(2026,12,29,0,0,0)),o.getvalue()); b+=o.tell()
    j={'svip8':17,'svip7':15}.get(k,6); Image.open(f'/tmp/b/out2/{k}/{j:03d}.png').crop(box).resize((320,320),Image.LANCZOS).save(A+n+'.png',optimize=True); print(n,'hole %.3f'%hole,round(b/1e6,2),'MB',flush=True)

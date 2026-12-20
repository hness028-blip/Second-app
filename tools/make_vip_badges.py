import io, zipfile
import numpy as np
from PIL import Image
D='/mnt/user-data/attachments/41c6981e-6509-584b-91df-827c520c24b8/'
F={1:'7264e2d7-2381',2:'1fdccdb4-2382',3:'077fd8e7-2383',4:'d8a3d855-2384',5:'8b7ff4bc-2385',6:'7d82fe44-2386',7:'763490ab-2387',8:'a4eac194-2388'}
for lv,f in F.items():
    im=Image.open(D+f+'.gif'); n=im.n_frames
    fr=[]
    for i in range(n):
        im.seek(i); a=np.asarray(im.convert('RGB')).astype(float)
        mx=a.max(axis=2); al=np.clip((mx-50)/(140-50),0,1)
        h=a.shape[0]; ys=np.arange(h)/h; al=al*np.clip((0.93-ys)/0.06,0,1)[:,None]
        rgb=np.clip(a/np.maximum(al[...,None],1e-3),0,255)
        fr.append(Image.fromarray(np.dstack([rgb,al*255]).astype(np.uint8),'RGBA'))
    bb=None
    for r in fr:
        b=r.getchannel("A").point(lambda v:255 if v>110 else 0).getbbox(); bb=b if bb is None else (min(bb[0],b[0]),min(bb[1],b[1]),max(bb[2],b[2]),max(bb[3],b[3]))
    buf=io.BytesIO(); z=zipfile.ZipFile(buf,'w',zipfile.ZIP_STORED)
    for i,r in enumerate(fr):
        c=r.crop(bb); c.thumbnail((240,240),Image.LANCZOS)
        if i==0: c.save('fr/badge_vipanim%d.png'%lv)
        q=c.quantize(colors=255,method=Image.Quantize.FASTOCTREE); b=io.BytesIO(); q.save(b,'PNG',optimize=True); z.writestr('%03d.png'%i,b.getvalue())
    z.close(); open('fr/badge_vipanim%d.zip'%lv,'wb').write(buf.getvalue()); print(lv,c.size,len(buf.getvalue())//1024)

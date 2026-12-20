import io, zipfile, json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
D='/mnt/user-data/attachments/41c6981e-6509-584b-91df-827c520c24b8/'
F={1:'5a32b9bd-2389',2:'4abd0975-2390',3:'acb502fe-2391',4:'ea55df74-2392',5:'58ccfa6e-2393',6:'557607b8-2394',7:'1381edac-2395',8:'878b117a-2396'}
S=300; N=24; holes={}
for lv,f in F.items():
    im=Image.open(D+f+'.png').convert('RGBA')
    a=np.asarray(im).astype(float)
    # drop the floor shadow under the frame: find lowest row of the frame body (alpha strong), fade below
    al=a[...,3]
    rows=np.where((al>200).sum(axis=1)>20)[0]
    # shadow is a thin separate band near the bottom; keep the largest solid component only
    lab,n=ndimage.label(al>30)
    sizes=ndimage.sum(np.ones_like(al),lab,range(1,n+1))
    keep=np.zeros_like(al,bool)
    big=np.argsort(sizes)[::-1]
    for k in big[:max(1,(sizes>sizes.max()*0.02).sum())]:
        comp=(lab==k+1); ys=np.where(comp)[0]
        if ys.min()>al.shape[0]*0.80 and comp.sum()<sizes.max()*0.3: continue   # the floor shadow
        keep|=comp
    keep=ndimage.binary_dilation(keep,iterations=6)
    a[...,3]=al*keep
    # cut the floor shadow: last near-empty gap of rows in the lower part
    rs=(a[...,3]>60).sum(axis=1); Hh=len(rs); cut=None
    for y in range(int(Hh*0.97),int(Hh*0.60),-1):
        if rs[y]<3 and rs[y-1]<3 and rs[y-2]<3:
            if (rs[y:]>0).any() and (rs[int(Hh*0.6):y]>50).any(): cut=y; break
    if cut: a[cut:,3]=0
    base=Image.fromarray(a.astype(np.uint8),'RGBA')
    bb=base.getbbox(); side=max(bb[2]-bb[0],bb[3]-bb[1])+40
    sq=Image.new('RGBA',(side,side),(0,0,0,0)); sq.paste(base,((side-(bb[2]-bb[0]))//2-bb[0],(side-(bb[3]-bb[1]))//2-bb[1]),base)
    sq=sq.resize((S,S),Image.LANCZOS)
    _q=np.asarray(sq).copy(); _rs=(_q[...,3]>30).sum(axis=1)
    for _y in range(S-3, int(S*0.6), -1):
        if _rs[_y]==0 and _rs[_y-1]==0 and (_rs[_y:]>0).any() and (_rs[int(S*0.6):_y]>20).any():
            _q[_y:,...,3]=0; break
    sq=Image.fromarray(_q,'RGBA')
    A=np.asarray(sq)[...,3]<40; lab2,_=ndimage.label(A); c=lab2[S//2,S//2]
    if c==0: c=lab2[int(S*0.55),S//2]
    yy,xx=np.where(lab2==c)
    holes[lv]=[round((xx.min()+xx.max())/2/S-0.5,3),round(0.5-(yy.min()+yy.max())/2/S,3),round(min(xx.max()-xx.min(),yy.max()-yy.min())/S*1.02,3)]
    arr=np.asarray(sq).astype(float); mask=arr[...,3]/255.0
    H,W=mask.shape; X,Y=np.meshgrid(np.arange(W),np.arange(H))
    buf=io.BytesIO(); z=zipfile.ZipFile(buf,'w',zipfile.ZIP_STORED)
    rng=np.random.default_rng(lv)
    sp=rng.integers(0,len(np.where(mask.ravel()>0.8)[0]),12)
    pts=np.array(np.where(mask>0.8)).T[sp]
    for i in range(N):
        t=i/N
        out=arr.copy()
        # diagonal light sweep over the metal
        pos=-0.3+t*1.6
        band=np.exp(-(((X+Y)/(W+H)-pos)/0.05)**2)
        boost=band*(110+10*lv)
        out[...,:3]=np.clip(out[...,:3]+boost[...,None]*mask[...,None],0,255)
        # breathing glow strength
        img=Image.fromarray(out.astype(np.uint8),'RGBA')
        d=ImageDraw.Draw(img)
        for j,(py,px) in enumerate(pts):
            ph=(t*2+j/len(pts))%1
            r=(math.sin(ph*math.pi))*(2+lv*0.35)
            if r>0.6:
                d.line((px-r*2.5,py,px+r*2.5,py),fill=(255,255,240,230),width=1)
                d.line((px,py-r*2.5,px,py+r*2.5),fill=(255,255,240,230),width=1)
                d.ellipse((px-r*0.6,py-r*0.6,px+r*0.6,py+r*0.6),fill=(255,255,255,255))
        if i==0: img.save('fr/frame_pulse_vipx%d.png'%lv)
        q=img.quantize(colors=255,method=Image.Quantize.FASTOCTREE); b=io.BytesIO(); q.save(b,'PNG',optimize=True)
        z.writestr('%03d.png'%i,b.getvalue())
    z.close(); open('fr/frame_pulse_vipx%d.zip'%lv,'wb').write(buf.getvalue())
    print(lv,len(buf.getvalue())//1024,holes[lv])
json.dump(holes,open('fr/vipholes.json','w'))

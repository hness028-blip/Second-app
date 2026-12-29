# the app's older SVIP frames with "VIP n" on the plate (S taken out, the rest moved to the middle) -> frame_pulse_vipxN
# usage: relabel.py <folder with the old svipN.zip>   writes 32 PNGs per level to out_old/vipN
import zipfile,io,os,sys,numpy as np
from PIL import Image
from scipy import ndimage as nd
SRC=sys.argv[1]
# level: (x0,y0) of the zoomed plate, text left, S|V window, text right, top, bottom (zoomed 4x), colour channel, lo, hi
T={1:((150,390),200,(246,262),482,70,152,1,60,150),2:((110,345),205,(300,300),728,64,220,1,50,140),3:((110,345),225,(300,320),692,50,188,0,60,150),4:((110,320),188,(268,290),716,62,210,1,50,140),
   5:((110,345),230,(305,325),692,58,200,0,60,150),6:((110,345),240,(312,332),678,32,178,0,50,130),7:((110,345),250,(318,338),676,72,226,1,55,140),8:((110,320),172,(262,290),750,64,246,0,95,170)}
def fill(P,m):          # smooth background under the letters
    m=m>0; out=P.copy(); w=(~m).astype(float)
    for c in range(3):
        idx=nd.distance_transform_edt(m,return_distances=False,return_indices=True); v=P[...,c][tuple(idx)]
        for _ in range(400): s=nd.uniform_filter(v,3); v=np.where(m,s,P[...,c])
        out[...,c]=v
    return out
ONLY=[int(v) for v in sys.argv[2:]]
for i,((ox,oy),l,win,r,t,b,ch,lo,hi) in T.items():
    if ONLY and i not in ONLY: continue
    z=zipfile.ZipFile(f'{SRC}/svip{i}.zip'); N=sorted(z.namelist()); F=np.stack([np.asarray(Image.open(io.BytesIO(z.read(n))).convert('RGBA')) for n in N]).astype(float)
    M=np.median(F,0); X=lambda v:ox+round(v/4); Y=lambda v:oy+round(v/4)
    x0,x1,y0,y1=X(l),X(r),Y(t),Y(b); A=np.zeros(M.shape[:2]); A[y0:y1,x0:x1]=np.clip((M[y0:y1,x0:x1,ch]-lo)/(hi-lo),0,1)
    if i==5: A[Y(0):Y(77),X(415):X(500)]=0      # the point of the ornament is not a letter
    lb,n=nd.label(A>(.2 if i==1 else .35),np.ones((3,3))); keep=np.isin(lb,[k for k in range(1,n+1) if (lb==k).sum()>=(5 if i==1 else 12)]); A*=nd.binary_dilation(keep,iterations=2)
    col=A.sum(0); wx=range(X(win[0]),X(win[1])+1); cut=min(wx,key=lambda x:col[x]); 
    hole=nd.binary_dilation(A>.12,iterations=2)
    text=nd.gaussian_filter(nd.binary_dilation(A>.25,iterations=1).astype(float),.6); vip=text.copy(); vip[:,:cut]=0
    xs=np.where((A>.5).any(0))[0]; sh=0
    s0=xs.min(); v0=xs[xs>=cut].min(); sh=round((v0-s0)/2)
    # every picture on its own, so the light that runs over the plate runs over the new letters too
    a0,a1,b0,b1=y0-6,y1+6,(X(86) if i==1 else x0)-6,x1+6; C=lambda q:q[a0:a1,b0:b1]
    if i==1:            # the little crown stays beside the text
        cx0,cx1,cy0,cy1=X(86),X(178),Y(72),Y(146); B=np.zeros_like(A); B[cy0:cy1,cx0:cx1]=np.clip((M[cy0:cy1,cx0:cx1,1]-60)/90,0,1)
        hole|=nd.binary_dilation(B>.12,iterations=2); crown=nd.gaussian_filter(nd.binary_dilation(B>.25).astype(float),.6)
    d=f'/tmp/b/out_old/vip{i}'; os.makedirs(d,exist_ok=True)
    def put(new,mask,src,dx): a=np.roll(mask,dx,1)[...,None]; return new*(1-a)+np.roll(src,dx,1)*a
    for j,f in enumerate(F):
        g=f.copy(); c=C(f[...,:3]); new=put(fill(c,C(hole)),C(vip),c,-sh)
        if i==1: new=put(new,C(crown),c,sh)
        g[a0:a1,b0:b1,:3]=new; Image.fromarray(np.clip(g,0,255).round().astype('uint8')).save(f'{d}/{j:03d}.png')
    print(i,'cut',cut,'shift',sh,'gap',round(col[cut],2),flush=True)

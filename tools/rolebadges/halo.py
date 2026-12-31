from PIL import Image,ImageFilter
import numpy as np,sys
from collections import deque
A='/home/user/second-app/assets/'
def fl(ok):
    H,W=ok.shape;s=np.zeros_like(ok);q=deque()
    for x in range(W):
        for y in(0,H-1):
            if ok[y,x] and not s[y,x]: s[y,x]=1;q.append((y,x))
    for y in range(H):
        for x in(0,W-1):
            if ok[y,x] and not s[y,x]: s[y,x]=1;q.append((y,x))
    while q:
        y,x=q.popleft()
        for v,u in((y+1,x),(y-1,x),(y,x+1),(y,x-1)):
            if 0<=v<H and 0<=u<W and ok[v,u] and not s[v,u]: s[v,u]=1;q.append((v,u))
    return s
def clean(r,out,fill=None,th=62):
    im=Image.open(A+f'role_{r}.webp');fr=[];du=[]
    for i in range(im.n_frames): im.seek(i);fr.append(np.array(im.convert('RGBA')).astype(float));du.append(im.info.get('duration',67))
    st=np.stack(fr);mx=np.median(st[...,:3].max(3)*(st[...,3]/255),0)
    outside=fl(mx<th).astype(bool)
    # loose specks away: only the big piece stays
    H,W=outside.shape;lab=np.zeros((H,W),int);n=0;big=(0,0)
    for y in range(H):
        for x in range(W):
            if not outside[y,x] and not lab[y,x]:
                n+=1;q=deque([(y,x)]);lab[y,x]=n;c=0
                while q:
                    v,u=q.popleft();c+=1
                    for a,b in((v+1,u),(v-1,u),(v,u+1),(v,u-1)):
                        if 0<=a<H and 0<=b<W and not outside[a,b] and not lab[a,b]: lab[a,b]=n;q.append((a,b))
                big=max(big,(c,n))
    outside=lab!=big[1]
    # small gaps do not count as a way in
    keep=Image.fromarray(((1-outside)*255).astype('uint8')).filter(ImageFilter.GaussianBlur(.7));k=np.array(keep)/255.
    k=np.clip((k-.25)/.6,0,1)
    res=[]
    for a in fr:
        o=a.copy()
        if fill is not None:
            al=a[...,3:]/255;ins=(~outside.astype(bool))[...,None];yy=np.linspace(0,1,a.shape[0])[:,None,None]
            c=np.array(fill[0])*(1-yy)+np.array(fill[1])*yy
            o[...,:3]=np.where(ins,a[...,:3]*al+c*(1-al),a[...,:3]);o[...,3]=np.where(ins[...,0],255,a[...,3])
        o[...,3]*=k;o[o[...,3]<6]=0;res.append(Image.fromarray(o.astype('uint8')))
    p=f'{out}/role_{r}.webp';res[0].save(p,save_all=True,append_images=res[1:],duration=du,loop=0,quality=76,alpha_quality=90,method=4)
    return res[0],p
if __name__=='__main__':
    import os;os.makedirs('halo',exist_ok=True)
    from concurrent.futures import ProcessPoolExecutor as P
    J=[('reseller',((52,40,120),(20,14,70))),('superbd',None),('bd',None),('agent',None),('host',None)]
    with P(4) as e: R=list(e.map(clean,[j[0] for j in J],['halo']*5,[j[1] for j in J]))
    S=Image.new('RGB',(1240,750),(150,120,200))
    for i,(m,p) in enumerate(R):
        print(p,os.path.getsize(p),os.path.getsize(A+os.path.basename(p)));m=m.resize((600,240));S.paste(m,((i%2)*520,(i//2)*250),m)
    S.save('h.png')

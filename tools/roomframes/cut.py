import numpy as np, os, sys
from PIL import Image, ImageFilter
from scipy import ndimage as ni
V=np.load('/tmp/x/v.npy',mmap_mode='r'); bg=np.array([26,25,30],np.float32)
R1,R2,R3,R4=(50,290),(369,639),(718,956),(1054,1293)
J={k:((x,r[0],x+236,r[1]),P,th,it) for k,x,r,P,th,it in (('a1',1,R1,90,70,1),('a2',239,R1,90,70,1),('a3',477,R1,90,70,1),('rose',1,R2,180,110,1),('emerald',239,R2,90,120,1),('star',477,R2,90,120,1),
 ('b1',1,R3,0,70,1),('b2',239,R3,0,70,1),('b3',477,R3,0,70,1),('c1',1,R4,120,200,1),('c2',239,R4,120,190,1),('c3',477,R4,120,70,1))}
only=sys.argv[1:]
J={k:v for k,v in J.items() if k in only}
for k,((x0,y0,x1,y1),P,th,it) in J.items():
    C=np.asarray(V[:,y0:y1,x0:x1]).astype(np.float32); S=40; out=[]
    # the length of one round: where the picture comes back to its start best
    e={p:np.mean([np.abs(C[S+j]-C[S+j+p]).mean() for j in range(0,60,6)]) for p in range(30,200)}
    if not P: best=min(e.values()); P=min(p for p in e if e[p]<best*1.12)
    else: P=min(range(P-3,P+4),key=lambda p:e[p])
    n=round(P/2); out=[(C[S+round(i*P/n)],1) for i in range(n)]
    print(k,'round',P,'seam %.1f'%e[P])
    F=np.stack([f for f,_ in out]); med=np.median(F,0); d=np.abs(med-bg).max(-1)
    m=ni.binary_closing(np.pad(d>th,12),iterations=it)[12:-12,12:-12]; h=~m; lab,nn=ni.label(h); sz=ni.sum(h,lab,range(1,nn+1))
    for z in range(nn):
        if sz[z]<(1500 if k[0]=='c' else 90): m|=lab==z+1
    l,nn=ni.label(m); sz=ni.sum(m,l,range(1,nn+1)); m=np.isin(l,1+np.where(sz>60)[0]); W=ni.gaussian_filter(m.astype(np.float32),.7)
    os.makedirs(f'/tmp/x/{k}',exist_ok=True)
    for i,c in enumerate(F):
        a=np.clip((c-bg)/(255-bg),0,1).max(-1); a=np.clip((a-.035)/.965,0,1); dd=np.abs(c-bg).max(-1); g=np.clip((ni.grey_closing(dd,size=(3,3))-30)/60,0,1); A=np.maximum(a,W*g*g*(3-2*g)); rgb=np.clip((c-(1-A[...,None])*bg)/np.maximum(A,.02)[...,None],0,255)
        # colour runs on under the soft edge, so scaling shows no dark seam
        pm=np.concatenate([rgb*A[...,None],A[...,None]*255],-1); H,Wd=A.shape
        u=np.stack([np.asarray(Image.fromarray(pm[...,j]).resize((Wd*3,H*3),Image.LANCZOS)) for j in range(4)],-1)
        sh=u+.9*(u-ni.gaussian_filter(u,(2.2,2.2,0))); al=np.clip(sh[...,3:],0,255); q=np.clip(sh[...,:3]/np.maximum(al/255,.02),0,255)
        Image.fromarray(np.concatenate([q,al],-1).astype(np.uint8),'RGBA').save(f'/tmp/x/{k}/{i:03d}.png',compress_level=1)

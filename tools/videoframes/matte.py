import numpy as np,cv2
Y0=1740
def proc(k):
    R=np.load(f'ex/R{k}.npy'); N,H,W,_=R.shape; M=R.mean(0); M1=np.ascontiguousarray(M[:,::-1])
    # mirror axis
    best=None
    for s in np.arange(-16,16.1,.25):
        A=cv2.warpAffine(M1,np.float32([[1,0,s],[0,1,0]]),(W,H)); e=abs(A-M)[130:330,40:W-40].mean()
        if best is None or e<best[0]: best=(e,s)
    s=best[1]; ax=(W-1+s)/2; print(k,'axis',ax,'err',best[0])
    y=np.arange(H,dtype=np.float32); g=1/np.clip(1-.50*np.clip((y-0)/395,0,1)**1.25,.3,1); g=(g if k>=13 else g*0+1)*1.06
    yy,xx=np.mgrid[0:H,0:W].astype(np.float32); lab=np.clip((64-abs(xx-ax))/6,0,1)*np.clip((103-yy)/6,0,1)*np.clip((yy-58)/6,0,1)
    out=[]
    for r in R:
        m=cv2.warpAffine(np.ascontiguousarray(r[:,::-1]),np.float32([[1,0,s],[0,1,0]]),(W,H),flags=cv2.INTER_CUBIC)
        d=cv2.GaussianBlur(abs(r-m).mean(-1),(0,0),2); w=(.5*np.exp(-(d/22)**2))*(1-lab); q=r*(1-w[...,None])+m*w[...,None]
        q=np.clip(q-np.array([12,7,7]),0,255)*g[:,None,None]
        out.append(q)
    return np.stack(out).astype(np.float32),ax
def up(q,s):
    b=cv2.resize(q,None,fx=s,fy=s,interpolation=cv2.INTER_LANCZOS4); b=np.clip(b,0,255); l=cv2.GaussianBlur(b,(0,0),1.1*s); l2=cv2.GaussianBlur(b,(0,0),.55*s); return np.clip(b+(b-l)*.45+(b-l2)*.55,0,255)
def rgba(stack,ax,s=2,last=True,big=None):
    # big: the same pictures made sharp at double size (sharp.py)
    H,W=stack.shape[1:3]; mx=stack.max(-1); med=np.median(mx,0); core=(cv2.GaussianBlur(med,(0,0),1.2)>34).astype(np.uint8)
    f=np.pad(core,1); ff=f.copy(); m=np.zeros((H+4,W+4),np.uint8); cv2.floodFill(ff,m,(0,0),1); inner=(ff==0)[1:-1,1:-1]   # closed holes
    n,l,st,c=cv2.connectedComponentsWithStats(inner.astype(np.uint8)); hole=1+np.argmax(st[1:,4]); fill=inner&(l!=hole); solid=(core>0)|fill
    yy,xx=np.mgrid[0:H,0:W]; hy,hx=c[hole][1],c[hole][0]; print('hole',c[hole],st[hole])
    dist=cv2.distanceTransform(solid.astype(np.uint8),cv2.DIST_L2,5); sm=cv2.GaussianBlur(med,(0,0),1.0); S=np.clip(np.maximum(np.clip((dist-9)/4,0,1),0),0,1); circ=np.hypot(xx-hx,yy-192)<97; S=np.where(circ&(sm<95),0,S); S=np.maximum(S,np.clip((sm-60)/45,0,1)*(dist>2)).astype(np.float32); S=cv2.resize(cv2.GaussianBlur(S,(0,0),1.0),None,fx=s,fy=s,interpolation=cv2.INTER_CUBIC); E_=np.ones((H,W),np.float32); E_[yy>(368 if last else 385)]=0; E_[(yy>330)&(med<30)]=0; E_=cv2.resize(cv2.GaussianBlur(E_,(0,0),1.5),None,fx=s,fy=s); out=[]
    for i,q in enumerate(stack):
        if big is not None and big[i] is None: continue
        u=up(q,s) if big is None else big[i].astype(np.float32); lum=u.max(-1)/255; a=np.clip(np.maximum(S,np.clip((lum-.07)*2.3,0,1)),0,1)*E_; c_=np.clip(u/np.maximum(a,.04)[...,None],0,255); out.append(np.concatenate([c_*(1-S[...,None])+u*S[...,None],a[...,None]*255],-1).clip(0,255).astype(np.uint8))
    return np.stack(out),st[hole],c[hole]
if __name__=='__main__':
    for k in(13,12,11,10,9,8):
        q,ax=proc(k); o,st,c=rgba(q,ax,last=k>=13); np.savez(f'ex/A{k}.npz',o=o,st=st,c=c,ax=ax)
        def on(im,bg): a=im[...,3:]/255.; return im[...,:3]*a+np.array(bg)*(1-a)
        cv2.imwrite(f'ex/d{k}.png',np.hstack([on(o[0],(90,60,40)),on(o[28],(90,60,40)),on(o[40],(60,160,90))]).astype(np.uint8))
    cv2.imwrite('ex/e.png',np.vstack([np.hstack([cv2.imread(f'ex/d{k}.png')[:,:1392] for k in r]) for r in((13,12),(11,10),(9,8))]))

import cv2,numpy as np
# source pixels: text x0,x1,y0,y1, margins l,r, last row whose margins are clean
Q=dict(f1=(51,102,107,124,(48,51),(102,105),121),f4=(47,105,117,134,None,None,0),f5=(46,105,100,116,(42,46),(105,109),113),f7=(53,100,103,117,(48,53),(100,105),110),f8=(53,107,111,126,None,None,0))
def clean(k,L):
    x0,x1,y0,y1,l,r,ym=Q[k]; L=L.astype(np.float32).copy(); reg=L[:,y0:y1,x0:x1].copy(); n=x1-x0
    if l:
        rows=np.minimum(np.arange(y0,y1),ym); u=np.linspace(0,1,n,dtype=np.float32)[None,None,:,None]
        le=np.median(L[:,rows,l[0]:l[1]],2); ri=np.median(L[:,rows,r[0]:r[1]],2); f=le[:,:,None]*(1-u)+ri[:,:,None]*u
    else:
        lum=reg.sum(-1); o=np.argsort(lum,2)[:,:,2:12]; f=np.repeat(np.median(np.take_along_axis(reg,o[...,None],2),2)[:,:,None],n,2)
    f=np.stack([cv2.GaussianBlur(q,(0,0),1.1) for q in f])
    m=(np.median(np.abs(reg-f).max(-1),0)>16).astype(np.float32); m=cv2.dilate(m,np.ones((3,3)))
    yy,xx=np.mgrid[y0:y1,x0:x1]
    if k=='f5': m[(np.abs(xx-75.5)<(102.5-yy))|(np.abs(xx-75.5)<(yy-110.5)*.8)]=0
    if k=='f7': m[(yy>112)&((xx<53+(yy-112))|(xx>98-(yy-113)))]=0
    if k=='f1': m[((yy<109)&(np.abs(xx-76.5)<4.6))|(yy<108)&(np.abs(xx-76.5)<6)]=0
    m=cv2.GaussianBlur(m,(0,0),.5)[None,...,None]; L[:,y0:y1,x0:x1]=reg*(1-m)+f*m; return L
if __name__=='__main__':
    R=[]
    for k in Q:
        L=clean(k,np.load(k+'.npy')); R.append(np.hstack([cv2.resize(np.clip(a,0,255).astype(np.uint8)[60:],(640,390),interpolation=cv2.INTER_CUBIC) for a in(np.median(L,0),L[10],L[45])]))
    cv2.imwrite('c5.png',np.vstack(R))

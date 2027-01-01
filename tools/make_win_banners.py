# Small room banners from Affi's two pictures: black taken out, the frame made longer and higher, the sides kept in shape.
# usage: warp.py <dragon.jpg> <flowers.jpg> <outdir>
import sys, numpy as np, cv2
from PIL import Image
W,H=1000,200
def cut(im, panel):
    a=im.astype(np.float32)/255; m=a.max(2)
    al=np.clip((m-.035)/.30,0,1); al=al*al*(3-2*al)
    solid=cv2.morphologyEx((m>.22).astype(np.uint8),cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(25,25)))
    solid=cv2.morphologyEx(solid,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(15,15)))
    al=np.maximum(al,cv2.GaussianBlur(solid.astype(np.float32),(0,0),3)*.92)
    x0,y0,x1,y1,r=panel
    c=1-solid; n,lab,st,_=cv2.connectedComponentsWithStats(c); hole=np.isin(lab,[i for i in range(1,n) if st[i,4]<2500]); al=np.maximum(al,cv2.GaussianBlur(hole.astype(np.float32),(0,0),3)*.8)
    p=np.zeros(m.shape,np.uint8); cv2.rectangle(p,(x0+r,y0),(x1-r,y1),1,-1); cv2.rectangle(p,(x0,y0+r),(x1,y1-r),1,-1)
    for cx in(x0+r,x1-r):
        for cy in(y0+r,y1-r): cv2.circle(p,(cx,cy),r,1,-1)
    al=np.maximum(al,cv2.GaussianBlur(p.astype(np.float32),(0,0),2)*.86)
    rgb=np.clip(a/np.maximum(al,.06)[...,None],0,1)
    rgb=np.where((al>.85)[...,None],a,rgb)
    return np.dstack([rgb*al[...,None],al])  # premultiplied
def warp(src, xk, side, mid, blend):
    X=np.arange(W,dtype=np.float32)+.5; Y=np.arange(H,dtype=np.float32)+.5
    sx=np.interp(X,[k[0] for k in xk],[k[1] for k in xk])
    l0,l1,r0,r1=blend
    w=np.clip((sx-l0)/(l1-l0),0,1)*np.clip((r1-sx)/(r1-r0),0,1); w=w*w*(3-2*w)
    ya=np.interp(Y,[k[0] for k in side],[k[1] for k in side]); yb=np.interp(Y,[k[0] for k in mid],[k[1] for k in mid])
    mx=np.repeat(sx[None],H,0).astype(np.float32); my=(ya[:,None]*(1-w)+yb[:,None]*w).astype(np.float32)
    o=cv2.remap(src,mx,my,cv2.INTER_AREA if False else cv2.INTER_CUBIC,borderValue=0)
    o=np.clip(o,0,1)
    e=np.minimum(1,np.minimum(X,W-X)/18)[None,:,None]*np.minimum(1,np.minimum(Y,H-Y)/6)[:,None,None]
    o=o*e; al=o[...,3:]
    return (np.dstack([np.clip(o[...,:3]/np.maximum(al,1e-3),0,1),al])*255).round().astype(np.uint8)
d=cv2.GaussianBlur(cv2.imread(sys.argv[1]),(0,0),.6)[...,::-1]; f=cv2.GaussianBlur(cv2.imread(sys.argv[2]),(0,0),.6)[...,::-1]
D=warp(cut(d,(556,304,1056,404,42)),
  [(0,140),(60,290),(205,500),(250,560),(470,770),(540,840),(830,1052),(872,1105),(1000,1450)],
  [(0,198),(200,456)], [(0,204),(70,306),(178,402),(200,448)], (470,560,1060,1130))
F=warp(cut(f,(505,302,1075,446,52)),
  [(0,105),(50,175),(205,480),(235,530),(440,690),(560,870),(770,1040),(800,1090),(955,1420),(1000,1560)],
  [(0,185),(200,580)], [(0,185),(62,305),(184,440),(200,575)], (450,540,1030,1120))
for n,a in(('dragon',D),('flowers',F)):
    Image.fromarray(a).save(f'{sys.argv[3]}/win_{n}.webp',quality=90,method=6)

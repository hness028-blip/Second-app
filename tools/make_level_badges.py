import numpy as np, cv2, json
from PIL import Image
D='/mnt/user-data/attachments/41c6981e-6509-584b-91df-827c520c24b8/'
fs=['88f4df04','0e8051d8','5e64f177','f7eb8757','166b31f3','e408c4ca','a3010e7a','28faaab9','a0e02837','00a80dea','de45d8d0']
info={}
for t,f in enumerate(fs):
    im=Image.open(D+f+'-image.png').convert('RGBA'); im=im.crop(im.getbbox())
    W=480; im=im.resize((W,int(im.height*W/im.width)),Image.LANCZOS)
    a=np.asarray(im).copy(); H=a.shape[0]
    rgb=a[...,:3].astype(np.float32)/255; mx=rgb.max(-1); mn=rgb.min(-1); sat=(mx-mn)/np.maximum(mx,1e-3)
    m=((mx>0.72)&(sat<0.30)).astype(np.uint8)
    x0=int(W*(0.40 if t<10 else 0.36)); m[:, :x0]=0
    m[:int(H*0.22)]=0; m[int(H*0.80):]=0
    # keep only big blobs (the digits), not small sparkles / gems
    n,lab,st,_=cv2.connectedComponentsWithStats(m)
    keep=np.zeros_like(m)
    for i in range(1,n):
        if st[i,cv2.CC_STAT_AREA]>150: keep[lab==i]=1
    ys,xs=np.where(keep>0)
    bx=(xs.min(),ys.min(),xs.max(),ys.max())
    x0,y0,x1,y1=max(0,bx[0]-10),max(0,bx[1]-8),min(W-1,bx[2]+10),min(H-1,bx[3]+8)
    if t==1: x1=min(x1,int(W*0.83))
    out=a[...,:3].astype(np.float32).copy()
    for y in range(y0,y1+1):
        L=a[y,max(0,x0-6):x0,:3].astype(np.float32).mean(0); R=a[y,x1:min(W,x1+6),:3].astype(np.float32).mean(0)
        f=np.linspace(0,1,x1-x0+1)[:,None]
        out[y,x0:x1+1]=L*(1-f)+R*f
    # soften the seams a little
    blur=cv2.GaussianBlur(out,(0,0),2.0)
    m=np.zeros((H,W),np.float32); m[y0:y1+1,x0:x1+1]=1; m=cv2.GaussianBlur(m,(0,0),3)[...,None]
    out=(out*(1-m)+blur*m)
    # keep the glossy top highlight: lighten the upper third like the plate
    out=np.clip(out,0,255).astype(np.uint8)
    res=np.dstack([out,a[...,3]])
    Image.fromarray(res,'RGBA').save('lv/lvbadge_%d.png'%t)
    # number area: centre and height as parts of the picture
    info[t]=[round((bx[0]+bx[2])/2/W,3), round((bx[1]+bx[3])/2/H,3), round((bx[3]-bx[1])/H,3), round(W/H,3)]
    print(t,info[t])
json.dump(info,open('lv/info.json','w'))

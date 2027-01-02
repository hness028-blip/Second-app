
from PIL import Image,ImageOps
import numpy as np,math
a=Image.open('fe.png');w,h=a.size;A=np.array(a).astype(float);yy,xx=np.mgrid[:h,:w]
ST=[(518,205,96),(233,512,64),(270,741,82),(886,872,88),(533,1137,50),(1100,462,26),(422,1108,24),(153,1028,18),(295,896,24),(728,1035,20)];ps=[]
for x,y,r in ST:
    d=np.hypot(xx-x,yy-y);m=np.clip((r-d)/6,0,1)
    if (x,y)==(518,205):m*=np.clip((562-xx)/6,0,1)*np.clip((262-yy)/14,0,1)
    p=A[y-r:y+r,x-r:x+r].copy();p[...,3]*=m[y-r:y+r,x-r:x+r];
    if (x,y)==(518,205):
        p[:,r:]=p[:,:r][:,::-1]; z=np.hypot(xx-x,yy-y)[y-r:y+r,x-r:x+r]; p[r+56:,:,3]=p[:r-56,:,3][::-1][:r-56]; p[r+56:,:,:3]=p[:r-56,:,:3][::-1]
    ps.append((x,y,r,Image.fromarray(p.round().astype(np.uint8),'RGBA')));A[...,3]*=1-m
b=ImageOps.mirror(Image.fromarray(A.round().astype(np.uint8),'RGBA'))
S=2000;o=Image.new('RGBA',(S,S));ox,oy=(S-w)//2,(S-h)//2;o.paste(b,(ox,oy));TH=57
# premultiplied turn, so that no edge colour creeps in
P=np.array(o).astype(float);P[...,:3]*=P[...,3:]/255;ch=[Image.fromarray(P[...,i].astype(np.float32)).rotate(TH,Image.BICUBIC) for i in range(4)];P=np.stack([np.array(c) for c in ch],2).clip(0,255);P[...,:3]=(P[...,:3]*255/np.maximum(P[...,3:],1)).clip(0,255);o=Image.fromarray(P.round().astype(np.uint8),'RGBA')
t=math.radians(TH)
for x,y,r,p in ps:
    X,Y=ox+w-1-x-S/2,oy+y-S/2;nx,ny=X*math.cos(t)+Y*math.sin(t),-X*math.sin(t)+Y*math.cos(t);o.alpha_composite(p,(int(round(nx+S/2-r)),int(round(ny+S/2-r))))
bb=o.getchannel('A').point(lambda v:255*(v>12)).getbbox();o=o.crop(bb);n=max(o.size)+20;q=Image.new('RGBA',(n,n));q.paste(o,((n-o.width)//2,(n-o.height)//2));q.resize((1024,1024),1).save('fh.png');print(o.size)

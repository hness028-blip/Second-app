# the 640 px cut-outs -> shinier: more light and depth in the gold, sparks on the brightest edges, a clean glow
import sys,os,numpy as np
from PIL import Image
from scipy import ndimage as nd
N=['star','clover','bell','cat','moon','diamond','rose','orb','shell','lamp'];os.makedirs('sh',exist_ok=True)
def star(s):
    y,x=np.mgrid[-s:s+1,-s:s+1]/s;r=np.hypot(x,y)
    a=np.exp(-np.abs(x)*26-np.abs(y)*3.6)+np.exp(-np.abs(y)*26-np.abs(x)*3.6)+.35*np.exp(-(r/.16)**2)+.22*np.exp(-(r/.38)**2)
    return np.clip(a,0,1)*np.clip((1-r)*4,0,1)
for n in N:
    im=np.array(Image.open(f'out/{n}.png')).astype(float)/255;c,a=im[...,:3],im[...,3];body=nd.binary_erosion(a>.97,iterations=2)
    L=c@np.array([.3,.59,.11])
    b=nd.gaussian_filter(L*body,7)/np.maximum(nd.gaussian_filter(body.astype(float),7),.05)   # local contrast: cut metal, not painted
    d=(L-b)*(.75)*body; c2=c+d[...,None]
    x=np.clip(c2,0,1);x=x*x*(3-2*x)*.45+x*.55                                                   # deeper darks, brighter lights
    g=x.mean(2,keepdims=True);x=np.clip(g+(x-g)*1.16,0,1)
    hi=np.clip((L-.80)/.16,0,1)*body;bl=nd.gaussian_filter(hi,5)*.55+nd.gaussian_filter(hi,14)*.45
    x=1-(1-x)*(1-(bl*.8)[...,None]*np.array([1,.90,.62]))
    x=np.where(body[...,None]|(a[...,None]>.9),x,c);A=a.copy()
    # sparks: the brightest places, apart from each other
    S=nd.gaussian_filter(hi,3)*nd.binary_erosion(body,iterations=6);k=0;pts=[]
    while k<6:
        y0,x0=np.unravel_index(S.argmax(),S.shape)
        if S[y0,x0]<.25:break
        pts.append((int(x0),int(y0)));yy,xx=np.ogrid[:640,:640];S=S*(np.hypot(xx-x0,yy-y0)>95);k+=1
    for i,(px,py) in enumerate(pts):
        s=[46,36,40,28,30,24][i];t=star(s);y1,y2,x1,x2=py-s,py+s+1,px-s,px+s+1
        if min(y1,x1)<0 or max(y2,x2)>640:continue
        t=t[...,None];x[y1:y2,x1:x2]=1-(1-x[y1:y2,x1:x2])*(1-t*np.array([1,.98,.9]));A[y1:y2,x1:x2]=np.maximum(A[y1:y2,x1:x2],t[...,0])
    # glow a bit wider and richer behind everything
    gl=nd.gaussian_filter(body.astype(float),13)*.50;GA=np.maximum(A,0);out=GA+gl*(1-GA);col=(x*GA[...,None]+np.array([1,.74,.16])*(gl*(1-GA))[...,None])/np.maximum(out[...,None],1e-3)
    Image.fromarray((np.dstack([col.clip(0,1),out.clip(0,1)])*255).round().astype(np.uint8),'RGBA').save(f'sh/{n}.png');print(n,pts)

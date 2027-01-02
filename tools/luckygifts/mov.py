# sh/<n>.png (640 px) -> the four pictures of the app: lk_ (moving, 240 px), still_lk_ (320), still_g_lk_ (200)
import numpy as np,math,sys,os
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
A='/home/user/second-app/assets/';M=dict(feather='peacock',star='star',clover='clover',bell='bell',cat='cat',moon='moon',diamond='diamond',rose='rose',orb='orb',shell='heart',lamp='lamp');F=24;Z=240
def star(s,f):
    y,x=np.mgrid[-s:s+1,-s:s+1]/s;r=np.hypot(x,y);return np.clip(np.exp(-np.abs(x)*16-np.abs(y)*3.4)+np.exp(-np.abs(y)*16-np.abs(x)*3.4)+.4*np.exp(-(r/.2)**2),0,1)*np.clip((1-r)*4,0,1)*f
Q=int(os.environ.get('Q','50'));F=int(os.environ.get('F','18'));OUT=os.environ.get('OUT',A)
def do(n):
    im=Image.open(f'sh/{n}.png');bb=im.getchannel('A').point(lambda v:255*(v>20)).getbbox();cx,cy=(bb[0]+bb[2])/2,(bb[1]+bb[3])/2;s=max(bb[2]-bb[0],bb[3]-bb[1])/2*1.03
    q=im.convert('RGBa').transform((720,720),Image.AFFINE,(2*s/720,0,cx-s,0,2*s/720,cy-s),Image.BICUBIC).convert('RGBA');k=M[n]
    q.resize((320,320),1).save(f'{OUT}still_lk_{k}.webp',quality=88,method=6);q.resize((200,200),1).save(f'{OUT}still_g_lk_{k}.webp',quality=90,method=6)
    b=q.resize((480,480),1);a0=np.array(b)[...,3]/255;L=(np.array(b)[...,:3]/255).mean(2);rng=np.random.RandomState(sum(map(ord,n)))
    ys,xs=np.where((a0>.97)&(L>.62));sel=rng.permutation(len(ys));P=[]
    for i in sel:
        p=(xs[i]/2,ys[i]/2)
        if 24<p[0]<216 and 24<p[1]<216 and all(math.hypot(p[0]-x,p[1]-y)>52 for x,y in P):P.append(p)
        if len(P)==6:break
    fr=[];yy,xx=np.mgrid[:Z,:Z]
    for f in range(F):
        t=f/F;w=math.sin(2*math.pi*t)
        r=b.convert('RGBa').rotate(2.6*w,Image.BICUBIC).resize((Z,Z),1).convert('RGBA');x=np.array(r).astype(float)/255;c,a=x[...,:3],x[...,3]
        d=(xx+yy*.45)/(Z*1.45);u=-.25+1.5*min(1,t/.62);g=np.exp(-((d-u)/.055)**2)*(t<.64)*np.clip((a-.6)/.35,0,1)*.62
        c=1-(1-c)*(1-g[...,None]*np.array([1,.97,.82]))
        an=math.radians(-2.6*w)
        for i,(px,py) in enumerate(P):
            v=max(0,math.sin(2*math.pi*(t+i/len(P))))**3
            if v<.05:continue
            X,Y=px-120,py-120;qx,qy=int(120+X*math.cos(an)-Y*math.sin(an)),int(120+X*math.sin(an)+Y*math.cos(an));z=int([22,16,19,14,20,15][i]*(.6+.4*v));y1,x1=max(0,qy-z),max(0,qx-z);y2,x2=min(Z,qy+z+1),min(Z,qx+z+1)
            m=star(z,v)[y1-qy+z:y2-qy+z,x1-qx+z:x2-qx+z];c[y1:y2,x1:x2]=1-(1-c[y1:y2,x1:x2])*(1-m[...,None]);a[y1:y2,x1:x2]=np.maximum(a[y1:y2,x1:x2],m)
        fr.append(Image.fromarray((np.dstack([c,a]).clip(0,1)*255).round().astype(np.uint8),'RGBA'))
    fr[0].save(f'{OUT}lk_{k}.webp',save_all=True,append_images=fr[1:],duration=2000//F,loop=0,quality=Q,alpha_quality=70,method=6,minimize_size=True)
    return k,[os.path.getsize(f'{OUT}{p}{k}.webp')//1024 for p in('lk_','still_lk_','still_g_lk_')]
if __name__=='__main__':
    with ProcessPoolExecutor(4) as e:
        for r in e.map(do,sys.argv[1:] or M):print(*r)

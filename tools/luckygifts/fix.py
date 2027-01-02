import numpy as np
from PIL import Image,ImageDraw,ImageFilter
from scipy import ndimage as nd
N=['feather','star','clover','bell','cat','moon','diamond','rose','orb','shell','lamp']
BG=np.array([12.5,16,33.3]);P=16
GL={'feather':(59,18),'moon':(60,34),'orb':(60,34),'lamp':(58,34)}   # right, bottom of the badge (1x), others are the small green one
for n in N:
    a=np.array(Image.open(f'c/{n}.png').convert('RGB')).astype(float);h,w=a.shape[:2]
    row=N.index(n)//4
    bad=np.zeros((h+2*P,w+2*P),bool);b=np.tile(BG,(h+2*P,w+2*P,1));b[P:P+h,P:P+w]=a
    bad[:P+(5 if row==0 else 0)]=1;bad[P+h:]=1;bad[:,:P]=1;bad[:,P+w:]=1
    X,Y={'feather':(58,18),'moon':(58,32),'orb':(58,32),'lamp':(56,32)}.get(n,(36 if n in('star','cat','shell') else 34,18 if row==0 else 32))
    X+=0;Y+=0
    m=np.zeros((h,w),bool);m[:Y+1,:X+1]=1
    # the badge has a round corner: keep what is outside it
    r=7;yy,xx=np.mgrid[:h,:w];m&=~((xx>X-r+1)&(yy>Y-r+1)&(np.hypot(xx-(X-r),yy-(Y-r))>r+1.3))
    bad[P:P+h,P:P+w]|=m
    if n in('star','clover','bell','cat','shell','rose','feather'):m[Y-5:Y+3,X-9:X+2]=1;bad[P:P+h,P:P+w]|=m
    b[bad]=BG
    if n=='orb':
        cx=77.3+P
        for y,x in np.argwhere(bad[P:P+h,P:P+w]):
            x2=int(round(2*cx-(x+P)))
            if x2<w+P:b[y+P,x+P]=b[y+P,x2]
        bad[P:P+h,P:P+w]=0
    if n=='lamp':
        k=12;im=Image.new('RGBA',(w*k,h*k));d=ImageDraw.Draw(im)
        t=np.linspace(0,1,160);K=np.array([(39.0,37.),(39.2,33.6),(37.6,30.2),(34.0,28.3),(30.0,29.2),(27.2,32.4)])
        from scipy.interpolate import CubicSpline
        C=CubicSpline(np.linspace(0,1,6),K)(t);T=np.gradient(C,axis=0);T/=np.linalg.norm(T,axis=1)[:,None];nn=np.stack([-T[:,1],T[:,0]],1)
        R=np.interp(t,[0,.5,.85,1],[3.5,3.1,2.6,2.9])
        for off,f,c in((0,1,(140,84,52)),(.14,.80,(192,124,78)),(.27,.56,(232,172,112)),(.38,.28,(255,230,180))):
            for p,q,rr in zip(C,nn,R):
                x,y=(p+np.array([-.75,-.66])*rr*off)*k;s=rr*f*k;d.ellipse((x-s,y-s,x+s,y+s),fill=c+(255,))
        x,y=C[-1]*k;d.ellipse((x-2.3*k,y-.5*k,x+2.1*k,y+1.0*k),fill=(112,62,38,255))
        L=np.array(im.resize((w,h),1)).astype(float);al=L[...,3:]/255;s=b[P:P+h,P:P+w];mk=(al[...,0]>.02)&(yy<=33)
        s[mk]=(s*(1-al)+L[...,:3]*al)[mk];bad[P:P+h,P:P+w]&=~(al[...,0]>.5)
    if n=='moon':
        k=12;im=Image.new('RGBA',(w*k,h*k));d=ImageDraw.Draw(im)
        d.polygon([(x*k,y*k) for x,y in((60,25.2),(57.2,26.6),(54.6,29.2),(52,31.6),(55,31.6),(60,28.6))],fill=(206,160,104,255));d.line([(x*k,y*k) for x,y in((60,25.9),(57.4,27.3),(54.9,29.8))],fill=(255,240,206,255),width=k)
        L=np.array(im.resize((w,h),1)).astype(float);al=L[...,3:]/255*m[...,None];q=b[P:P+h,P:P+w];q[:]=q*(1-al)+L[...,:3]*al;bad[P:P+h,P:P+w]&=~(al[...,0]>.4)
    if n=='bell':
        k=12;im=Image.new('RGBA',((w+2*P)*k,(h+2*P)*k));d=ImageDraw.Draw(im)
        for wd,c in((3.0,(196,136,10)),(1.9,(246,196,40)),(.8,(255,246,170))):
            d.arc(((70+15+P-2.0)*k,(1.9+P)*k,(70+28.6+P)*k,(18+P)*k),200,345,fill=c+(255,),width=int(wd*k)) if 0 else None
            A=np.linspace(0,1,120);pts=np.stack([83.5+P+14.3*A,P+5.2-2.9*np.sin(np.pi*A)],1)
            for x,y in pts*k:d.ellipse((x-wd*k/2,y-wd*k/2,x+wd*k/2,y+wd*k/2),fill=c+(255,))
        L=np.array(im.resize((w+2*P,h+2*P),1)).astype(float);al=L[...,3:]/255;mk=al[...,0]*(np.mgrid[:h+2*P,:w+2*P][0]<P+4.5);mk=mk[...,None]
        b=b*(1-mk)+L[...,:3]*mk;bad&=~(mk[...,0]>.5)
    # glow round the object by distance, used where the badge or the edge of the list hid it
    S=(b.max(2)>135)&~(bad);lab,c=nd.label(S,np.ones((3,3)));sz=nd.sum(S,lab,range(1,c+1));S=np.isin(lab,1+np.where(sz>120)[0])
    D=nd.distance_transform_edt(~S);ok=~nd.binary_dilation(bad,iterations=1)
    pr=np.array([np.median(b[ok&(D>=i+.5)&(D<i+1.5)],axis=0) if (ok&(D>=i+.5)&(D<i+1.5)).sum()>20 else BG for i in range(0,30)]);pr[16:]=BG
    print(n,pr[:12,0].round())
    G=np.stack([np.interp(D,np.arange(1,31),pr[:,c]) for c in range(3)],2)
    f=bad.astype(float)[...,None]
    b=b*(1-f)+G*f if n!='orb' else b
    Image.fromarray(np.clip(b,0,255).round().astype(np.uint8)).save(f'fx/{n}.png')

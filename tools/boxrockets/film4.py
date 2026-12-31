# the flight of one Treasure Rocket: film4.py <1..4> [frames]. The film of the golden rocket gift, one rocket per box, each bigger and richer
import numpy as np,sys,os
from PIL import Image,ImageFilter
from multiprocessing import Pool
W,H=540,1200;Z=1.2;PW,PH=int(W*Z),int(H*Z);FPS=20;T=8.0;KN=int(sys.argv[1]);LEN=[6.0,6.6,7.3,8.0][KN-1];N=int(LEN*FPS);SZ=[.66,.78,.90,1.0][KN-1]
ENG=[[(0,1.05)],[(-.04,.8),(.04,.8),(-.08,.45),(.08,.45)],[(0,1.),(-.047,.75),(.047,.75),(-.094,.6),(.094,.6)],[(0,1.),(-.05,.8),(.05,.8),(-.103,.7),(.103,.7),(-.15,.5),(.15,.5)]][KN-1]
HOT=np.array([(.35,.66,1.),(1,.50,.16),(.80,.42,1.),(1,.66,.18)][KN-1]);NB=np.array([(.16,.50,.95),(.95,.24,.16),(.72,.22,.95),(.90,.56,.12)][KN-1])
rk=Image.open('/tmp/rk/r%d.png'%KN+'');rk.load() # 520x1000
rng=np.random.default_rng(7)
def ss(t,a,b):
    x=np.clip((t-a)/(b-a),0,1);return x*x*(3-2*x)
def lerp(a,b,x):return a+(b-a)*x
def pose(t):
    """centre, height, angle(deg, to the right)"""
    sh=(ss(t,.3,1.0)*(1-ss(t,3.2,4.4)))*3.2
    jx=np.sin(t*61)*sh;jy=np.cos(t*53)*sh*.7
    x=lerp(270,205,ss(t,3.3,5.0));y=lerp(700,520,ss(t,1.5,3.4));y=lerp(y,640,ss(t,3.4,5.1))
    h=lerp(760,700,ss(t,1.4,3.2));h=lerp(h,470,ss(t,3.3,5.0));a=lerp(0,30,ss(t,3.4,5.1))
    k=np.clip((t-5.1)/1.75,0,1);k=k**2.1
    x=lerp(x,452,k);y=lerp(y,232,k**1.25);h=h*(1-.955*k**.8);a=a+16*np.sin(k*np.pi*.9)
    return x+jx,y+jy+.465*760*(1-SZ)*(1-ss(t,1.5,3.4)),h*SZ,a
def V(t):return 760*ss(t,1.35,2.7)*(1-ss(t,3.6,4.9))
tt=np.linspace(0,T,2001);D_=np.concatenate([[0],np.cumsum(V((tt[1:]+tt[:-1])/2)*(T/2000))])
D=lambda t:np.interp(t,tt,D_)
def thr(t):return ss(t,.35,1.1)*(1-ss(t,6.7,6.95))
SP={}
def spr(r):
    r=max(2,int(round(r)));r=r if r<24 else r//4*4
    if r not in SP:
        n=int(r*3.8)|1;c=n//2;q=np.mgrid[0:n,0:n]-c;d=(q[0]**2+q[1]**2);SP[r]=(np.exp(-d/(r*r*.9))*np.clip(1-d/(c*c+1),0,1)**1.5).astype(np.float32)
    return SP[r]
def add(B,x,y,r,v):
    x*=Z;y*=Z;r*=Z
    s=spr(r);n=s.shape[0];x0=int(x)-n//2;y0=int(y)-n//2
    a=max(0,x0);b=max(0,y0);c=min(PW,x0+n);d=min(PH,y0+n)
    if a<c and b<d:B[b:d,a:c]+=s[b-y0:d-y0,a-x0:c-x0]*v
# fire trail bits, one list for the whole film
M=4600;te=np.sort(rng.uniform(.35,6.85,M));rnd=rng.normal(size=(M,4)).astype(np.float32);ru=rng.random((M,3))
# smoke puffs
K=400;ks=np.sort(.45+rng.random(K)**1.2*2.6);kr=rng.normal(size=(K,4));ku=rng.random((K,3))
def noise(h,w,o,seed):
    r=np.random.default_rng(seed);z=np.zeros((h,w),np.float32)
    for i in range(o):
        k=2**(i+2);g=Image.fromarray(r.random((max(3,round(k*h/max(w,h)))+2,max(3,round(k*w/max(w,h)))+2)).astype(np.float32));z+=np.asarray(g.resize((w,h),3))/1.75**i
    z-=z.min();return z/z.max()
PF=[]
for i in range(6):
    n=300;q=(np.mgrid[0:n,0:n]-n/2)/(n/2);r=np.hypot(*q);nz=noise(n,n,7,50+i)
    a=np.clip((1-r-.42*(1-nz))*2.4,0,1)*np.clip((1-r)*3,0,1)
    l=np.clip(.5-q[0]*.45-q[1]*.15+(nz-.5)*1.1,0,1)
    PF.append((a.astype(np.float32),l.astype(np.float32)))
tile=lambda z:z;NEB=tile(noise(PH,PW,8,3));NE2=tile(noise(PH,PW,7,9));NEB=np.concatenate([NEB,NEB[::-1]]);NE2=np.concatenate([NE2,NE2[::-1]])
S=620;sx=rng.random(S)*W;sy=rng.random(S)*(H+80);sz=rng.random(S)**5;sp=rng.random(S)*6
# Earth, a big ball at the bottom
def earth():
    R=620*Z;w=PW;h=int(520*Z);yy,xx=np.mgrid[0:h,0:w].astype(np.float32);dx=(xx-w*.62)/R;dy=(yy-60*Z-R)/R;r=np.hypot(dx,dy)
    z=np.sqrt(np.clip(1-r*r,0,1));nz=noise(h,w,8,21);n2=noise(h,w,8,33);land=np.clip((nz-.52)*18,0,1)[...,None]
    sea=np.array([4,22,62])+np.array([10,52,96])*n2[...,None];ld=np.array([34,34,24])+np.array([84,68,40])*n2[...,None]
    c=sea*(1-land)+ld*land;cl=np.clip((noise(h,w,8,44)-.53)*3.4,0,1)[...,None];c=c*(1-cl*.75)+np.array([235,240,250])*cl*.75
    lit=np.clip(-dx*.45-dy*.95+z*.15,0,1)[...,None]**1.4;c=c*(.10+1.0*lit)
    city=(np.random.default_rng(5).random((h,w))>.972)*np.clip((nz-.55)*8,0,1);city=np.asarray(Image.fromarray((city*255).astype('uint8')).filter(ImageFilter.GaussianBlur(1)),np.float32)/70
    c+=city[...,None]*np.array([255,190,80])*(1-lit)
    rim=np.exp(-np.abs(r-1)*np.where(r>1,26,14))[...,None];c+=rim*np.array([150,205,255])*1.05
    a=np.clip((1-r)*R+.5,0,1);a=np.maximum(a,rim[...,0]*(r>1)*.95)
    return c.clip(0,255).astype(np.float32)/255,a.astype(np.float32)
EC,EA=earth()
FX=[0,.10,.28,.55,.95,1.6,2.6];FC=np.array([[(0,24,120),(4,56,190),(20,112,246),(70,176,255),(150,222,255),(226,248,255),(255,255,255)],
 [(120,6,0),(196,24,2),(248,66,10),(255,130,34),(255,196,90),(255,242,200),(255,255,250)],
 [(56,0,120),(110,14,196),(176,52,246),(224,112,255),(250,180,255),(255,238,255),(255,255,255)],
 [(120,20,0),(190,48,2),(246,98,8),(255,160,30),(255,215,96),(255,246,200),(255,255,250)]][KN-1],np.float32)/255
# fireworks round the star: more of them for a bigger rocket
BU=[(6.75,150,300,(255,90,120)),(6.85,400,470,(90,190,255)),(6.95,130,560,(255,215,90)),(6.8,300,120,(120,255,170)),(7.0,330,640,(230,120,255)),(6.9,90,130,(255,150,60)),(7.02,470,720,(120,240,255)),(7.05,230,410,(255,255,255))][:[1,3,5,8][KN-1]]
BA=rng.random((8,90))*6.283;BV=.35+.65*rng.random((8,90))**.5
def frame(i):
    t=i/FPS*T/LEN;C=np.zeros((PH,PW,3),np.float32);A=np.zeros((PH,PW),np.float32)
    def over(col,a):
        nonlocal C,A
        a=a.clip(0,1);C=C*(1-a[...,None])+col*a[...,None];A=A*(1-a)+a
    def light(F,k=1.):
        nonlocal C,A
        col=np.stack([np.interp(F,FX,FC[:,j]) for j in range(3)],-1).astype(np.float32);a=(1-np.exp(-F*2.6*k)).astype(np.float32)
        C=C*(1-a[...,None]*.92)+col*a[...,None];A=A+(1-A)*a;np.minimum(C,1,out=C)
    end=1-ss(t,7.45,7.98)
    # space
    k=ss(t,1.3,3.0)*.93*end
    if k>0:
        sh=int(D(t)*.10*Z)%(2*PH);nb=np.roll(NEB,sh,0)[:PH,:,None];n2=np.roll(NE2,int(sh*1.9)%(2*PH),0)[:PH,:,None]
        g=(np.clip((nb-.42)/.58,0,1)**1.25)*1.15
        over((np.array([.022,.022,.075])+g*NB*.62+np.clip((n2-.55)*2.2,0,1)**1.6*np.array([.22,.30,.62])*.6).astype(np.float32),np.full((PH,PW),k,np.float32))
        F=np.zeros((PH,PW),np.float32);v=V(t)
        for j in range(S):
            y=(sy[j]+D(t)*(.25+.75*sz[j]))%(H+80)-40;b=(.35+sz[j]*1.1)*(.7+.3*np.sin(t*5+sp[j]));L=int(v*.028*(.25+.75*sz[j])/3)
            for q in range(L+1):add(F,sx[j],y-q*3,1.2+sz[j]*1.4,b*k)
        for t0,X0,Y0,vx,vy in((2.5,470,90,-420,300),(4.3,80,60,460,250),(5.6,330,60,-380,330)):
            u=(t-t0)/.75
            if 0<u<1:
                for q2 in range(46):add(F,X0+vx*(u-q2*.006),Y0+vy*(u-q2*.006),2.6*(1-q2/50),1.5*np.sin(u*np.pi)*(1-q2/46)**1.5)
        st=1-np.exp(-F*1.6);C+=st[...,None]*np.array([1,.96,.86],np.float32);np.minimum(C,1,out=C);A=A+(1-A)*st
        ey=int(lerp(1290,850,ss(t,3.1,5.2))*Z)
        if ey<PH:
            n=min(int(520*Z),PH-ey);e=np.zeros((PH,PW,3),np.float32);a=np.zeros((PH,PW),np.float32);e[ey:ey+n]=EC[:n];a[ey:ey+n]=EA[:n]
            if ey+n<PH:e[ey+n:]=EC[-1];a[ey+n:]=1
            over(e,a*end)
    x,y,h,an=pose(t);th=np.radians(an);ax=np.array([np.sin(th),-np.cos(th)]) # forward
    nz=np.array([x,y])-ax*h*.455;q=thr(t);sc=h/760
    # glow on the ground
    F=np.zeros((PH,PW),np.float32)
    gy=1062+D(t)
    if gy<H+200 and t<3:
        for a in np.linspace(0,2*np.pi,90,endpoint=False):
            rr=1+.05*np.sin(t*7);add(F,270+np.cos(a)*215*rr,gy+np.sin(a)*44*rr,5,.5*ss(t,0,.5)*(.6+.6*np.cos(a-t*5)**2))
        add(F,270,gy,150,.5*q);light(F)
    # rings of light round the rocket
    def ring(front):
        F=np.zeros((PH,PW),np.float32);on=ss(t,.15,.9)*(1-ss(t,4.6,5.3))
        if on<=0:return
        for m,(off,rx,ry,w) in enumerate(((.16,.36,.09,-2.8),(-.12,.33,.075,3.4),(.02,.42,.10,2.6),(.30,.44,.10,-3.2))[:KN]):
            for u in np.linspace(0,1,150):
                a=u*4.4+t*w+m*2;s=np.sin(a)
                if (s>0)!=front:continue
                pp=np.array([x,y])+ax*(-off*h)+np.array([np.cos(a)*rx*h*np.cos(th)+0,s*ry*h+np.cos(a)*rx*h*np.sin(th)*.6+np.cos(a)*18])
                add(F,pp[0],pp[1],2.2+3*u**4,(.12+.9*u**2.5)*on)
        light(F)
    ring(False)
    # smoke of the start
    for j in range(K):
        g=t-ks[j]
        if g<0:break
        life=2.6+ku[j,0]*1.6
        if g>life:continue
        side=np.sign(kr[j,0]);px=270+side*(18+ (1-np.exp(-g*1.9))*(70+abs(kr[j,0])*135));py=1085+D(t)-D(ks[j])*.0-(1-np.exp(-g*.8))*(30+110*ku[j,1])+kr[j,1]*12
        py=1085+(D(t)-D(ks[j]))*.9-(1-np.exp(-g*.8))*(20+130*ku[j,1])+kr[j,1]*14 if ks[j]>1.4 else 1085+D(t)*.9-(1-np.exp(-g*.8))*(20+130*ku[j,1])+kr[j,1]*14
        r=int((38+84*(1-np.exp(-g*1.1))*(.5+.7*ku[j,2]))*Z);pxo=px;px*=Z;py*=Z
        if py-r>PH or px+r<0 or px-r>PW:continue
        a,l=PF[j%6];n=2*r;ra=np.asarray(Image.fromarray(a).resize((n,n),2));rl=np.asarray(Image.fromarray(l).resize((n,n),2))
        x0,y0=int(px)-r,int(py)-r;a0,b0,c0,d0=max(0,x0),max(0,y0),min(PW,x0+n),min(PH,y0+n)
        if a0>=c0 or b0>=d0:continue
        ra=ra[b0-y0:d0-y0,a0-x0:c0-x0]*(1-ss(g,life*.45,life))*ss(g,0,.12)*.82;rl=rl[b0-y0:d0-y0,a0-x0:c0-x0,None]
        near=np.exp(-((pxo-270)/150)**2)*q;hot=np.clip(1-g/1.3,0,1)*.6+near*.4
        col=np.array([.44,.30,.20])*(1-rl)+np.array([1,.90,.74])*rl;col=col*(1-hot*.55)+HOT*(.45+.65*rl)*hot*.55
        s=slice(b0,d0),slice(a0,c0);C[s]=C[s]*(1-ra[...,None])+col*ra[...,None];A[s]=A[s]*(1-ra)+ra
    # fire: trail bits left behind, then the jet
    F=np.zeros((PH,PW),np.float32)
    lo=np.searchsorted(te,t-2.4);hi=np.searchsorted(te,t)
    for j in range(lo,hi):
        g=t-te[j];life=(.55+ru[j,0]*.6) if te[j]<4.6 else (.8+ru[j,0]*1.5)
        if g>life:continue
        X,Y,h2,a2=pose(te[j]);t2=np.radians(a2);f=np.array([np.sin(t2),-np.cos(t2)]);p=np.array([X,Y])-f*h2*.47;s2=h2/760
        sp_=(620+260*ru[j,1])*s2*(1 if te[j]<4.6 else .5);side=np.array([f[1],-f[0]])
        p=p-f*sp_*(1-np.exp(-g*1.7))/1.7+side*rnd[j,0]*(8+58*g)*s2*(1 if te[j]<4.6 else .55)+np.array([0,(D(t)-D(te[j]))*.35])
        if p[1]>1075 and t<2.0:p=np.array([p[0]+np.sign(rnd[j,1])*(p[1]-1075)*1.1,1075+rnd[j,2]*8])
        u=g/life;z=ru[j,2]
        if z<.45:add(F,p[0],p[1],max(1.3,1.9*np.sqrt(s2)),1.5*(1-u)*q**.3)
        else:add(F,p[0],p[1],(13+34*u)*max(s2,.10)*(.7+.6*ru[j,1]),.27*(1-u)**1.3)
    fl=.92+.08*np.sin(t*47)+.05*np.sin(t*71)
    if q>0:
        L=(330+40*np.sin(t*23))*sc*q*fl*(1+.35*ss(t,5.1,6))
        for e,w in ENG:
            o=nz+np.array([np.cos(th),np.sin(th)])*e*h+ax*(.04*h if abs(e)>.07 else 0)
            for u in np.linspace(0,1,44):
                wob=np.sin(t*39+u*13+e*90)*7*u*sc;p=o-ax*L*u*w+np.array([np.cos(th),np.sin(th)])*wob
                add(F,p[0],p[1],max(2,(15+30*u)*sc*(1-.55*u)*(1.15 if w>.7 else .8)),.62*(1-u)**1.15*w*q)
        for q3 in range(1,6):p=nz-ax*(L*.15*q3);add(F,p[0],p[1],max(2,(13-q3*1.5)*sc),(.75-.11*q3)*q*(.8+.2*np.sin(t*57+q3)))
        add(F,nz[0]-ax[0]*30*sc,nz[1]-ax[1]*30*sc,max(5,120*sc),.42*q*fl)
    light(F)
    # the rocket
    if h>16 and t<6.95:
        x*=Z;y*=Z;h*=Z
        im=rk.resize((max(4,int(h*.62)),max(8,int(h))),1).rotate(-an,3,True);a=np.asarray(im,np.float32)/255
        n,m=a.shape[:2];x0,y0=int(round(x-m/2)),int(round(y-n/2));a0,b0,c0,d0=max(0,x0),max(0,y0),min(PW,x0+m),min(PH,y0+n)
        a=a[b0-y0:d0-y0,a0-x0:c0-x0];s=slice(b0,d0),slice(a0,c0);al=a[...,3:]*ss(t,0,.35)
        col=a[...,:3].copy();
        # a shine runs over it
        yy,xx=np.mgrid[b0:d0,a0:c0];d=((xx-x)*ax[0]+(yy-y)*ax[1])/h+((xx-x)*np.cos(th)+(yy-y)*np.sin(th))/h*.5
        col+=np.exp(-((d-(((t*.62)%1.3)*1.4-.75))/.035)**2)[...,None]*.55
        dn=np.clip(-((xx-x)*ax[0]+(yy-y)*ax[1])/h-.18,0,1)[...,None];col+=dn*q*HOT*.8
        col=col.clip(0,1);C[s]=C[s]*(1-al)+col*al;A[s]=A[s]*(1-al[...,0])+al[...,0]
        x/=Z;y/=Z;h/=Z
        F=np.zeros((PH,PW),np.float32);add(F,nz[0]-ax[0]*8*sc,nz[1]-ax[1]*8*sc,max(3,42*sc),.75*q*fl);light(F)
    ring(True)
    # the star at the end
    if t>6.55:
        X,Y,_,_=pose(6.9);z=np.sin(np.clip((t-6.55)/1.35,0,1)**.55*np.pi);F=np.zeros((PH,PW),np.float32)
        add(F,X,Y,60*z+4,1.6*z);add(F,X,Y,170*z+4,.32*z)
        for q2 in range(1,130):
            v=1.3*z*(1-q2/130)**2.2
            for dx,dy,l in((1,0,2.6),(-1,0,2.6),(0,1,2.6),(0,-1,2.6),(.7,.7,1.),(-.7,.7,1.),(.7,-.7,1.),(-.7,-.7,1.)):
                if l>2 or q2<90:add(F,X+dx*q2*l,Y+dy*q2*l,3,v*(1 if l>2 else .5))
        rr=(t-6.8)*330
        if rr>0:
            for a in np.linspace(0,2*np.pi,220,endpoint=False):add(F,X+np.cos(a)*rr,Y+np.sin(a)*rr*.42,3,.5*(1-ss(t,6.9,7.9)))
        light(F)
    for b,(t0,X,Y,co) in enumerate(BU):
        g=t-t0
        if g<=0:continue
        F=np.zeros((PH,PW),np.float32);d=(1-np.exp(-g*3.2))*(70+22*KN);fa=max(0,1-g/1.0)
        for a,v in zip(BA[b],BV[b]):
            for k2 in range(5):
                e=d*v*(1-k2*.07);add(F,X+np.cos(a)*e,Y+np.sin(a)*e+46*g*g,2.4-k2*.3,1.5*fa*(1-k2/5))
        add(F,X,Y,26,1.5*max(0,1-g*4));q2=(1-np.exp(-F*2.2))[...,None];c=np.array(co,np.float32)/255;w2=np.clip(F-.9,0,1)[...,None]
        C=C*(1-q2)+(c*(1-w2)+w2)*q2;A=A+(1-A)*q2[...,0]
    C*=end;A*=end
    o=np.concatenate([(C/np.maximum(A,1e-3)[...,None]).clip(0,1),A.clip(0,1)[...,None]],2)
    Image.fromarray((o*255+.5).astype('uint8'),'RGBA').save('/tmp/rk/f%d/%03d.png'%(KN,i));return i
if __name__=='__main__':
    os.makedirs('/tmp/rk/f%d'%KN,exist_ok=True);L=[int(a) for a in sys.argv[2:]] or range(N)
    with Pool(int(os.environ.get('J','1'))) as p:p.map(frame,L,chunksize=1)

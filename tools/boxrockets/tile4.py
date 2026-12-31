# the small moving picture of one rocket for the tiles: tile4.py <1..4> -> room_rktN.webp
import sys,os
sys.argv=[sys.argv[0],sys.argv[1]]
from film4 import *
import film4
rg=np.random.default_rng(4);sa=rg.random((26,4));fr=[];M=20
TW,TH=250,400;K=.42
def one(i):
    p=i/M*2*np.pi;C=np.zeros((TH*2,TW*2,3),np.float32);A=np.zeros((TH*2,TW*2),np.float32);film4.PW,film4.PH=TW*2,TH*2;film4.Z=1.
    h=(600+100*(SZ-.66)/.34);x=250;y=345+5*np.sin(p);F=np.zeros((TH*2,TW*2),np.float32);sc=h/760;b=y+h*.455;L=130*(.8+.35*SZ)*(1+.10*np.sin(p*3))
    for e,w in ENG:
        for u in np.linspace(0,1,34):add(F,x+e*h+np.sin(p*2+u*9+e*90)*6*u*sc,b+L*u*w-(.04*h if abs(e)>.07 else 0),max(2,(15+30*u)*sc*(1-.55*u)*(1.15 if w>.7 else .8)),.62*(1-u)**1.15*w)
    add(F,x,b+24*sc,100*sc,.36)
    for a,c,d,e in sa:
        u=(c+i/M)%1;add(F,x+(a-.5)*170*u*(.6+SZ*.6),b+20+u*(L*1.15),2.6,1.5*np.sin(u*np.pi))
    col=np.stack([np.interp(F,FX,FC[:,j]) for j in range(3)],-1);a=1-np.exp(-F*2.6);C=col*a[...,None];A=a
    im=np.asarray(rk.resize((int(h*.62),int(h)),1),np.float32)/255;n,m=im.shape[:2];x0,y0=int(x-m/2),int(y-n/2);x1=max(0,-x0);im=im[max(0,-y0):,x1:];s=slice(max(0,y0),max(0,y0)+im.shape[0]),slice(x0+x1,min(TW*2,x0+x1+im.shape[1]));im=im[:,:s[1].stop-s[1].start]
    c=im[...,:3].copy();yy,xx=np.mgrid[s[0],s[1]];d=(yy-y)/h-(xx-x)/h*.5;c+=np.exp(-((d-(1.7*(i/M)-.85))/.035)**2)[...,None]*.5;c=c.clip(0,1);al=im[...,3:]
    C[s]=C[s]*(1-al)+c*al;A[s]=A[s]*(1-al[...,0])+al[...,0]
    o=np.concatenate([(C/np.maximum(A,1e-3)[...,None]).clip(0,1),A.clip(0,1)[...,None]],2);return Image.fromarray((o*255+.5).astype('uint8'),'RGBA').resize((188,300),1)
if __name__=='__main__':
    fr=[one(i) for i in range(M)];o='/home/user/second-app/assets/room_rkt%d.webp'%KN
    fr[0].save(o,save_all=True,append_images=fr[1:],duration=60,loop=0,quality=80,alpha_quality=85,method=4);print(o,os.path.getsize(o))

# green screen picture -> clean cut-out: python key.py in.png out.png
import sys,numpy as np
from PIL import Image
from scipy import ndimage as nd
a=np.array(Image.open(sys.argv[1]).convert('RGB')).astype(float);r,g,b=a.transpose(2,0,1)
B=np.median(a[:20].reshape(-1,3),0);k=np.clip((g-np.maximum(r,b))/(B[1]-max(B[0],B[2])),0,1)
core=k>.80;lab,n=nd.label(core);ids=np.arange(1,n+1);sz=nd.sum(core,lab,ids);big=np.isin(lab,ids[sz>20000])
inside=nd.distance_transform_edt(~big);mk=nd.mean(k,lab,ids);md=nd.minimum(inside,lab,ids)
# closed pockets of the screen count as screen too; a zone x,y,r given on the command line stays (greens of the object)
yy,xx=np.mgrid[:k.shape[0],:k.shape[1]];Z=np.zeros(k.shape,bool)
for q in sys.argv[3:]:x,y,r_=map(float,q.split(','));Z|=np.hypot(xx-x,yy-y)<r_
inz=nd.mean(Z,lab,ids);core=big|np.isin(lab,ids[(sz>60)&(mk>.88)&(inz<.5)]);big=core
g2=np.clip((g-np.maximum(b,.8*r+.2*b))/(B[1]-B[2]),0,1) # light: gold, not lemon
# the object itself: dark or blue/teal pixels, which gold light over green never gives, closed to one body
own=(a.max(2)<185)|(b>75);own=nd.binary_opening(nd.binary_closing(own&~core,iterations=3),iterations=4);lab,n=nd.label(own);sz=nd.sum(own,lab,range(1,n+1));own=lab==1+np.argmax(sz)
own=nd.binary_fill_holes(nd.binary_closing(own,iterations=9))&~core
far=nd.distance_transform_edt(~core);P=own*np.clip((far-2.5)/3,0,1)
P=np.minimum(P,np.clip(nd.distance_transform_edt(own)/3,0,1))
out=nd.distance_transform_edt(~big)
P=P*(1-np.clip((k-.42)/.2,0,1)*(1-np.clip((out-22)/24,0,1)))
P=P*(1-np.clip((k-.74)/.1,0,1)*(1-np.clip((out-80)/20,0,1)))
A=1-g2*(1-P);A=np.clip((A-.035)/.965,0,1)
C=(a-(1-A[...,None])*B)/np.maximum(A[...,None],.02)
lim=np.maximum(.8*C[...,0]+.2*C[...,2],C[...,2]);C[...,1]=np.where(P>=1,C[...,1],np.minimum(C[...,1],lim*(1-P)+C[...,1]*P))
o=np.dstack([np.clip(C,0,255),A*255]).round().astype(np.uint8);im=Image.fromarray(o,'RGBA');im.save(sys.argv[2])
np.savez("dbg.npz",k=k,big=big,own=own,P=P,out=out,g=g)

# the app's picture from /tmp/cp/sf: every second frame, cut around the heart, glow faded out before the edge
import sys,numpy as np
from PIL import Image
z=1080/480;X,Y=round(490*z),round(236*z);y,x=np.mgrid[0:195,0:404]
F=np.clip(np.minimum(np.minimum(x,403-x)/20,np.minimum(y,194-y)/26),0,1);F=F*F*(3-2*F)
fr=[]
for i in range(0,180,2):
    a=Image.open(f'/tmp/cp/sf/{i:03d}.png');c=Image.new('RGBA',(X,Y));c.paste(a.crop((round(20*z),round(36*z),1080,round(272*z))),(0,0))
    c=np.asarray(c.resize((404,195),Image.LANCZOS)).copy();c[...,3]=(c[...,3]*F).astype(np.uint8);c[c[...,3]<4]=0;fr.append(Image.fromarray(c))
fr[0].save(sys.argv[1],save_all=True,append_images=fr[1:],duration=67,loop=0,quality=66,alpha_quality=75,method=4)

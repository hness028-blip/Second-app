import numpy as np
from PIL import Image
import colorsys
def put(k,src,hue=0,sat=1):
    im=Image.open(f'/tmp/w/th_{src}.png').convert('RGBA').resize((240,240),Image.LANCZOS)
    if hue or sat!=1:
        a=im.split()[3]; q=np.array(im.convert('RGB').convert('HSV')).astype(int); m=(q[...,0]<8)|(q[...,0]>50)  # the gold stays gold
        q[...,0]=np.where(m,(q[...,0]+int(hue*255/360))%256,q[...,0]); im=Image.fromarray(q.astype(np.uint8),'HSV').convert('RGB'); im.putalpha(a)
    im.save(f'/home/user/second-app/assets/vcard_cp_{k}.webp','WEBP',quality=88,method=6); return im
L=[put('couple','love'),put('brother','brother'),put('sister','sister'),put('friend','friend'),put('cousin','friend',160),put('relative','sister',-40)]
s=Image.new('RGBA',(1440,240),(40,30,80,255))
for i,x in enumerate(L): s.alpha_composite(x,(i*240,0))
s.save('/tmp/w/seats.png')

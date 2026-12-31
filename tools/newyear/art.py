import numpy as np, math, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops
A='/home/user/second-app/assets/'
def burst(S,c1,c2,seed,rays=64,grav=.10):
    """one firework as light on black, S px"""
    r=random.Random(seed); K=2; W=S*K
    im=Image.new('RGB',(W,W)); d=ImageDraw.Draw(im); tips=[]
    for i in range(rays):
        # even directions on a sphere, seen from the front
        z=1-2*(i+.5)/rays; ph=i*2.399963+seed; q=math.sqrt(1-z*z)
        dx,dy=q*math.cos(ph),q*math.sin(ph); L=W*.43*r.uniform(.86,1.04)
        P=[]
        for k in range(41):
            t=k/40; e=1-(1-t)**2.2
            P.append((W/2+dx*L*e, W/2+dy*L*e+W*grav*t*t*.6))
        for k in range(8,40):
            t=k/40; m=t**1.5
            col=tuple(int((c1[j]*(1-t)+c2[j]*t)*m) for j in range(3))
            d.line([P[k],P[k+1]],fill=col,width=max(1,int(K*(.6+1.5*t)*S/420)))
        tips.append((P[40],r.uniform(.6,1)))
    for (x,y),m in tips:
        w=K*S/420*3.0*m; d.ellipse([x-w,y-w,x+w,y+w],fill=tuple(int(v+(255-v)*.35) for v in c2))
        for _ in range(3):
            a,b=x+r.gauss(0,W*.022),y+r.gauss(0,W*.022);w2=K*S/420*1.1
            d.ellipse([a-w2,b-w2,a+w2,b+w2],fill=c2)
    a=np.asarray(im,float)
    g=np.asarray(im.filter(ImageFilter.GaussianBlur(W*.006)),float)*1.5+np.asarray(im.filter(ImageFilter.GaussianBlur(W*.022)),float)*1.3
    yy,xx=np.mgrid[0:W,0:W]; rr=np.hypot(xx-W/2,yy-W/2)/(W/2)
    if max(c2)-min(c2)>140: a=a*.95
    core=np.exp(-(rr/.10)**2)[...,None]*np.array([255,235,190])*.9+np.exp(-(rr/.45)**2)[...,None]*np.array(c1)*.16
    o=np.clip(a+g+core*(np.clip(1-rr,0,1)[...,None]),0,255)
    return Image.fromarray(o.astype('uint8')).resize((S,S),Image.LANCZOS)
def addto(img,b,cx,cy,k=1):
    l=Image.new('RGB',img.size); l.paste(b,(int(cx-b.width/2),int(cy-b.height/2)))
    if k!=1:l=l.point(lambda v:int(v*k))
    a=np.asarray(img,float)/255; c=np.asarray(l,float)/255
    return Image.fromarray(((1-(1-a)*(1-c))*255).astype('uint8'))
GOLD=((255,190,80),(255,214,120)); RED=((255,90,60),(255,150,110)); PINK=((255,120,150),(255,190,200)); WHITE=((255,220,170),(255,244,220))
B={'gold':burst(420,*GOLD,1,90),'red':burst(420,*RED,2,80),'pink':burst(420,*PINK,3,70),'white':burst(420,*WHITE,4,110)}
def toalpha(b):
    a=np.asarray(b,float); m=a.max(2); rgb=np.where(m[...,None]>0,a/np.maximum(m[...,None],1)*255,0)
    return Image.fromarray(np.dstack([rgb,m]).astype('uint8'),'RGBA')
for k,b in B.items(): toalpha(b).save(f'a/fw_{k}.png')
# header: our own sunset palace, night deeper on top, fireworks
p=Image.open(A+'home_header_bg.jpg').convert('RGB')
H=720; a=np.asarray(p,float)
y=np.linspace(0,1,H)[:,None,None]
night=np.array([52,8,14.]); 
f=np.clip(1-y/.62,0,1)**.8*.72
h=a*(1-f)+night*f*(.55+.45*y)+0
h=(h/255)**1.06*255
im=Image.fromarray(np.clip(h,0,255).astype('uint8'))
for n,cx,cy,s,k in [('gold',250,170,330,1),('red',420,70,230,.95),('white',905,140,400,1),('pink',735,330,190,.9),('gold',1010,360,230,.85),('red',130,390,170,.75),('gold',560,350,150,.6)]:
    im=addto(im,B[n].resize((s,s),Image.LANCZOS),cx,cy,k)
r=random.Random(5); s=Image.new('RGB',im.size); d=ImageDraw.Draw(s)
for _ in range(150):
    x,y0=r.uniform(0,1080),r.uniform(0,640); w=r.choice([1,1,1.5,2.4]); d.ellipse([x-w,y0-w,x+w,y0+w],fill=(255,205,120))
s=ImageChops.add(s,s.filter(ImageFilter.GaussianBlur(4)),scale=.6)
im=ImageChops.screen(im,s); im.save('a/header.png')

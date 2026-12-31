import sys; sys.path.insert(0,'/tmp/w')
src=open('/tmp/w/art.py').read().split('# header:')[0]; exec(src)
from PIL import Image
import numpy as np
B.update({'blue':burst(420,(40,110,255),(80,180,255),7,80),'green':burst(420,(10,220,90),(70,255,140),8,84),'violet':burst(420,(150,40,255),(200,110,255),9,90),'rose':burst(420,(255,20,120),(255,80,165),10,90)})
for k in ('blue','green','violet','rose'): toalpha(B[k]).save(f'/tmp/w/a/fw_{k}.png')
p=np.asarray(Image.open(A+'home_header_bg.jpg').convert('RGB'),float)/255; L=p@np.array([.3,.59,.11]); L=np.clip((L-.05)/.8,0,1)
y=np.linspace(0,1,720)[:,None]; L=L*(1-np.clip(1-y/.6,0,1)**.8*.62)
T={'neela':[(0,(12,8,52)),(.22,(48,24,132)),(.45,(132,48,196)),(.68,(255,110,170)),(1,(255,226,170))],
   'gulabi':[(0,(58,6,46)),(.22,(140,18,96)),(.45,(236,54,130)),(.68,(255,140,130)),(1,(255,238,190))],
   'sunset':[(0,(60,14,58)),(.22,(158,30,66)),(.45,(238,88,40)),(.68,(255,164,60)),(1,(255,242,184))]}
def paste(h,n,x,y,wd,k=1080/412):
    m=Image.open('/tmp/w/a/'+n).convert('RGBA'); s=wd*k/m.width; m=m.resize((round(wd*k),round(m.height*s)),Image.LANCZOS)
    t=Image.new('RGBA',h.size); t.paste(m,(round(x*k),round(y*k))); h.alpha_composite(t)
for n,st in T.items():
    xs=[a for a,_ in st]; im=np.dstack([np.interp(L,xs,[c[j] for _,c in st]) for j in range(3)])
    im=Image.fromarray(im.astype('uint8'))
    for f,cx,cy,s,k in [('blue',250,175,330,1),('rose',430,75,230,1),('gold',905,140,400,1),('green',735,330,200,.95),('violet',1010,370,240,.95),('gold',130,390,170,.8),('rose',560,350,150,.8)]: im=addto(im,B[f].resize((s,s),Image.LANCZOS),cx,cy,k)
    h=im.convert('RGBA')
    paste(h,'lantern.png',-2,-62,62); paste(h,'lantern.png',62,-66,46); paste(h,'lantern.png',356,-60,58); paste(h,'title.png',112,4,200); h.convert('RGB').save(f'/tmp/w/a/header_{n}.png')
# cards: painted art inside the opening of the 3D frame
exec(open('/tmp/w/cards.py').read())
# icons, every one its own colour
def grad(im,c):
    a=np.asarray(im.convert('RGBA'),float); l=(a[...,:3]@np.array([.3,.59,.11]))/255; xs=[0,.45,.78,1]
    o=np.dstack([np.interp(l,xs,[c[0][j],c[1][j],c[2][j],255]) for j in range(3)]+[a[...,3]]); return Image.fromarray(o.astype('uint8'),'RGBA')
C={'home':((90,0,40),(236,30,96),(255,130,170)),'live':((40,0,90),(130,50,240),(196,150,255)),'games':((0,30,100),(20,110,250),(130,200,255)),'msg':((0,60,40),(10,180,110),(130,245,190)),'me':((110,30,0),(255,120,20),(255,205,110)),'cam':((90,0,20),(250,40,60),(255,150,150))}
for n,c in C.items(): grad(Image.open(A+f'home_nav_{n}.png'),c).save(f'/tmp/w/a/cnav_{n}.png')

# the four AFFI rockets of the Treasure Rocket boxes, small to big: 1 sapphire, 2 ruby, 3 amethyst, 4 gold king. rk4.py -> /tmp/rk/r1..4.png (620x1000)
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
S=2;H=1000*S;W=620*S;cx=W/2
Y,X=np.mgrid[0:H,0:W].astype(np.float32);y=Y/H;x=(X-cx)/H
def ramp(t,pts):
    xs=[p[0] for p in pts];return np.stack([np.interp(t,xs,[p[1][k] for p in pts]) for k in range(3)],-1)
GOLD=[(-1,(70,34,6)),(-.85,(150,84,18)),(-.62,(255,214,110)),(-.5,(255,247,205)),(-.38,(246,186,66)),(-.05,(178,106,22)),(.3,(120,64,12)),(.6,(205,134,38)),(.8,(255,208,104)),(.92,(170,96,24)),(1,(70,34,6))]
BLK=[(-1,(10,9,12)),(-.86,(40,38,46)),(-.66,(96,96,112)),(-.56,(214,218,235)),(-.47,(110,112,128)),(-.3,(34,34,42)),(.1,(12,12,17)),(.55,(18,16,18)),(.8,(92,62,26)),(.9,(196,132,50)),(1,(40,22,8))]
SHINE=[(-1,(120,66,12)),(-.86,(214,140,40)),(-.68,(255,214,112)),(-.56,(255,255,246)),(-.44,(255,240,180)),(-.28,(250,196,78)),(.02,(222,150,44)),(.3,(176,106,24)),(.52,(214,144,44)),(.72,(255,226,140)),(.8,(255,250,226)),(.88,(236,168,66)),(1,(110,58,10))]
def metal(d,m,l):
    """round shiny metal in one colour: dark, middle, light"""
    v=[(-1,.10),(-.88,.42),(-.70,.80),(-.57,1.),(-.45,.88),(-.28,.62),(.02,.46),(.32,.26),(.55,.44),(.74,.78),(.82,.95),(.9,.5),(1,.06)]
    return [(p,tuple(float(np.interp(k,[0,.45,.8,1],[c0,c1,c2,255])) for c0,c1,c2 in zip(d,m,l))) for p,k in v]
SILVER=metal((40,48,70),(176,190,214),(236,244,255))
SAPH=metal((4,14,66),(18,92,232),(130,200,255));RUBY=metal((58,0,8),(206,14,34),(255,130,120));AMET=metal((34,2,72),(126,34,220),(214,150,255))
D=dict(
 r1=dict(R=.060,body=SILVER,nose=SAPH,trim=SAPH,boost=[],fin=.115,finc=SAPH,win=1,eng=((0,.034),),ltr=(10,40,120),top=.10,crown=0,lsz=.066),
 r2=dict(R=.070,body=RUBY,nose=GOLD,trim=GOLD,boost=[(.080,.020,.50,.86,RUBY)],fin=.155,finc=RUBY,win=2,eng=((-.04,.024),(.04,.024)),ltr=(255,226,140),top=.06,crown=0,lsz=.070),
 r3=dict(R=.076,body=AMET,nose=GOLD,trim=GOLD,boost=[(.094,.027,.38,.90,AMET)],fin=.215,finc=AMET,win=2,eng=((-.047,.026),(.047,.026),(0,.032)),ltr=(255,232,150),top=.03,crown=0,lsz=.074),
 r4=dict(R=.082,body=SHINE,nose=BLK,trim=GOLD,boost=[(.150,.022,.50,.90,BLK),(.103,.030,.36,.915,SHINE)],fin=.285,finc=BLK,win=3,eng=((-.05,.028),(.05,.028),(0,.036)),ltr=(48,22,4),top=.008,crown=1,lsz=.076))
def draw(name):
    d=D[name];R=d['R'];C=np.zeros((H,W,3),np.float32);A=np.zeros((H,W),np.float32)
    def put(col,m):
        nonlocal C,A
        m=m.clip(0,1);C=C*(1-m[...,None])+col*m[...,None];A=A+m*(1-A)
    def flat(c):return np.zeros((H,W,3),np.float32)+np.array(c,np.float32)
    def tube(x0,prof,mats,y0,y1):
        r=prof(y);u=(x-x0)/np.maximum(r,1e-4);m=((r-np.abs(x-x0))*H+.5).clip(0,1)*((y>=y0)&(y<y1))
        for a,b,rm in mats:put(ramp(u.clip(-1,1),rm),m*((y>=a)&(y<b)))
    def poly(P,f,g=0):
        im=Image.new('L',(W,H));ImageDraw.Draw(im).polygon([(cx+a*H,b*H) for a,b in P],fill=255);put(f,np.asarray(im,np.float32)/255)
    def gem(gx,gy,r,c):
        q=np.hypot(x-gx,y-gy);put(ramp(((x-gx)+(y-gy))/r/1.5,GOLD),((r-q)*H).clip(0,1))
        g=np.hypot(x-gx+r*.25,y-gy+r*.28)/r;c=np.array(c,np.float32)
        put(ramp(g.clip(0,1.4),[(0,(255,255,255)),(.22,tuple(c*.4+153)),(.7,tuple(c)),(1.4,tuple(c*.2))]),((r*.72-q)*H).clip(0,1))
    tm=d['trim'];top=d['top'];ny=top+.26*(.98-top)/.97
    for ex,er in d['eng']:
        tube(ex,lambda q,er=er:er*(.62+.38*((q-.9)/.055).clip(0,1)),[(.9,.922,GOLD),(.922,.957,BLK),(.957,.965,GOLD)],.9,.965)
    f=d['fin']
    for s in(-1,1): # wings: a shining edge, then the coloured face with a light line
        y0=.86-f*.95
        poly([(s*R*.8,y0),(s*f,.80+f*.1),(s*(f+.008),.955),(s*(f-.02),.945),(s*R*.8,.885)],ramp((((np.abs(x)-R*.8)/(f-R*.8))*.55+(y-y0)/(.955-y0)*.45+(0 if s<0 else .15)).clip(0,1),[(0,(255,240,170)),(.25,(244,180,64)),(.6,(170,98,22)),(1,(92,46,8))] if tm is GOLD else [(0,(240,248,255)),(.4,(170,186,214)),(1,(70,84,120))]))
        k=.012;fc=d['finc'];lo,mi,hi=fc[-1][1],fc[6][1],fc[3][1]
        poly([(s*R*.85,y0+.035),(s*(f-k),.80+f*.1+.012),(s*(f-k+.006),.925),(s*R*.85,.866)],ramp(((np.abs(x)-R*.8)/(f-R*.8)*.7+(y-y0)/(.95-y0)*.3+(0 if s<0 else .12)).clip(0,1),[(0,lo),(.35,mi),(.52,tuple(np.array(hi)*.55+np.array(mi)*.45)),(.62,mi),(1,lo)]))
        if f>.15:gem(s*(R*.8+(f-R*.8)*.62),.885,.011+.012*(f-.15),(230,20,50) if d['body'] is SHINE else (60,190,255) if name=='r3' else (255,200,60))
    for bx,b,yt,yb,rm in d['boost']:
        for s in(-1,1):
            tube(s*bx,lambda q:b*np.sqrt((1-((yt+.075-q)/.075).clip(0,1)**2)),[(yt,yt+.08,GOLD),(yt+.08,yb-.085,rm),(yb-.085,yb-.07,GOLD),(yb-.07,yb-.02,rm),(yb-.02,yb,GOLD)],yt,yb)
            tube(s*bx,lambda q:b*(.55+.4*((q-yb)/.03).clip(0,1)),[(yb,yb+.03,BLK)],yb,yb+.03)
            for a in np.arange(yt+.13,yb-.1,.09):
                ln=np.exp(-((y-a)*H/1.5)**2)*(np.abs(x-s*bx)<b);put(flat((30,14,6)),ln*.55);put(flat((255,250,225)),np.exp(-((y-a-.002)*H/1.5)**2)*(np.abs(x-s*bx)<b)*.5)
    def body(q):
        t=((ny+.01-q)/(ny+.01-top)).clip(0,1);return R*(1-t**1.75)**.78*(1-.10*((q-.85)/.06).clip(0,1))
    tube(0,body,[(0,top+.14*(1-top),d['nose']),(top+.14*(1-top),top+.152*(1-top),tm),(top+.152*(1-top),ny+.03,d['body']),(ny+.03,ny+.042,tm),(ny+.042,ny+.047,BLK),(ny+.047,ny+.053,tm),(ny+.053,.74,d['body']),(.74,.748,tm),(.748,.768,BLK),(.768,.776,tm),(.776,.875,d['body']),(.875,.905,GOLD)],top,.905)
    bm=(np.abs(x)<body(y)-.002);lo=d['body'][-1][1];hi=(255,250,225)
    for a in np.linspace(ny+.085,.70,4):
        put(flat(lo),np.exp(-((y-a)*H/1.6)**2)*bm*.75);put(flat(hi),np.exp(-((y-a-.0022)*H/1.6)**2)*bm*.55)
        for e in np.linspace(-.93,.93,13):
            p=np.sin(e*1.5)*R*.95;q=np.hypot(x-p,y-a-.012);put(flat(lo),((.0026-q)*H).clip(0,1)*.8);q=np.hypot(x-p+.0008,y-a-.0112);put(flat(hi),((.0014-q)*H).clip(0,1))
    for s in(-1,1):put(flat(lo),np.exp(-((np.abs(x-s*R*.63))*H/1.3)**2)*((y>ny+.06)&(y<.735))*.6)
    # windows
    wy=[ny-.035]*(d['win']<3)
    for i,w in enumerate(wy):
        r=(.030,.020,.013)[i]*(R/.078);q=np.hypot(x,y-w);put(ramp((x+y-w)/(r*1.13),GOLD if tm is GOLD else SILVER),((r-q)*H).clip(0,1))
        g=((x+r*.27)**2+(y-w+r*.27)**2)**.5/r;put(ramp(g.clip(0,1.3),[(0,(235,250,255)),(.25,(120,205,255)),(.8,(18,72,150)),(1.3,(4,16,46))]),((r*.7-q)*H).clip(0,1))
    if d['crown']:gem(0,top+.115,.017,(230,20,50))
    if d['crown']: # a crown round the top of the king
        cy=ny+.03;w=R*1.16
        P=[(-w,cy),(-w*1.13,cy-.075),(-w*.62,cy-.034),(-w*.36,cy-.098),(-w*.0,cy-.036),(w*.36,cy-.098),(w*.62,cy-.034),(w*1.13,cy-.075),(w,cy)]
        poly(P,ramp((x/(w*1.12)).clip(-1,1),SHINE));poly([(-w*1.02,cy-.014),(w*1.02,cy-.014),(w,cy+.014),(-w,cy+.014)],ramp((x/w).clip(-1,1),GOLD))
        for p,q in((-w*1.13,-.078),(-w*.36,-.101),(w*.36,-.101),(w*1.13,-.078)):gem(p,cy+q,.011,(40,150,255))
        for k,p in enumerate(np.linspace(-.8,.8,5)):gem(p*w,cy,.0105,[(230,16,44),(30,120,255)][k%2])
    poly([(0,.74),(.009,.79),(.011,.93),(0,.95),(-.011,.93),(-.009,.79)],ramp((x/.011).clip(-1,1),GOLD if tm is GOLD else SILVER))
    im=Image.new('L',(W,H));dr=ImageDraw.Draw(im);ft=ImageFont.truetype('/tmp/art/R.ttf',int(d['lsz']*H));a0=ny+.115
    for i,c in enumerate('AFFI'):dr.text((cx,(a0+i*(.70-a0)/3.25)*H),c,font=ft,fill=255,anchor='mm',stroke_width=2*S)
    m=np.asarray(im,np.float32)/255;sh=np.asarray(im.filter(ImageFilter.GaussianBlur(4*S)),np.float32)/255
    bright=sum(d['ltr'])>400;put(flat((40,4,20) if bright else (255,250,225)),sh*.65)
    put(ramp((x/R*1.6).clip(-1,1),SHINE) if bright else flat(d['ltr']),m)
    # rounder: the sides fall into shadow
    o=np.concatenate([C.clip(0,255),A[...,None]*255],2).astype('uint8');Image.fromarray(o,'RGBA').resize((W//S,H//S),Image.LANCZOS).save(f'/tmp/rk/{name}.png')
from multiprocessing import Pool
if __name__=='__main__':
    with Pool(4) as p:p.map(draw,list(D))
    b=Image.new('RGB',(4*420,1000),(18,11,48))
    for i,n in enumerate(D):
        r=Image.open(f'/tmp/rk/{n}.png');b.paste(r,(i*420-100,0),r)
    b.resize((1260,750),1).save('/tmp/w/s.png')

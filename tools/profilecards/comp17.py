# builds the sample video: room -> tap -> card opens -> loop of the living card
import os,numpy as np,cv2,sys,subprocess,math
from PIL import Image,ImageDraw,ImageFont
import io,zipfile
W,H=1080,2400; L=90; FPS=30; TOP=1640; HY=TOP-498; CX,CY=540,HY+400   # card's upper edge, header picture, photo centre
A='/home/user/second-app/assets/'; B=H-TOP
rng=np.random.default_rng(5)
def noise(h,w,sc,seed,st=1):   # noise that tiles in both directions
    r=np.random.default_rng(seed).normal(size=(h,w)); fy=np.fft.fftfreq(h)[:,None]*h; fx=np.fft.fftfreq(w)[None]*w
    f=np.hypot(fy*(w/h)*st,fx); n=np.fft.ifft2(np.fft.fft2(r)*np.exp(-(f/sc)**2)*(f>0)).real; n-=n.min(); return (n/n.max()).astype(np.float32)
N1,N2,N3=noise(512,540,7,1),noise(512,540,18,2),noise(512,540,40,3)
F1,F2,F3=noise(512,540,9,11,2.2),noise(512,540,24,12,2.6),noise(512,540,55,13,2.6)
def sc(n,t,ky,kx=0): return np.roll(n,(-int(round(512*ky*t)),int(round(540*kx*t))),(0,1))
def ramp(v,stops):
    xs=[s[0] for s in stops]; return np.stack([np.interp(v,xs,[s[1][c] for s in stops]) for c in range(3)],-1).astype(np.float32)
FIRE=[(0,(0,0,0)),(.25,(90,8,0)),(.5,(240,70,5)),(.75,(255,190,40)),(1,(255,250,205))]
def lay(img,pic,x,y,a=1):   # premultiplied-free RGBA float over img
    h,w=pic.shape[:2]; x,y=int(round(x)),int(round(y)); x0,y0=max(0,x),max(0,y); x1,y1=min(W,x+w),min(img.shape[0],y+h)
    if x1<=x0 or y1<=y0:return
    p=pic[y0-y:y1-y,x0-x:x1-x]; k=p[...,3:]/255*a; img[y0:y1,x0:x1]=img[y0:y1,x0:x1]*(1-k)+p[...,:3]*k
def rgba(p,size=None):
    im=Image.open(p) if isinstance(p,str) else p; im=im.convert('RGBA')
    if size: im=im.resize(size,Image.LANCZOS)
    return np.asarray(im).astype(np.float32)
def frames(f,h):
    im=Image.open(A+f); o=[]
    for i in range(getattr(im,'n_frames',1)): im.seek(i); q=im.convert('RGBA'); q=q.crop((0,0,q.width,int(q.height*.955))) if f.startswith('badge_') and 'vip' not in f else q; o.append(rgba(q,(round(q.width*h/q.height),h)))
    if 'vip8' in f:
        for q in o: q[...,3]=255*(q[...,3]/255)**.35
    return o
room=np.asarray(Image.open('/mnt/project-files/room-bar/room-halka-andaz.png').convert('RGB').crop((1121,121,2201,2521))).astype(np.float32)
ui=rgba('/tmp/w/ui17.png')
RAT={'x1':(0,-.019,.802),'x2':(0,.014,.57),'x3':(0,.003,.702),'x4':(0,-.016,.529),'x5':(0,-.014,.66),'x6':(0,-.007,.682),'x7':(0,.015,.546),'x8':(0,.006,.538),'s1':(0,0,.506),'s2':(0,0,.468),'s3':(0,0,.483),'s4':(0,0,.479),'s5':(0,0,.468),'s6':(0,0,.470),'s7':(0,0,.468),'s8':(0,0,.468)}
# card colours from top to bottom, burning rim (dark, middle, bright), flames behind the wings
TH={
'x1':(((95,12,22),(150,26,36),(190,60,66),(226,150,150)),((60,10,14),(220,90,90),(255,240,240)),None),
'x2':(((70,10,6),(130,24,12),(176,66,26),(214,120,62)),((50,8,0),(230,110,40),(255,225,180)),None),
'x3':(((8,24,96),(16,62,168),(30,120,214),(120,196,246)),((0,20,70),(60,150,255),(225,245,255)),None),
'x4':(((110,4,16),(182,14,24),(222,66,26),(246,164,50)),((90,10,0),(255,140,40),(255,245,200)),None),
'x5':(((0,62,36),(4,124,66),(36,178,86),(170,226,90)),((0,60,20),(70,240,110),(235,255,220)),((0,40,12),(10,190,70),(190,255,150))),
'x6':(((48,6,110),(106,22,182),(172,54,216),(240,140,220)),((50,0,90),(200,90,255),(250,230,255)),((40,0,80),(160,50,255),(245,190,255))),
'x7':(((150,14,6),(226,58,8),(250,128,16),(255,208,60)),((110,16,0),(255,160,30),(255,252,215)),((110,10,0),(250,110,10),(255,225,110))),
'x8':(((36,2,4),(112,8,8),(196,38,8),(248,126,24)),((80,0,0),(255,90,10),(255,230,160)),((80,0,0),(235,50,0),(255,180,40))),
's1':(((18,70,170),(50,130,226),(130,196,250),(226,242,255)),((20,70,170),(130,210,255),(250,255,255)),((10,50,140),(70,160,255),(225,245,255))),
's2':(((0,74,40),(0,150,74),(60,206,96),(206,240,110)),((0,70,24),(90,255,120),(245,255,215)),((0,60,16),(30,220,70),(230,255,130))),
's3':(((70,0,36),(186,8,90),(240,50,126),(255,160,130)),((90,0,40),(255,80,150),(255,232,240)),((90,0,36),(245,30,110),(255,190,150))),
's4':(((190,70,0),(238,130,10),(252,184,40),(255,234,140)),((140,50,0),(255,190,50),(255,255,232)),((120,36,0),(250,140,10),(255,240,150))),
's5':(((120,0,6),(214,16,14),(248,76,16),(255,190,50)),((110,0,0),(255,110,20),(255,246,200)),((120,0,0),(246,60,5),(255,210,70))),
's6':(((44,10,128),(100,34,214),(70,120,240),(120,226,246)),((40,10,120),(170,110,255),(235,250,255)),((50,0,120),(140,70,255),(140,235,255))),
's7':(((246,30,150),(252,96,140),(250,180,96),(255,246,70)),((255,90,20),(255,214,90),(255,255,240)),((120,30,0),(250,120,20),(255,230,110))),
's8':(((60,14,150),(190,30,180),(60,120,246),(90,236,226)),((60,10,150),(220,120,255),(240,255,255)),((40,20,160),(210,50,230),(130,245,255)))}
HF=(0,0,0,0,0,0) if os.environ.get("ONE") else (0,2,4,6,8,10)
KEYS=['x%d'%i for i in range(1,9)]+['s%d'%i for i in range(1,9)]
class S: key=None
def start(key,clip=None):
    S.key=key; S.clip=clip; n=int(key[1]); rk=key[0]=='s'; base=n+(8 if rk else 0)
    S.body,S.rim,S.fl=TH[key]; S.fl=S.fl or tuple(tuple(int(q*w) for q in c) for c,w in zip(S.rim,(1,.85,.9))); lv=min(90,max(10,base*6//10*10)); S.pw=base/16
    S.bad=[[frames(f'rlv_{lv}.webp',74),frames(f'rlvm_{max(10,lv-10)}.webp',74),frames(f'badge_{"svip" if rk else "vip"}{n}.png',82)],[frames(f,74) for f in('badge_crown.png','badge_wealth.png','badge_diamond.png','badge_shield.png','badge_flame.png')[:max(2,min(5,(base+3)//3))]]]
    dx,dy,q=RAT[key]; z=round(200/q); im=zipfile.ZipFile(f'/tmp/w/fr/{key}.zip'); S.frm=[rgba(Image.open(io.BytesIO(im.read(f))),(z,z)) for f in sorted(im.namelist()) if f.endswith(('webp','png'))]; S.fx,S.fy=CX-z/2-dx*z,CY-z/2-dy*z
    S.hd=[cv2.cvtColor(cv2.imread(f'/tmp/w/h17/{key}/{j:02d}.png',-1),cv2.COLOR_BGRA2RGBA).astype(np.float32) for j in HF]; S.label=label(f'{"SVIP" if rk else "VIP"} {n}' if not clip else 'APNI VIDEO')
def label(t,size=150):
    F=ImageFont.truetype('/home/user/second-app/fonts/Anton-Regular.ttf',size); w=int(F.getlength(t))+60; im=Image.new('L',(w,size+80)); ImageDraw.Draw(im).text((30,10),t,font=F,fill=255); m=np.asarray(im)/255.
    o=np.zeros((size+80,w,4),np.float32); g=np.linspace(0,1,size+80)[:,None]; o[...,0]=255; o[...,1]=245-110*g; o[...,2]=170-150*g; sh=np.clip(cv2.GaussianBlur(cv2.dilate(m,np.ones((7,7))),(0,0),5)*1.5,0,1); a=np.maximum(m,sh*.9); o[...,:3]*=(m/np.maximum(a,.01))[...,None]; o[...,3]=a*255; return o
# the people this user has a CP with
def circ(f,box,z=74):
    im=Image.open(A+f).convert('RGBA').crop(box).resize((z,z),Image.LANCZOS); b=Image.new('RGBA',(z,z),(25,18,50,255)); b.alpha_composite(im); o=rgba(b); q=np.mgrid[0:z,0:z]-(z-1)/2; o[...,3]=255*np.clip(z/2-np.hypot(*q),0,1); return o
def cps():
    Z=164; o=[]; F=ImageFont.truetype('/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf',25)
    for kind,lv,f,box in(('love',10,'fx_lion_ice_icon.png',(62,40,198,176)),('brother',9,'vipent_7.webp',(790,0,940,150)),('friend',8,'vipent_14.webp',(330,5,470,145)),('sister',6,'vipent_18.webp',(285,5,425,145)),('friend',4,'lvbadge_8.png',(8,20,160,172)),('brother',3,'fam_shield_5.png',(35,20,165,150)),('friend',2,'top_wealth.webp',(135,15,225,105))):
        im=Image.open(f'/tmp/w/th_{kind}.png').convert('RGBA').resize((Z,Z),Image.LANCZOS); t=f'Lv.{lv}'; ImageDraw.Draw(im).text((Z/2,Z*.788),t,font=F,fill=(255,255,255,255),stroke_width=2,stroke_fill=(60,10,30,255),anchor='mm'); o.append((rgba(im),circ(f,box)))
    return o
bg=Image.open(A+'vipent_18.webp').convert('RGBA').crop((291,8,425,142)).resize((206,206),Image.LANCZOS); _b=Image.new('RGBA',(206,206),(30,8,50,255)); _b.alpha_composite(bg); bg=_b
yy,xx=np.mgrid[0:206,0:206]; photo=rgba(bg); photo[...,3]=255*np.clip(103-np.hypot(xx-102.5,yy-102.5),0,1)
_y,_x=np.mgrid[0:640,0:1080]; MASK=np.clip(np.hypot(_x-540,_y-400)-97,0,1).astype(np.float32)
def head(t):
    h_=_head(t); h_[...,3]*=MASK; return h_
def _head(t):
    f=(t%1)*6; i=int(f); k=f-i; a,b=S.hd[i%6],S.hd[(i+1)%6]
    pa,pb=[np.dstack([q[...,:3]*q[...,3:]/255,q[...,3]]) for q in(a,b)]
    g=[cv2.cvtColor(q[...,:3].clip(0,255).astype(np.uint8),cv2.COLOR_RGB2GRAY) for q in(pa,pb)]
    fl=cv2.GaussianBlur(cv2.calcOpticalFlowFarneback(g[0],g[1],None,.5,3,25,3,5,1.1,0),(0,0),4); Y,X=np.mgrid[0:a.shape[0],0:a.shape[1]].astype(np.float32)
    m=cv2.remap(pa,X-k*fl[...,0],Y-k*fl[...,1],cv2.INTER_LINEAR)*(1-k)+cv2.remap(pb,X+(1-k)*fl[...,0],Y+(1-k)*fl[...,1],cv2.INTER_LINEAR)*k
    m=cv2.resize(m,(1080,640),interpolation=cv2.INTER_CUBIC); m[...,3]=np.clip(m[...,3],0,255)
    return np.dstack([m[...,:3]/np.maximum(m[...,3:],1)*255,m[...,3]])
# ---- the card's background: pink to yellow, burning rim ----
h2=B//2; Y2,X2=np.mgrid[0:h2,0:540].astype(np.float32)
def body(t):
    a,b,c=sc(N1,t,1)[:h2],sc(N2,t,1)[:h2],sc(N3,t,2)[:h2]; b2=sc(N2,t,1,1)[:h2][:,::-1]
    v=Y2/h2+(a-.5)*.45
    col=ramp(np.clip(v,0,1),list(zip((0,.3,.65,1),S.body)))
    smoke=np.clip((b*.6+b2*.6)-.5,0,1)*.8; col+=smoke[...,None]*(np.array(S.rim[2])*.33)
    ray=np.clip(np.cos((np.arctan2(X2-270,Y2+120)*9+2*math.pi*t))*.5+.5,0,1)**3*np.clip(1-Y2/h2,0,1); col+=ray[...,None]*(np.array(S.rim[2])*.3)
    d=np.minimum(np.minimum(X2,539-X2),Y2*1.15+2)+(b-.5)*26+(c-.5)*20
    e=np.clip(1-d/38,0,1); fire=ramp(np.clip(e*1.25,0,1),[(0,(0,0,0)),(.35,S.rim[0]),(.65,S.rim[1]),(1,S.rim[2])]); k=np.clip(e*1.3,0,1)[...,None]**1.5
    if S.clip is not None:
        q=S.clip[S.k%len(S.clip)]; col=q*np.interp(Y2[:,:1]/h2,[0,.2,.55,1],[.92,.72,.62,.38])[...,None]
    return np.clip(col*(1-k)+fire*k+fire*.25,0,255)
def up(a,w,h): return cv2.resize(a,(w,h),interpolation=cv2.INTER_CUBIC)
# ---- flames behind the wings ----
FH=300; FLH=500; FY,FX=np.mgrid[0:FH,0:540].astype(np.float32); fcent=np.exp(-((FX-270)/215)**2)
def flames(t):
    n=sc(F2,t,2)[:FH]*.55+sc(F3,t,3)[:FH]*.28+sc(F1,t,1)[:FH]*.37
    base=(FH-FY)/FH; hgt=.50+.42*fcent
    v=np.clip((n*1.55-.25)-(base/hgt)**1.5*.85+.12,0,1)*np.clip(base*9,0,1)
    f=S.fl; return ramp(np.clip(v*1.25,0,1),[(0,(0,0,0)),(.25,tuple(q*.8 for q in f[0])),(.5,f[1]),(.8,f[2]),(1,(255,250,235))])
# ---- particles, lightning ----
SP=[(rng.uniform(30,1050),rng.uniform(0,1),rng.integers(1,3),rng.uniform(260,760),rng.uniform(1.5,4.2),rng.uniform(-40,40),rng.uniform(0,6.3)) for _ in range(75)]
CU=[(rng.uniform(330,750),rng.uniform(0,1),rng.uniform(.55,1.25),rng.uniform(-170,170),rng.uniform(0,6.3),rng.uniform(13,26)) for _ in range(22)]
DU=[(rng.uniform(40,1040),rng.uniform(0,1),rng.uniform(TOP+40,H-20),rng.uniform(2,6),rng.uniform(0,6.3)) for _ in range(90)]
def sparks(t):
    g=np.zeros((H,W,3),np.float32)
    for x,p,k,h,r,dx,w in SP:
        u=(t*k+p)%1; y=TOP-60-u*h*.75; X=x+dx*u+9*math.sin(w+u*9); a=min(1,u*6)*(1-u)**.8
        cv2.line(g,(int(X*8),int(y*8)),(int((X-dx*.02)*8),int((y+r*4)*8)),(255*a,(200-90*u)*a,70*(1-u)*a),max(1,int(r)),cv2.LINE_AA,3)
    for x,p,y,r,w in DU:
        a=max(0,math.sin(2*math.pi*(t+p)))**2; cv2.circle(g,(int(x),int(y-26*math.sin(2*math.pi*(t+p)))),int(r),(230*a,215*a,150*a),-1,cv2.LINE_AA)
    return g
def cubes(img,t):
    for x,p,sp,dx,w,s in CU[:int(4+18*S.pw)]:
        u=(t+p)%1; X=x+dx*u; Y=TOP+20+ (60*u+560*u*u)*sp; a=min(1,u*8)*min(1,(1-u)*3.5); r=w+2*math.pi*u*(1 if dx>0 else -1)
        c=[(X+s*.62*math.cos(r+i*math.pi/2),Y+s*.62*math.sin(r+i*math.pi/2)*.72) for i in range(4)]; hh=s*.55; o=img.copy() if False else None
        i0=max(range(4),key=lambda i:c[i][1]); l,rr=c[(i0+1)%4],c[(i0-1)%4]; f=c[i0]
        y0,y1,x0,x1=int(Y-2*s),int(Y+2*s),int(X-2*s),int(X+2*s); y0=max(0,y0);y1=min(H,y1);x0=max(0,x0);x1=min(W,x1)
        if y1-y0<4 or x1-x0<4: continue
        roi=img[y0:y1,x0:x1]; q=roi.copy(); P=lambda pts:np.array([[int((a_-x0)*8),int((b_-y0)*8)] for a_,b_ in pts],np.int32)
        cv2.fillPoly(q,[P([l,f,(f[0],f[1]+hh),(l[0],l[1]+hh)])],(232,140,20),cv2.LINE_AA,3); cv2.fillPoly(q,[P([f,rr,(rr[0],rr[1]+hh),(f[0],f[1]+hh)])],(190,92,8),cv2.LINE_AA,3); cv2.fillPoly(q,[P(c)],(255,246,170),cv2.LINE_AA,3)
        roi[:]=roi*(1-a)+q*a
def bolt(p,q,seed,rough=.22):
    r=np.random.default_rng(seed); P=[np.array(p,float),np.array(q,float)]
    for _ in range(5):
        o=[P[0]]
        for a,b in zip(P,P[1:]): d=b-a; o+=[(a+b)/2+np.array([-d[1],d[0]])*r.normal()*rough,b]
        P=o
    return np.array(P)
BO=[((40,TOP-50),(14,H-160),0,16),((1040,TOP-60),(1066,H-200),28,16),((60,TOP+18),(470,TOP+22),50,14),((1020,TOP+18),(600,TOP+24),70,14),((30,TOP-70),(200,HY+60),14,12),((1050,TOP-70),(880,HY+70),60,12),((20,H-60),(330,H-14),38,12),((1060,H-70),(700,H-14),8,12)]
def lightning(f):
    g=np.zeros((H,W,3),np.float32); f%=L
    for i,(p,q,s,n) in enumerate(BO):
        u=f-s
        if 0<=u<n:
            a=(1-u/n)**.6*(.55+.45*((u//2)%2)); P=bolt(p,q,i*100+u//3)
            cv2.polylines(g,[(P*8).astype(np.int32)],False,(255*a,235*a,140*a),5,cv2.LINE_AA,3); m=len(P)//2; Q=bolt(P[m],P[m]+np.array([(60 if p[0]<540 else -60),70]),i*100+50+u//3); cv2.polylines(g,[(Q*8).astype(np.int32)],False,(200*a,170*a,80*a),2,cv2.LINE_AA,3)
    q=cv2.GaussianBlur(cv2.resize(g,(W//4,H//4),interpolation=cv2.INTER_AREA),(0,0),3.5)*2.6*np.array([1,.72,.25],np.float32); return g+up(q,W,H)
bgl=cv2.GaussianBlur
def ease(u,s=1.5): u=min(max(u,0),1)-1; return u*u*((s+1)*u+s)+1
def frame(f,T0=38):
    """f frames since start; the finger taps at T0-14, the card opens from T0"""
    img=room.copy(); k=f-T0; o=min(max(k/10,0),1)
    if k<0:
        u=f-(T0-14)
        if u>=0: 
            q=img.copy(); r=30+u*4; cv2.circle(q,(538,826),int(r),(255,255,255),-1,cv2.LINE_AA); cv2.circle(q,(538,826),int(r)+14,(255,220,120),5,cv2.LINE_AA); img=img*(.55+.03*u)+q*(.45-.03*u)
        return img
    img*=1-.62*o; S.k=k; t=(k%L)/L
    sl=(1-ease(k/15,1.1))*760                 # the card comes up with a small bounce
    sh=int(round(sl)); c=img[np.clip(np.arange(H)+sh,0,H-1)].copy()
    # flames and light behind the wings
    gl=np.zeros((H,W,3),np.float32); 
    if S.fl: gl[TOP+10-FLH:TOP+10]=up(flames(t),W,FLH)*(.45+.55*S.pw)
    grow=min(max((k-8)/12,0),1); burst=max(0,1-abs(k-15)/11) if k<27 else 0
    yy2,xx2=np.mgrid[0:H//4,0:W//4].astype(np.float32); hal=np.exp(-(((xx2*4-540)/430)**2+((yy2*4-CY)/300)**2)); hal=up(hal,W,H)[...,None]*np.array(S.rim[1],np.float32)*.5*(.8+.2*math.sin(2*math.pi*t)+1.2*burst)
    c=255-(255-c)*(1-np.clip((gl+hal)*grow,0,255)/255)
    bd=np.clip(up(body(t),W,B),0,255); c[TOP:]=bd
    cubes_on=k>18
    if cubes_on: cubes(c,t)
    # header: wings open out of the photo
    hd=head(t); e=.30+.70*ease((k-6)/14,2.0); 
    if abs(e-1)>.004:
        M=np.float32([[e,0,540*(1-e)],[0,.55*1+.45*e,400*(1-(.55+.45*e))]]); pm=np.dstack([hd[...,:3]*hd[...,3:]/255,hd[...,3]]); pm=cv2.warpAffine(pm,M,(1080,640),flags=cv2.INTER_LINEAR); hd=np.dstack([pm[...,:3]/np.maximum(pm[...,3:],1)*255,pm[...,3]])
    lum=np.clip(hd[...,:3].mean(-1)-165,0,90)/90*hd[...,3]/255; blo=bgl(cv2.resize(lum,(540,320)),(0,0),7); blo2=bgl(cv2.resize(hd[...,3]/255,(540,320)),(0,0),11)
    pad=c[HY:HY+640]; pad[:]=255-(255-pad)*(1-up(blo2,1080,640)[...,None]*np.array(S.rim[1])/255*.3)
    lay(c,photo,CX-103,CY-103); hh=hd.copy(); hh[...,:3]=np.clip(hh[...,:3]*1.03,0,255); lay(c,hh,0,HY); fa=min(max((k-7)/7,0),1); pass
    pad=c[HY:HY+640]; pad[:]=255-(255-pad)*(1-np.clip(up(blo,1080,640),0,1)[...,None]*np.array(S.rim[2])/255*.45)
    # words, badges, buttons
    ui_a=min(max((k-13)/8,0),1)
    if ui_a>0:
        lay(c,ui,0,TOP+30+26*(1-ui_a),ui_a)
        for j,row in enumerate(S.bad):
            y=TOP+(212,296)[j]; fr=[r[(k//2)%len(r)] for r in row]; tw=sum(q.shape[1] for q in fr)+16*(len(fr)-1); x=540-tw/2
            for m,q in enumerate(fr): s=min(max((k-15-3*j-2*m)/6,0),1); lay(c,q,x,y+20*(1-s),s); x+=q.shape[1]+16
        for m,(th,av) in enumerate(CPS):
            s=min(max((k-18-2*m)/6,0),1); x=540+(m-3)*141-82; y=TOP+376+30*(1-s)+3*math.sin(2*math.pi*t+m); lay(c,th,x,y,s); lay(c,av,x+45,y+82-10.7-37,s)
    li=sparks(t)*(np.array(S.rim[1])*.5+np.array([128,128,110]))/255+(lightning(k)*(np.array(S.rim[2])/255) if k>10 and S.pw>.4 else 0); c=255-(255-c)*(1-np.clip(li*grow,0,255)/255)
    if burst: c=255-(255-c)*(1-np.clip(up(np.exp(-np.hypot(xx2*4-CX,(yy2*4-CY)*1.3)/(140+520*burst)),W,H)[...,None]*np.array([255,225,150])*burst*.95,0,255)/255)
    if sh: c2=c[np.clip(np.arange(H)-sh,0,H-1)]; c2[:max(sh,0)]=img[:max(sh,0)]; c=c2
    lb=S.label; lay(c,lb,540-lb.shape[1]/2,960,min(max((k-10)/8,0),1)); return c
CPS=cps(); N0=75; NC=0; TAP=38
def clip():
    o=[]; c=cv2.VideoCapture('/mnt/project-files/gifts/naye-11/11-fire-phoenix.mp4')
    while 1:
        ok,f=c.read()
        if not ok: break
        h,w=f.shape[:2]; hh=int(w*h2/540); y=int(max(0,(h-hh)*CLY)); o.append(cv2.resize(cv2.cvtColor(f[y:y+hh],cv2.COLOR_BGR2RGB),(540,h2),interpolation=cv2.INTER_AREA).astype(np.float32))
    o=o[56:132]; return o+o[::-1]   # the clip's own start and end show a dark screen; play the middle to and fro
CLY=.45
TOTAL=TAP+16*N0+NC
def at(f):
    if f<TAP:
        if S.key is None: start('x1')
        return frame(f)
    i=min((f-TAP)//N0,15); k=f-TAP-i*N0; key=KEYS[i] if i<16 else 's8'
    if S.key!=key or (i==16)!=(S.clip is not None): start(key,clip() if i==16 else None)
    return frame(k+TAP)
if sys.argv[1]=='still':
    for a_ in sys.argv[2:]:
        i,k=map(int,a_.split(':')); Image.fromarray(np.clip(at(TAP+i*N0+k),0,255).astype(np.uint8)).save(f'/tmp/w/st_{i}_{k}.png')
else:
    a,b,o=int(sys.argv[1]),min(TOTAL,int(sys.argv[2])),sys.argv[3]; cv2.setNumThreads(1)
    p=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-vf','scale=720:1600:flags=lanczos','-c:v','libx264','-crf','21','-preset','fast','-pix_fmt','yuv420p','-threads','1',o],stdin=subprocess.PIPE)
    for f in range(a,b): p.stdin.write(np.clip(at(f),0,255).astype(np.uint8).tobytes())
    p.stdin.close(); sys.exit(p.wait())

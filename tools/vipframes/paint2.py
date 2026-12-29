import math
from paint import *
def load(n,box=None,f=0):
    i=Image.open(A+n); i.seek(f); i=i.convert('RGBA'); return i.crop(box) if box else i
def arr(im): return np.asarray(im).astype(np.float32)/255
def clean(m,k=60):
    l,n=ni.label(m>.25); 
    if n<2: return m
    s=ni.sum(m>.25,l,range(1,n+1)); keep=np.isin(l,1+np.where(s>k)[0]); return m*ni.gaussian_filter(ni.binary_dilation(keep).astype(np.float32),.6).clip(0,1)
PAL={'gold':GOLD,'silver':[(.03,.04,.10),(.20,.24,.36),(.48,.55,.70),(.78,.84,.95),(.93,.96,1),(1,1,1)],
 'red':[(.10,.0,.0),(.42,.02,.02),(.85,.10,.03),(1,.36,.08),(1,.70,.25),(1,.95,.72)],
 'dgold':[(.05,.02,.0),(.22,.10,.02),(.50,.27,.05),(.80,.54,.18),(1,.80,.42),(1,.95,.75)],
 'green':[(.0,.06,.03),(.0,.25,.12),(.02,.52,.26),(.25,.82,.45),(.70,1,.70),(.95,1,.92)],
 'ice':[(.0,.03,.20),(.02,.16,.55),(.10,.45,.92),(.45,.78,1),(.80,.95,1),(1,1,1)],
 'purple':[(.06,.0,.16),(.25,.04,.52),(.52,.16,.92),(.76,.48,1),(.93,.80,1),(1,1,1)],
 'pink':[(.16,.0,.08),(.50,.05,.26),(.92,.24,.52),(1,.56,.72),(1,.83,.90),(1,1,1)],
 'bronze':[(.06,.02,.01),(.27,.10,.04),(.60,.27,.12),(.88,.52,.28),(1,.77,.54),(1,.94,.82)],
 'firegold':[(.12,.01,.0),(.50,.07,.01),(.88,.30,.03),(1,.64,.12),(1,.88,.42),(1,.98,.80)]}
def grade(im,m,pal,size,lift=.5,con=1.1,lo=3,hi=98.5,keep=None):
    a=arr(im); l=norm(ni.gaussian_filter(lum(a),.4),m,lo,hi); l=np.clip((l-.5)*con+lift,0,1); c=rmp(l,PAL[pal]) if pal else a[...,:3]
    if keep is not None: c=c*(1-keep[...,None])+a[...,:3]*keep[...,None]
    return up(toimg(c,m),size/im.width)
def phoenix(size,pal='gold',eye=(.2,1,1)):
    im=load('frame_icephoenix.png',(120,0,330,150)); a=arr(im); m=poly(im,[(8,0),(205,0),(205,108),(166,108),(164,126),(150,139),(125,146),(100,136),(74,126),(50,118),(12,96)])*a[...,3]; m=clean(np.clip((ni.gaussian_filter(m,.7)-.42)/.35,0,1),700)
    o=grade(im,m,pal,size,.54,1.08); H,W=m.shape; Y,X=np.mgrid[0:o.height,0:o.width]*W/o.width; e=np.exp(-(((X-164)-(Y-79)*1.0)/7)**2-((Y-79)/3.2)**2)[...,None]; b=arr(o).copy(); b[...,:3]=b[...,:3]*(1-e)+np.array(eye)*e; return toimg(b[...,:3],b[...,3])
DP=[(63,57),(70,53),(88,55),(87,45),(90,38),(95,36),(93,30),(104,28),(110,22),(119,10),(119,18),(111,30),(116,30),(128,22),(142,8),(139,19),(131,30),(142,28),(158,20),(170,10),(173,12),(165,25),(158,33),(152,38),(168,30),(180,27),(194,21),(196,25),(181,33),(171,42),(163,50),(164,56),(172,66),(176,78),(172,88),(160,82),(150,79),(140,82),(150,89),(145,93),(133,88),(122,90),(112,95),(108,105),(107,115),(100,120),(90,116),(86,106),(87,102),(92,96),(96,88),(106,80),(114,78),(117,72),(112,68),(100,68),(98,76),(96,72),(90,72),(90,88),(86,90),(82,78),(78,74),(74,76),(73,87),(66,80),(63,70)]
def dragonside(size,pal=None):
    im=load('frame_p_dragon.png',(55,0,200,130)); m=poly(im,[(x-55,y) for x,y in DP],None,.5); return grade(im,m,pal,size,.62,.95)
def firelion(size,pal=None):
    im=load('gift_lion.png',(24,0,248,250)); a=arr(im); m=a[...,3]*np.clip((ni.maximum_filter(a[...,0],3)-.30)/.25,0,1); f=ni.binary_fill_holes(m>.5); m=np.maximum(m,ni.gaussian_filter(f.astype(np.float32),.6)*f); return grade(im,clean(m),pal,size)
TP=[(45,38),(45,22),(52,14),(62,24),(72,18),(78,8),(92,0),(104,6),(106,22),(118,26),(140,30),(150,20),(165,13),(183,12),(198,20),(202,32),(196,46),(188,52)]
def tiger(size,pal=None,eye=None,rim=True):
    im=load('vipent_7.webp',(760,0,1000,150)); r=np.random.default_rng(1); E=[]
    for i,(x,y) in enumerate(((198,62),(196,68),(206,76),(202,82),(212,92),(204,97),(210,108),(198,110),(200,122),(188,122),(186,134),(174,134),(166,140),(150,143),(132,147),(105,148),(80,147),(62,142),(51,134),(44,126),(36,117),(35,104),(40,92),(33,78),(33,62),(39,50))): E.append((x,y))
    m=poly(im,TP+E,None,.6); a=arr(im); H,W=m.shape; Y,X=np.mgrid[0:H,0:W]; k=np.maximum(np.exp(-((X-109)/7)**2-((Y-72)/5)**2),np.exp(-((X-51)/5)**2-((Y-74)/5)**2)); cr=np.clip((36-Y)/6,0,1)*np.clip((108-X)/6,0,1)*np.clip((X-68)/5,0,1)
    return grade(im,m,pal,size,.50,1.1,keep=np.maximum(k,cr*.9) if pal else None)
def matte(im,pts,lo=.22,hi=.42):
    a=arr(im); g=a[...,1]*.9+a[...,2]*.3; m=np.clip((g-lo)/(hi-lo),0,1); f=ni.binary_fill_holes(ni.binary_closing(m>.4,iterations=2)); m=np.maximum(m,ni.gaussian_filter(f.astype(np.float32),.5)); return clean(m*poly(im,pts,None,.6),90)
def crownart(size,pal=None,gemhue=None):
    im=load('top_wealth.webp',(100,0,260,95)); m=matte(im,[(4,28),(20,26),(34,8),(48,12),(66,18),(72,2),(88,2),(94,18),(112,12),(126,8),(140,26),(156,28),(148,60),(146,84),(120,78),(80,92),(40,78),(14,84),(12,60)]); a=arr(im); red=np.clip((a[...,0]-a[...,1]*2.1)*4,0,1)
    o=grade(im,m,pal,size,.52,1.1,keep=red if pal else None)
    if gemhue:
        b=arr(o).copy(); r=np.clip((b[...,0]-b[...,1]*2.1)*4,0,1)[...,None]; l=b[...,:1]*.9+b[...,1:2]; b[...,:3]=b[...,:3]*(1-r)+np.clip(l*np.array(gemhue)*1.2+np.clip(l-.8,0,1),0,1)*r; o=toimg(b[...,:3],b[...,3])
    return o
def wingart(size,pal=None):
    im=load('top_wealth.webp',(0,0,122,135)); m=matte(im,[(20,2),(34,2),(50,20),(66,40),(84,62),(100,70),(118,82),(112,94),(98,96),(90,112),(70,130),(48,128),(42,112),(24,108),(20,92),(10,86),(8,64),(4,48),(0,30),(6,18)]); return grade(im,m,pal,size,.54,1.12)
def lionwalk(size,pal='red'):
    im=load('ga_lion_l.webp',None,0); a=arr(im); b=im.getchannel('A').point(lambda v:255 if v>90 else 0).getbbox(); im=im.crop(b); return grade(im,np.clip((arr(im)[...,3]-.35)/.5,0,1),pal,size,.64,.95)
def rphoenix(size):
    im=load('vipent_18.webp',(258,0,440,150)); return im
def unicorn(size,pal=None):
    im=load('vipent_6.webp',(745,0,965,150)); P=[(10,0),(22,0),(66,38),(72,30),(63,16),(75,26),(80,10),(86,22),(98,18),(106,8),(112,6),(122,4),(136,4),(160,8),(185,16),(205,28),(216,36),(196,36),(214,48),(219,58),(196,54),(212,70),(217,84),(196,76),(206,94),(208,108),(188,98),(194,118),(180,112),(178,124),(166,122),(150,122),(136,122.5),(125,124),(122,112),(108,100),(88,108),(70,120),(60,134),(50,142),(38,142),(28,134),(27,124),(36,104),(46,84),(52,68),(38,72),(22,84),(30,64),(42,50),(56,42)]
    m=poly(im,P,None,.6); return grade(im,m,pal,size,.52,1.08)
def crownlion(size,pal=None):
    im=load('vipent_8.webp',(188,0,312,150)); P=[(40,16),(34,2),(42,10),(48,18),(50,4),(56,14),(62,0),(68,0),(74,14),(80,4),(82,18),(90,10),(97,4),(92,24),(102,24),(110,32),(108,44),(116,56),(112,68),(120,82),(112,92),(116,106),(106,112),(104,124),(94,126),(88,138),(78,136),(70,149),(60,140),(48,142),(42,130),(32,130),(30,118),(20,114),(22,102),(12,92),(18,80),(12,68),(20,56),(18,42),(28,34),(32,24)]
    m=poly(im,P,None,.6); return grade(im,m,pal or 'gold',size,.60,1.0)
def dragonopen(size,opens,K=6):
    """the crystal dragon with a jaw that opens; one picture per value 0..1. Canvas is 40 art px taller at the bottom"""
    base=dragon(162*K); W0,H0=162,190; out=[]; B=Image.new('RGBA',(W0*K,H0*K),(0,0,0,0)); B.paste(base,(0,0)); b=arr(B)
    line=[(16,103),(23,103.5),(32,102),(40,97),(46,91),(52,84),(60,79)]; hinge=(60,79)
    low=Image.new('L',B.size,0); ImageDraw.Draw(low).polygon([(x*K,y*K) for x,y in line+[(66,84),(62,96),(40,125),(10,125)]],fill=255); low=arr(low.filter(ImageFilter.GaussianBlur(2)))
    soft=np.clip((np.mgrid[0:H0*K,0:W0*K][1]/K-54)/8,0,1)       # the cheek keeps its skin, so no gap shows at the hinge
    upper=toimg(b[...,:3],b[...,3]*(1-low*(1-soft)))
    lj=b.copy(); m=lj[...,3]*low; jr=lj[...,:3]*1.22+.03; jaw=toimg(jr,m)
    def rot(p,a): c,s=math.cos(a),math.sin(a); x,y=p[0]-hinge[0],p[1]-hinge[1]; return (hinge[0]+x*c+y*s,hinge[1]-x*s+y*c)
    sc=lambda P:[(x*K,y*K) for x,y in P]
    def tooth(d,p,q,l,n,shade):      # p,q base points, n = direction
        mx,my=(p[0]+q[0])/2,(p[1]+q[1])/2; t=(mx+n[0]*l,my+n[1]*l); d.polygon(sc([p,q,t]),fill=shade[0]); d.polygon(sc([((p[0]+mx)/2,(p[1]+my)/2),(mx,my),t]),fill=shade[1])
    for o in opens:
        a=math.radians(34)*o; c=Image.new('RGBA',B.size,(0,0,0,0))
        jl=[rot(p,a) for p in line]; d=ImageDraw.Draw(c)
        if o>.02:
            mv=lambda p,f:(p[0]+(hinge[0]-p[0])*f,p[1]+(hinge[1]-p[1])*f); q0,q1=line[1],jl[1]; cv_=[mv(((q1[0]*(1-u)+q0[0]*u),(q1[1]*(1-u)+q0[1]*u)),.52*4*u*(1-u)) for u in np.linspace(0,1,14)]; d.polygon(sc(line[1:]+[(61,82)]+jl[1:][::-1]+cv_),fill=(46,4,30,255))
            # glowing throat
            g=Image.new('RGBA',c.size,(0,0,0,0)); gd=ImageDraw.Draw(g); th=[(52,85),(46,92),rot((44,95),a*.5),rot((46,93),a),rot((53,86),a)]; gd.polygon(sc(th),fill=(90,190,255,230)); g=g.filter(ImageFilter.GaussianBlur(2.6*K)); ga=np.minimum(arr(g)[...,3],arr(c)[...,3]); c=Image.alpha_composite(c,toimg(arr(g)[...,:3],ga)); d=ImageDraw.Draw(c)
            tg=[rot(p,a*.80) for p in((56,83),(48,91),(40,98),(33,103),(29,105),(33,107),(41,102),(49,95),(57,86))]; d.polygon(sc(tg),fill=(205,40,110,255)); d.line(sc([rot(p,a*.80) for p in((54,86),(47,93),(40,99),(33,104))]),fill=(255,130,180,255),width=int(.7*K))
            iv=((214,196,210,255),(255,250,240,255))
            n=(math.sin(a)*.9+.35,-math.cos(a)*.6-.55); q=math.hypot(*n); n=(-.55,-.83)
            for i,(u,l) in enumerate(((.10,5.5),(.24,3.6),(.38,3.4),(.52,3.0),(.66,2.4))):       # lower teeth, stand on the jaw
                P=lambda v:rot((np.interp(v,np.linspace(0,1,6),[p[0] for p in line[1:]]),np.interp(v,np.linspace(0,1,6),[p[1] for p in line[1:]])+.8),a); dv=(math.cos(a)*n[0]+math.sin(a)*n[1],-math.sin(a)*n[0]+math.cos(a)*n[1]); tooth(d,P(u-.045),P(u+.045),l*min(1,o*2.2),dv,iv)
        j=jaw.rotate(math.degrees(a),Image.BICUBIC,center=(hinge[0]*K,hinge[1]*K)); c=Image.alpha_composite(c,j)
        c=Image.alpha_composite(c,upper); d=ImageDraw.Draw(c)
        if o>.02:
            iv=((224,205,214,255),(255,252,245,255))
            for u,l in((.05,6.5),(.18,3.6),(.32,7.5),(.47,3.6),(.61,3.2),(.75,2.4)):               # upper fangs
                P=lambda v:(np.interp(v,np.linspace(0,1,6),[p[0] for p in line[1:]]),np.interp(v,np.linspace(0,1,6),[p[1] for p in line[1:]])-.8); tooth(d,P(u-.05),P(u+.05),l*min(1,o*2.2),(.42,.90),iv)
        s=size/162; c=c.resize((round(W0*s),round(H0*s)),Image.LANCZOS); out.append(c)
    return out
def maskfix(f,size):
    im=Image.open(f).convert('RGBA'); a=arr(im).copy(); c=a[...,:3]; r=np.clip((c[...,0]-c[...,1]*1.6)*2.2,0,1)[...,None]; c=c*(1-r)+c*np.array([.92,.42,.38])*r; a[...,:3]=np.clip(c,0,1)**1.12; return toimg(a[...,:3],a[...,3]).resize((size,size),Image.LANCZOS)
def goldmask(size,pal='gold',axis=48.5):
    """front dragon mask: the clean left half mirrored"""
    im=load('box_dragon.webp',(40,5,140,130),0); P=[(52,34),(46,44),(43,54),(39,56),(36,44),(34,30),(31,17),(27,14),(23,26),(24,44),(29,58),(22,58),(13,49),(11,53),(17,66),(25,74),(12,66),(10,71),(21,82),(29,86),(17,88),(18,93),(33,94),(39,98),(41,107),(44,114),(52,119)]
    k=4; big=im.resize((im.width*k,im.height*k),Image.BICUBIC); m=poly(big,[(x*k,y*k) for x,y in P],None,1.2,2); a=arr(big); l=norm(ni.gaussian_filter(lum(a),1.0),m,2,98); 
    d=ni.gaussian_filter(l,1.2)-ni.gaussian_filter(l,6); l=np.clip(ni.gaussian_filter(l,1.4)+d*.9,0,1)
    A0=int(axis*k); L=l[:,:A0]; M=m[:,:A0]; l=np.concatenate([L,L[:,::-1]],1); m=np.concatenate([M,M[:,::-1]],1); H,W=m.shape; Y,X=np.mgrid[0:H,0:W]/k
    ll=np.clip((l-.5)*1.15+.56,0,1); c=rmp(ll,PAL[pal]); r=rmp(ll,PAL['red']); q=np.clip((Y-78)/10,0,1)*np.clip((105-Y)/6,0,1)*np.clip((np.abs(X-axis)-9)/5,0,1)+np.clip((60-Y)/14,0,1)*np.clip(1-np.abs(np.abs(X-axis)-12)/10,0,1)*.0; q=np.clip(q,0,1)[...,None]*.75; c=c*(1-q)+r*q
    mo=np.exp(-((X-axis)/5.5)**2-((Y-101)/6)**2)[...,None]; c=c*(1-mo*.8)+np.array([.55,.03,.02])*(.4+ll[...,None])*mo*.8
    for sx in(-1,1):
        u=(X-axis)*sx-11.2; v=(Y-76)+u*.42; e=np.exp(-(u/4.0)**4-(v/1.5)**2)[...,None]; g=np.exp(-(u/7)**2-(v/4)**2)[...,None]*.6; c=c*(1-g)+np.array([.05,.55,1])*g; c=c*(1-e)+np.array([.80,1,1])*e
    ys,xs=np.where(m>.3); b=(xs.min()-2,ys.min()-2,xs.max()+2,ys.max()+2); o=toimg(c,m).crop(b); return up(o,size/o.width)
if __name__=='__main__':
    W=Image.new('RGBA',(2000,1500),(45,25,60,255))
    L=[phoenix(300),phoenix(300,'silver'),dragonside(250),dragonside(250,'dgold'),dragonside(250,'red'),firelion(260),firelion(260,'gold'),tiger(330),tiger(330,'gold'),tiger(330,'purple'),crownart(300),crownart(300,'silver',(.1,.4,1)),wingart(230),wingart(230,'silver'),lionwalk(260,'red'),lionwalk(260,'gold'),phoenix(300,'firegold'),unicorn(340),unicorn(340,'pink'),crownlion(230),crownlion(230,'red')]
    x=y=h=0
    for i in L:
        if x+i.width>2000: x=0;y+=h+5;h=0
        W.alpha_composite(i,(x,y)); x+=i.width+8; h=max(h,i.height)
    d=ImageDraw.Draw(W)
    for n,b,s,x0 in(('vipent_6.webp',(720,0,1139,150),2.3,0),('vipent_8.webp',(190,0,420,150),2.3,1000)):
        i=load(n,b); i=i.resize((int(i.width*s),int(i.height*s)),3); W.alpha_composite(i,(x0,1150))
        for k in range(0,b[2]-b[0],20): d.line([(x0+k*s,1150),(x0+k*s,1500)],fill=(150,150,150)); d.text((x0+k*s,1150),str(k),fill='yellow')
        for k in range(0,150,20): d.line([(x0,1150+k*s),(x0+i.width,1150+k*s)],fill=(150,150,150)); d.text((x0,1150+k*s),str(k),fill='yellow')
    W.save('/tmp/b/pt2.png')

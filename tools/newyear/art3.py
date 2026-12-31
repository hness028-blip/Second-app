src=open('/tmp/w/art.py').read().split('# header:')[0]; exec(src)
from concurrent.futures import ProcessPoolExecutor
K=1080/412
def fw(c1,c2,seed,rays):
    "firework for a LIGHT sky: strong colour, own alpha"
    b=np.asarray(burst(420,(255,255,255),(255,255,255),seed,rays),float)[...,0]/255
    b=np.clip((b-.12)/.6,0,1)
    yy,xx=np.mgrid[0:420,0:420]; r=np.clip(np.hypot(xx-210,yy-210)/190,0,1)[...,None]
    c=np.array(c1)*(1-r)+np.array(c2)*r; w=(b[...,None]>.985)*.45*(r>.55)
    c=c*(1-w)+255*w
    return Image.fromarray(np.dstack([c,b*255]).clip(0,255).astype('uint8'),'RGBA')
def hdr(n,st,seedcols):
    p=np.asarray(Image.open(A+'home_header_bg.jpg').convert('RGB'),float)/255; L=p@np.array([.3,.59,.11]); L=np.clip((L-.05)/.78,0,1)
    y=np.linspace(0,1,720)[:,None]; L=np.clip(L*.92+.16*y+.05,0,1)
    xs=[a for a,_ in st]; im=Image.fromarray(np.dstack([np.interp(L,xs,[c[j] for _,c in st]) for j in range(3)]).astype('uint8')).convert('RGBA')
    F=[fw(*seedcols[k%len(seedcols)],7+k,86) for k in range(5)]
    for k,cx,cy,s in [(0,235,170,300),(1,905,150,380),(2,440,300,190),(3,750,330,190),(4,130,330,220),(1,600,60,150),(0,1020,380,180)]:
        g=F[k].resize((s,s),Image.LANCZOS); t=Image.new('RGBA',im.size); t.paste(g,(cx-s//2,cy-s//2)); im.alpha_composite(t)
    r=random.Random(5); d=ImageDraw.Draw(im)
    for _ in range(90):
        x,yv=r.uniform(0,1080),r.uniform(0,560); q=r.uniform(1,3.2); d.ellipse([x-q,yv-q,x+q,yv+q],fill=(255,255,255))
    def paste(f,x,yv,wd):
        m=Image.open('/tmp/w/a/'+f).convert('RGBA'); m=m.resize((round(wd*K),round(m.height*wd*K/m.width)),Image.LANCZOS); t=Image.new('RGBA',im.size); t.paste(m,(round(x*K),round(yv*K))); im.alpha_composite(t)
    paste('lantern.png',-2,-62,62); paste('lantern.png',62,-66,46); paste('lantern.png',356,-60,58); paste('title3.png',104,4,206)
    im.convert('RGB').save(f'/tmp/w/a/header_{n}.png')
RU=((200,10,50),(255,60,90)); EM=((0,130,70),(20,190,110)); GO=((200,120,0),(255,190,40)); VI=((110,30,200),(170,90,250)); BL=((0,80,210),(60,150,255)); WH=((255,250,235),(255,255,255))
def hx(s): return tuple(int(s[i:i+2],16) for i in (0,2,4))
H={'moti':([(0,hx('55637c')),(.3,hx('8b9ab2')),(.55,hx('bfcadb')),(.78,hx('e8edf4')),(1,hx('fffdf8'))],[RU,GO,EM,VI,BL]),
 'firozi':([(0,hx('0a6f78')),(.3,hx('2fa9ac')),(.55,hx('72d3cf')),(.78,hx('bff1ea')),(1,hx('fffbe8'))],[RU,WH,GO,VI,RU]),
 'cream':([(0,hx('7d5c34')),(.3,hx('b8935a')),(.55,hx('dfc18c')),(.78,hx('f6e6c4')),(1,hx('fffbf0'))],[RU,EM,WH,VI,RU])}
W0,H0=129*6,94*6
def blur(D,s):
    a=np.asarray(D,float); m=int(s*4); q=np.exp(-(np.arange(-m,m+1)/s)**2/2); q/=q.sum()
    a=np.apply_along_axis(lambda z:np.convolve(z,q,'same'),0,a); return np.apply_along_axis(lambda z:np.convolve(z,q,'same'),1,a)
def bgcard(n,c0,c1,c2,seed):
    "glass card: deep colour, light rays from the jewel corner, gold dust along a curve, shiny gold edge"
    rg=np.random.default_rng(seed); yy,xx=np.mgrid[0:H0,0:W0]; u,v=xx/W0,yy/H0
    c0,c1,c2=map(np.array,(c0,c1,c2)); jx,jy=.78,.20; d=np.hypot((u-jx)*W0/H0,v-jy); an=np.arctan2(v-jy,(u-jx)*W0/H0)
    t=np.clip(d/1.35,0,1)[...,None]; im=(c2*(1-t)**2+2*c1*t*(1-t)+c0*t**2).astype(float)
    ray=sum(np.maximum(0,np.cos(an*k+p))**24 for k,p in ((5,.3),(8,1.7),(13,.9)))
    im+=(ray*np.exp(-d*1.7)*62)[...,None]*np.array([1,.94,.8])
    for k in range(3): # soft silk waves
        w=.5+.16*k+.12*np.sin(u*5+k*1.3+seed); im+=(np.exp(-((v-w)/.022)**2)*26+np.exp(-((v-w)/.10)**2)*12)[...,None]
    dust=np.zeros((H0,W0))
    for _ in range(1500):
        x=rg.random(); q=.16+.62*(1-x)**1.4+rg.normal(0,.10)
        if rg.random()<.3: q=rg.random()
        X,Y=int(x*W0),int(q*H0)
        if 0<=X<W0 and 0<=Y<H0: dust[Y,X]+=rg.uniform(.1,1)**4
    D=Image.fromarray(np.clip(dust,0,1).astype('float32'))
    g=lambda s,k: blur(D,s)*k
    im+=(g(1.5,17)+g(9,75))[...,None].clip(0,1.3)*np.array([255,226,150])
    for _ in range(26): # four pointed sparkles
        x,y,s,m=rg.random()*W0,rg.random()*H0,rg.uniform(5,17),rg.uniform(.4,1); dx,dy=np.abs(xx-x),np.abs(yy-y)
        im+=(np.clip(np.exp(-dx/s-dy/1.4)+np.exp(-dy/s-dx/1.4)+np.exp(-(dx**2+dy**2)/(s*.35)**2),0,1)*m*255)[...,None]
    im+=(np.clip(1-v/.34,0,1)**1.5*46)[...,None]; im*=(1-.30*np.clip((v-.72)/.28,0,1)**1.4)[...,None]
    r=84
    def rrd(ins): 
        qx=np.abs(xx-W0/2+.5)-(W0/2-ins-(r-ins)); qy=np.abs(yy-H0/2+.5)-(H0/2-ins-(r-ins)); return np.hypot(np.maximum(qx,0),np.maximum(qy,0))+np.minimum(np.maximum(qx,qy),0)-(r-ins)
    s=rrd(2); a=np.clip(.5-s,0,1); b=np.clip(-s/15,0,1); e=(s>-15)&(s<=.5)
    gx=np.gradient(s,axis=1); gy=np.gradient(s,axis=0); n_=np.sin(b*np.pi); lit=.5+.5*((-gx*.5-gy*.8)*np.cos(b*np.pi)); sh=np.clip(.35*n_+.75*lit+.25*np.sin(an*6),0,1)
    pal=np.dstack([np.interp(sh,[0,.35,.65,.85,1],q) for q in ([110,205,255,255,255],[52,130,200,238,255],[0,30,90,170,240])])
    im=np.where(e[...,None],pal,im); q=np.exp(-((s+18)/4)**2)*(s<-15); im*=(1-.55*q)[...,None]
    Image.fromarray(np.dstack([im.clip(0,255),a*255]).astype('uint8'),'RGBA').save(f'/tmp/w/a/bgc_{n}.png')
def crown2027():
    """2027 banner: our own palace at night over water, gold dust, fireworks"""
    p=Image.open(A+'home_header_bg.jpg').convert('RGB'); a=p.crop((160,330,1080,690)).resize((1140,446),Image.LANCZOS).crop((0,70,1140,346))
    x=np.asarray(a,float)/255; L=np.clip((x@np.array([.3,.59,.11])-.08)/.75,0,1); gy=np.linspace(0,1,276)[:,None]; L=L*(.40+.62*gy**1.6)
    st=[(0,(30,3,10)),(.2,(92,8,26)),(.42,(168,24,44)),(.62,(226,110,70)),(.8,(255,206,120)),(1,(255,244,200))]; xs=[q for q,_ in st]
    im=Image.fromarray(np.dstack([np.interp(L**1.05,xs,[c[j] for _,c in st]) for j in range(3)]).astype('uint8'))
    for c,cx,cy,s,k in ((((255,60,110),(255,130,160)),120,70,210,1),(((255,180,60),(255,220,130)),330,60,250,1),(((40,220,130),(120,255,180)),500,120,140,.9),(((120,160,255),(190,210,255)),1040,60,190,.9)):
        im=addto(im,burst(420,*c,3+cx%7,84).resize((s,s),Image.LANCZOS),cx,cy,k)
    im.save('/tmp/w/a/ban2027.png')
if __name__=='__main__':
    B0=[('charm',(44,6,96),(116,34,206),(206,140,255),3),('cp',(110,4,44),(222,30,96),(255,150,186),4),('family',(4,28,96),(20,92,214),(130,204,255),5)]
    with ProcessPoolExecutor(4) as ex:
        f=[ex.submit(hdr,n,*v) for n,v in H.items()]+[ex.submit(bgcard,*b) for b in B0]+[ex.submit(crown2027)]
        [q.result() for q in f]
    for i,(c,sd) in enumerate(((RU,3),(GO,4),(EM,5)),1): fw(*c,sd,60).resize((160,160),Image.LANCZOS).save(f'/tmp/w/a/fws{i}.png')

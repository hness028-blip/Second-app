from fx2 import *
import fx2, paint2 as P2
fx2.RAMP+= [((0,.55,.22),(.15,.95,.45),(.80,1,.75)),((1,.12,.40),(1,.45,.70),(1,.90,.95)),((.85,.03,.0),(1,.25,.05),(1,.75,.35))]   # 3 green 4 pink 5 red
FIRE,VIO,ICE,GRN,PNK,RED=range(6)
def sprites(k):
    """list of dicts: im (or list per frame), x,y, rot amplitude, breathing, flip, shadow"""
    D=lambda im,x,y,ra=1.2,br=.02,flip=False,r0=0,dy=.018,ph=0: dict(im=im,x=x,y=y,ra=ra,br=br,flip=flip,r0=r0,dy=dy,ph=ph)
    pair=lambda im,x,y,**q:[D(im,x,y,**q),D(im,-x,y,flip=True,**q)]
    if k=='svip4': return [D(P2.phoenix(330,'firegold',(1,.55,.1)),-.06,1.42,2.4,.03)]
    if k=='svip5': 
        d=P2.dragonside(212,'dgold'); return [*pair(P2.lionwalk(150,'red'),-1.52,-1.72,ra=.6,br=.015),*pair(d,1.36,-.12,ra=2.2,ph=.8,r0=-4),D(P2.firelion(268),0,1.32,1.2,.035)]
    if k=='svip6':
        return [*pair(P2.wingart(200),-1.02,1.40,ra=4,r0=-6),D([P2.maskfix(f'/tmp/b/mask6/{i:03d}.png',300) for i in range(32)],0,1.36,.8,.04)]
    if k=='svip1': return [*pair(P2.wingart(205,'silver'),-.82,1.36,ra=3.5,r0=-4),D(P2.crownart(252,None,(.12,.42,1)),0,1.38,.8,.02)]
    if k=='svip2': return [D(P2.crownlion(236),0,1.36,1.2,.03)]
    if k=='svip3':
        d=P2.dragonside(228,None); return [*pair(d,.62,1.30,ra=2.4,r0=-6),D(P2.crownart(150,None),0,1.66,.6,.02)]
    if k=='vip1': return [D(P2.crownart(200,'bronze',(1,.45,.05)),0,1.30,.8,.02)]
    if k=='vip2': return [D(P2.phoenix(270,'silver'),-.05,1.35,2.2,.03)]
    if k=='vip3': return [*pair(P2.wingart(150),-.62,1.32,ra=3.5,r0=-4),D(P2.crownart(196,None,(.05,.85,.35)),0,1.33,.8,.02)]
    if k=='vip4': return [D(P2.unicorn(268),.10,1.32,1.8,.025)]
    if k=='vip5': return [*pair(P2.wingart(172,'pink'),-.68,1.32,ra=3.5,r0=-4),D(P2.crownart(205,'pink',(1,.05,.35)),0,1.33,.8,.02)]
    if k=='vip6': return [D(P2.tiger(262),.04,1.30,1.5,.025)]
    if k=='vip7': return [D(P2.phoenix(290,None),-.05,1.38,2.2,.03)]
    if k=='vip8': return [D(P2.dragonside(262,'red'),.10,1.34,2.2,.03)]
# c1/c2 outer glow, emb embers, tint of plate, back flames, front flames, bolt colour, lava/crown burst
C={
'svip4':dict(c1=(1,.50,.10),c2=(1,.88,.55),emb=(1,.70,.28),tint=(.62,.40,.34),back=[(-1.5,.9,.7,0),(1.5,.9,.7,0)],front=[(-.86,-.62,.80,0),(.86,-.62,.80,0),(-.62,-.86,.60,0),(.62,-.86,.60,0),(-.95,-.25,.5,0),(.95,-.25,.5,0)],top=[(-.35,1.55,.55,0),(.25,1.55,.55,0)],bolt=None),
'svip5':dict(c1=(1,.16,.05),c2=(1,.80,.40),emb=(1,.45,.20),tint=(.80,.42,.42),back=[(-1.5,1.15,.95,5),(1.5,1.15,.95,5),(-1.7,-.9,.9,5),(1.7,-.9,.9,5),(-1.2,-1.7,.6,5),(1.2,-1.7,.6,5)],front=[(-.90,.10,.55,5),(.90,.10,.55,5)],top=[(0,1.55,.45,0),(-.5,1.45,.6,5),(.5,1.45,.6,5)],bolt=None,breath=True),
'svip6':dict(c1=(.48,.18,1),c2=(.85,.65,1),emb=(.85,.70,1),tint=(.62,.44,.60),back=[(-1.6,1.1,.95,1),(1.6,1.1,.95,1),(-1.75,-.6,.9,1),(1.75,-.6,.9,1),(-1.3,-1.75,.6,1),(1.3,-1.75,.6,1)],front=[(-.92,-.2,.5,1),(.92,-.2,.5,1)],top=[],bolt=(.60,.30,1),laser=True),
'svip1':dict(c1=(.15,.45,1),c2=(.70,.88,1),emb=(.70,.88,1),tint=(.45,.50,.70),back=[(-1.5,.7,.6,2),(1.5,.7,.6,2)],front=[],top=[],bolt=(.35,.65,1)),
'svip2':dict(c1=(.10,.85,.40),c2=(.85,1,.60),emb=(.75,1,.65),tint=(.40,.60,.48),back=[(-1.55,.75,.8,3),(1.55,.75,.8,3),(-1.6,-.5,.7,3),(1.6,-.5,.7,3)],front=[(-.92,-.25,.45,3),(.92,-.25,.45,3)],top=[],bolt=None),
'svip3':dict(c1=(1,.12,.12),c2=(1,.62,.45),emb=(1,.60,.40),tint=(.62,.36,.40),back=[(-1.55,.9,.85,5),(1.55,.9,.85,5),(-1.65,-.6,.75,5),(1.65,-.6,.75,5)],front=[(-.90,-.2,.5,5),(.90,-.2,.5,5)],top=[(0,1.35,.8,5)],bolt=(1,.35,.25),breath2=True),
'vip1':dict(c1=(1,.45,.18),c2=(1,.80,.60),emb=(1,.78,.50),tint=(.55,.45,.42),back=[],front=[],top=[],bolt=None),
'vip2':dict(c1=(.45,.65,1),c2=(.90,.96,1),emb=(.90,.96,1),tint=(.42,.46,.58),back=[],front=[],top=[],bolt=None),
'vip3':dict(c1=(.15,.85,.40),c2=(.95,1,.60),emb=(1,.95,.55),tint=(.40,.58,.46),back=[],front=[],top=[],bolt=None),
'vip4':dict(c1=(.52,.20,1),c2=(.88,.70,1),emb=(.92,.78,1),tint=(.55,.42,.72),back=[(-1.35,.6,.55,1),(1.35,.6,.55,1)],front=[],top=[],bolt=None),
'vip5':dict(c1=(1,.22,.52),c2=(1,.78,.88),emb=(1,.80,.90),tint=(.66,.42,.52),back=[(-1.35,.5,.55,4),(1.35,.5,.55,4)],front=[],top=[],bolt=None),
'vip6':dict(c1=(.20,.60,1),c2=(.80,.95,1),emb=(.85,.96,1),tint=(.40,.52,.66),back=[(-1.4,.6,.6,2),(1.4,.6,.6,2)],front=[],top=[],bolt=(.45,.80,1)),
'vip7':dict(c1=(.12,.40,1),c2=(.75,.88,1),emb=(.75,.90,1),tint=(.38,.46,.72),back=[(-1.45,.6,.75,2),(1.45,.6,.75,2)],front=[(-.90,-.25,.42,2),(.90,-.25,.42,2)],top=[],bolt=(.35,.65,1)),
'vip8':dict(c1=(1,.20,.06),c2=(1,.72,.35),emb=(1,.62,.28),tint=(.58,.34,.34),back=[(-1.45,.7,.8,0),(1.45,.7,.8,0)],front=[(-.90,-.25,.48,0),(.90,-.25,.48,0)],top=[(.25,1.4,.6,0)],bolt=None,breathV=True)}
def over(cv,Q):
    qa=np.asarray(cv).astype(np.float32)/255; qe=np.clip(Q.max(-1),0,1); aa=1-(1-qa[...,3])*(1-qe); qc=(qa[...,:3]*qa[...,3:]*(1-qe[...,None])+Q)/np.maximum(aa,1e-3)[...,None]; return Image.fromarray((np.clip(np.concatenate([qc,aa[...,None]],-1),0,1)*255).astype(np.uint8),'RGBA')
def run3(k,src,dst,frames=range(N)):
    c=C[k]; sv=k[0]=='s'; rng=np.random.default_rng(sum(map(ord,k))); os.makedirs(dst,exist_ok=True); SP=sprites(k); pts=None
    em=[(rng.uniform(-1.6,1.6),rng.uniform(-1.6,1),rng.uniform(.6,1.4),rng.random(),rng.uniform(1.2,2.6)) for _ in range(42 if sv else 24)]
    w,h,y0=.78*.96,.255*.93,-1.42; pm=Image.new('L',(S*2,S*2),0); ImageDraw.Draw(pm).polygon([(px(x)*2,py(y0+y)*2) for x,y in ((-w,.02),(-w*.72,h),(w*.72,h),(w,.02),(w*.62,-h*.86),(0,-h*1.75),(-w*.62,-h*.86))],fill=255); pm=np.asarray(pm.resize((S,S),Image.LANCZOS)).astype(np.float32)[...,None]/255
    g0=np.random.default_rng(3).random((S,S)); g0=ni.gaussian_filter((g0>.985).astype(np.float32),.8)*3.2
    rr=np.hypot(Xg-S/2,Yg-S/2)/U; hole=np.clip((rr-.97)/.10,0,1)
    for i in frames:
        t=i/N; T2=2*math.pi*t; cv=Image.open(src(i)).convert('RGBA')
        if c['top']:
            Q=np.zeros((S,S,3),np.float32)
            for j,(x,y,s,q) in enumerate(c['top']): fire(Q,t,x,y,s,q,j+21,w=.45)
            cv=over(cv,Q)
        for s in SP:
            b=math.sin(T2-s['ph']); im=s['im'][i] if isinstance(s['im'],list) else s['im']; sg=-1 if s['flip'] else 1
            cv=shadow(cv,im,s['x'],s['y'],s['flip'],.65); cv=place(cv,im,s['x'],s['y']+s['dy']*b,(s['r0']+s['ra']*b)*sg,1+s['br']*b,s['flip'])
        qa=np.asarray(cv).astype(np.float32)/255; g=g0*(.5+.5*np.sin(T2*2+Xg*.09)); q3=qa[...,:3]*(1-pm*(1-np.array(c['tint'])))+g[...,None]*pm*np.array(c['emb'])
        qa=np.concatenate([np.clip(q3,0,1),qa[...,3:]],-1); lc,m,e=label(k,t); a=qa[...,3]; rgb=qa[...,:3]*a[...,None]
        rgb=rgb*(1-e[...,None]*.85)+np.array([.10,.03,.04])*e[...,None]*.85; rgb=rgb*(1-m[...,None])+lc*m[...,None]
        L=np.zeros((S,S,3),np.float32); B=np.zeros((S,S,3),np.float32); p=.8+.2*math.sin(T2)
        B+=(np.clip(ni.gaussian_filter(a,17),0,1)**1.2*(1-a)*hole*(.62 if sv else .48)*p)[...,None]*np.array(c['c1'])+(np.clip(ni.gaussian_filter(a,4)*1.25,0,1)*(1-a)*hole*.75*p)[...,None]*np.array(c['c2'])
        L+=ni.gaussian_filter(np.clip(rgb-.82,0,1)*2.0,(5,5,0))*.40*np.clip(hole+a,0,1)[...,None]
        if pts is None: ys,xs=np.where((rgb.max(-1)>.93)&(a>.95)); q=rng.integers(0,len(xs),26 if sv else 16); pts=(xs[q],ys[q])
        for j,(x,y,s,q) in enumerate(c['back']): fire(B,t,x,y,s,q,j+1)
        Q=np.zeros_like(L)
        for j,(x,y,s,q) in enumerate(c['front']): fire(Q,t,x,y,s,q,j+7,w=.30)
        L+=Q*.8
        env=float(np.clip((math.sin(math.pi*min(1,max(0,(t-.12)/.80)))-.35)*2.2,0,1))
        if c.get('breath'): Q=np.zeros_like(L); fire(Q,t,.0,1.02,.80,RED,3,True,env,.55); L+=Q
        if c.get('breath2') or c.get('breathV'):
            Q=np.zeros_like(L); xs_=(( -.16,.16) if c.get('breath2') else (-.42,))
            for j,x in enumerate(xs_): fire(Q,t,x,1.05,.62,FIRE,3+j,True,env,.42)
            L+=Q
        if c.get('laser') and .40<t<.72:       # blue beams from the diamonds to the plate and up to the head
            z=math.sin(math.pi*(t-.40)/.32)
            for sx in(-1,1):
                P=np.array([px(sx*1.5),py(-.02)]); Qp=np.array([px(sx*.45),py(1.05)]); d=Qp-P; n=np.hypot(*d); d/=n; s=(Xg-P[0])*d[0]+(Yg-P[1])*d[1]; o=np.abs(-(Xg-P[0])*d[1]+(Yg-P[1])*d[0]); on=np.clip(s/6,0,1)*np.clip((n-s)/6,0,1)*z
                L+=(np.exp(-(o/1.6)**2)*on)[...,None]*np.array([.95,.9,1])+(np.exp(-(o/6)**2)*on*.6)[...,None]*np.array([.45,.25,1])
        if c['bolt']:
            r2=np.random.default_rng(700+i//2)
            for b in range(3 if sv else 1):
                if r2.random()<.55: A0=r2.uniform(-.7,.45); A1=A0+r2.uniform(.35,.7); A0,A1=(A0,A1) if r2.random()<.5 else (math.pi-A0,math.pi-A1); arc(L,r2,(1.14*math.cos(A0),1.14*math.sin(A0)),(1.14*math.cos(A1),1.14*math.sin(A1)),c['bolt'],.75)
            if k=='svip6':
                for sx in(-1,1):
                    if (i//2)%3!=0: arc(L,r2,(sx*1.72,.12),(sx*1.28,-.14),(.3,.7,1),.7); arc(L,r2,(sx*1.30,.10),(sx*1.70,-.16),(.3,.7,1),.5)
        if k=='svip4':        # glowing lava light rising from the bottom of the photo
            L+=(np.exp(-((rr-.98)/.10)**2)*np.clip((Yg-S/2)/U*.9+.1,0,1)*(.45+.15*math.sin(T2))*(rr<1.02))[...,None]*np.array([1,.28,.03])
        for (x,y,sp,ph,r) in em:
            q=(t+ph)%1; yy=y+sp*q; stamp(L,px(x+.06*math.sin(6.28*(q+ph))),py(yy),r,c['emb'],.85*math.sin(math.pi*q)**.7*(1 if np.hypot(x,yy)>1 else .2))
        for j in range(len(pts[0])):
            z=(t+j*.618)%1; star(L,pts[0][j],pts[1][j],(22,32,46)[j%3] if sv else (18,26,36)[j%3],c['emb'],max(0,1-abs(z-.5)/.15))
        star(L,px(0),py(-1.02),54,c['emb'],.45+.45*math.sin(T2*2))
        # soft highlight sweeping over all the metal
        L+=(np.exp(-((Xg+Yg*.5-(t*1.9-.25)*S*1.3)/26)**2)*a*.16)[...,None]*np.array(c['c2'])
        al=lambda c_:np.clip(c_.max(-1),0,1); B=np.clip(B,0,1); L=np.clip(L,0,1.3)
        pr=B*(1-a[...,None])+rgb; Aa=1-(1-a)*(1-al(B)); pr=pr+L*(1-.35*np.clip(pr,0,1)); Aa=1-(1-Aa)*(1-al(L)); pr=np.clip(pr,0,1); Aa=np.maximum(Aa,pr.max(-1))
        out=np.concatenate([pr/np.maximum(Aa,1e-4)[...,None],Aa[...,None]],-1); Image.fromarray((np.clip(out,0,1)*255+.5).astype(np.uint8),'RGBA').save(f'{dst}/{i:03d}.png',compress_level=1)
if __name__=='__main__':
    for k in sys.argv[2:]:
        if sys.argv[1]=='t': run3(k,lambda i:f'st/m{k}.png',f'ft3/{k}',[4,14])
        else: run3(k,lambda i:f'seq2/{k}/{i:03d}.png',f'out2/{k}')

import numpy as np, json, math, sys, os
from PIL import Image
from scipy import ndimage as ni
S=768;N=32;U=S/4.7
px=lambda x:S/2+x*U; py=lambda y:S/2-y*U
Yg,Xg=np.mgrid[0:S,0:S].astype(np.float32)
def tn(n,cx,cy,seed):   # tileable smooth noise
    r=np.random.default_rng(seed).random((cy,cx)); big=np.tile(r,(3,3)); z=ni.zoom(big,(n/cy,n/cx),order=3,mode='grid-wrap',grid_mode=True); return z[n:2*n,n:2*n].astype(np.float32)
T=256; NO=[tn(T,6,5,1),tn(T,12,10,2),tn(T,24,20,3)]
def samp(k,u,v): return ni.map_coordinates(NO[k],[(v*T)%T,(u*T)%T],order=1,mode='grid-wrap')
RAMP=[((1.0,.16,.0),(1,.58,.05),(1,.92,.50)),((.35,.08,1),(.72,.35,1),(.97,.88,1)),((.05,.30,1),(.18,.75,1),(.88,1,1))]
def ramp(i,c):
    A,B,C=[np.array(q) for q in RAMP[c]]; i=i[...,None]
    return A*np.clip(i*2.0,0,1)+(B-A)*np.clip(i*2-.6,0,1)+(C-B)*np.clip(i*2.2-1.35,0,1)
def fire(out,t,x,y,s,c,seed,down=False,env=1,w=.42):
    X0,Y0=px(x),py(y); L=s*U; ww=w*L
    x0,x1=max(0,int(X0-1.3*L)),min(S,int(X0+1.3*L)); y0,y1=(max(0,int(Y0-6)),min(S,int(Y0+L*1.15))) if down else (max(0,int(Y0-L*1.25)),min(S,int(Y0+L*.3)))
    if env<=.01 or x1<=x0 or y1<=y0: return
    X=(Xg[y0:y1,x0:x1]-X0)/L; h=((Yg[y0:y1,x0:x1]-Y0) if down else (Y0-Yg[y0:y1,x0:x1]))/L
    v=-h*.42; u=X*.75+seed*.37
    wob=(samp(0,X*.1+seed*.21,v+t)-.5)*.75*np.clip(h,0,1)          # tongues bend as they rise
    n=(.5*samp(0,u+wob,v+t)+.32*samp(1,u+wob,v+2*t)+.18*samp(2,u+wob,v+2*t)-.5)*3.0   # about -1..1
    hh=np.clip(h,0,1.2); hw=(w*(.13+.62*hh) if down else w*(.62+.38*np.clip(h*4,0,1)-.55*hh))
    r=np.clip(np.abs(X+wob*.5)/hw,0,3); reach=1.0 if not down else .35+.65*env
    base=(1-r**1.7)*np.clip((h+.16)*4,0,1)
    i=np.clip(base*1.05-(hh/reach)**1.3*.95+n*(.28+.55*hh),0,1)*np.clip(base*5,0,1)*np.clip((1.12-h)*5,0,1)
    i=np.clip(i*1.55,0,1)*env
    out[y0:y1,x0:x1]+=ramp(i*.88,c)*np.clip(i*2.4,0,1)[...,None]
def stamp(out,x,y,r,col,a):
    R=int(r*3+2);x0,x1,y0,y1=int(x)-R,int(x)+R+1,int(y)-R,int(y)+R+1
    if x0<0 or y0<0 or x1>S or y1>S: return
    X,Y=Xg[y0:y1,x0:x1]-x,Yg[y0:y1,x0:x1]-y
    out[y0:y1,x0:x1]+=(np.exp(-(X*X+Y*Y)/(r*r))*a)[...,None]*np.array(col)
def star(out,x,y,r,col,a):
    R=int(r*1.2)+3;x0,x1,y0,y1=int(x)-R,int(x)+R+1,int(y)-R,int(y)+R+1
    if x0<0 or y0<0 or x1>S or y1>S or a<.02: return
    X,Y=np.abs(Xg[y0:y1,x0:x1]-x),np.abs(Yg[y0:y1,x0:x1]-y)
    f=np.exp(-Y/ .9-X/(r*.35))+np.exp(-X/.9-Y/(r*.35))+.8*np.exp(-(X*X+Y*Y)/(r*.16)**2)
    out[y0:y1,x0:x1]+=(np.clip(f,0,1.4)*a)[...,None]*(np.array(col)*.5+.5)
def bolt(out,rng,col,a):
    a0=rng.uniform(-60,200);span=rng.uniform(35,75);n=26;ang=np.radians(np.linspace(a0,a0+span,n));R=1.24+np.cumsum(rng.normal(0,.055,n));R-=np.linspace(0,R[-1]-1.24,n)
    P=np.stack([px(R*np.cos(ang)),py(R*np.sin(ang))],1); line=np.zeros((S,S),np.float32)
    segs=[P]
    k=rng.integers(6,18); d=rng.uniform(.15,.4); m=8; q=np.linspace(0,1,m)[:,None]; an=ang[k]+rng.uniform(-.5,.5); e=P[k]+np.array([math.cos(an),-math.sin(an)])*d*U; segs.append(P[k]*(1-q)+e*q+rng.normal(0,2.5,(m,2))*(q>0))
    for sg in segs:
        for p,q2 in zip(sg[:-1],sg[1:]):
            L=max(2,int(np.hypot(*(q2-p))*2)); s=np.linspace(0,1,L); xs=np.clip((p[0]+(q2[0]-p[0])*s),0,S-1).astype(int); ys=np.clip((p[1]+(q2[1]-p[1])*s),0,S-1).astype(int); line[ys,xs]=1
    core=np.clip(ni.gaussian_filter(line,.7)*1.7,0,1); g=ni.gaussian_filter(line,4)*4
    out+=(core[...,None]*np.array([.95,.97,1])+np.clip(g,0,.55)[...,None]*np.array(col))*a

from PIL import ImageDraw,ImageFont,ImageFilter
import paint
Z=1.5
def place(cv,im,x,y,rot=0,sc=1,flip=False):
    if flip: im=im.transpose(Image.FLIP_LEFT_RIGHT)
    if sc!=1: im=im.resize((round(im.width*sc),round(im.height*sc)),Image.BICUBIC)
    if rot: im=im.rotate(rot,Image.BICUBIC,expand=True)
    X,Y=round(px(x)-im.width/2),round(py(y)-im.height/2); t=Image.new('RGBA',(S,S),(0,0,0,0)); t.paste(im,(X,Y)); return Image.alpha_composite(cv,t)
def shadow(cv,im,x,y,flip=False,a=.6):
    t=Image.new('RGBA',(S,S),(0,0,0,0)); t=place(t,im,x,y-.05,0,1.02,flip); al=t.getchannel('A').filter(ImageFilter.GaussianBlur(9)).point(lambda v:int(v*a)); base=cv.getchannel('A'); 
    al=Image.fromarray((np.asarray(al).astype(np.float32)*np.asarray(base)/255).astype(np.uint8)); s=Image.new('RGBA',(S,S),(18,5,0,255)); s.putalpha(al); return Image.alpha_composite(cv,s)
FT=ImageFont.truetype('/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf',63*3)
def label(k,t):
    m=Image.new('L',(S*3,S*3),0); ImageDraw.Draw(m).text((S*1.5,py(-1.465)*3),k.upper(),font=FT,anchor='mm',fill=255); e=m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(5)); m=np.asarray(m.resize((S,S),Image.LANCZOS)).astype(np.float32)/255; e=np.asarray(e.resize((S,S),Image.LANCZOS)).astype(np.float32)/255
    v=np.clip((Yg-(py(-1.465)-24))/48,0,1); c=np.stack([np.interp(v,[0,.45,.55,1],q) for q in((1,1,1,1),(.99,.93,.80,.62),(.88,.62,.36,.10))],-1)
    sw=np.exp(-((Xg+Yg*.6-(t*1.8-.2)*S*1.4)/22)**2)[...,None]; c=np.clip(c+sw*.6,0,1); return c,m,e
def diamond(cv,x,y,r,cols):
    k=4; X,Y=px(x)*k,py(y)*k; r*=U*k; o=Image.new('RGBA',(S*k,S*k),(0,0,0,0)); d=ImageDraw.Draw(o); P=[(X,Y-r*1.25),(X+r*.85,Y-r*.3),(X+r*.62,Y+r*.55),(X,Y+r*1.25),(X-r*.62,Y+r*.55),(X-r*.85,Y-r*.3)]
    d.polygon([(X+(a-X)*1.28,Y+(b-Y)*1.28) for a,b in P],fill=(255,214,120,255)); d.polygon([(X+(a-X)*1.12,Y+(b-Y)*1.12) for a,b in P],fill=(140,80,16,255))
    for i in range(6): d.polygon([P[i],P[(i+1)%6],(X,Y-r*.1)],fill=cols[i%len(cols)]+(255,))
    return Image.alpha_composite(cv,o.resize((S,S),Image.LANCZOS))
def glowmask(a,s): return ni.gaussian_filter(a,s)
def run(k,frames=range(32)):
    lv7=k=='svip7'; rng=np.random.default_rng(5); os.makedirs(f'out2/{k}',exist_ok=True)
    if lv7: LH=paint.lionhead(262); CL=paint.cornerlion(268)
    else:
        import paint2; OP=[float(np.clip((math.sin(math.pi*min(1,max(0,(i/N-.14)/.74)))-.05)*1.35,0,1)) for i in range(N)]; DR=paint2.dragonopen(372,OP)
    pts=None; em=[(rng.uniform(-1.7,1.7),rng.uniform(-1.7,1),rng.uniform(.6,1.4),rng.random(),rng.uniform(1.2,2.6)) for _ in range(46)]
    burst=[(sx*(1.45+rng.uniform(-.1,.5)),1.25+rng.uniform(-.1,.75),rng.random()) for sx in(-1,1) for _ in range(9)]
    for i in frames:
        t=i/N; T2=2*math.pi*t; cv=Image.open(f'seq2/{k}/{i:03d}.png').convert('RGBA')
        if lv7:
            for fl in(False,True):
                sx=-1 if not fl else 1; cv=shadow(cv,CL,sx*1.40,-1.27,fl); cv=place(cv,CL,sx*1.40,-1.27+.015*math.sin(T2),(1.6*math.sin(T2))*(-sx),1,fl)
            Q=np.zeros((S,S,3),np.float32)
            for j,(x,y,s) in enumerate(((-.62,1.0,.85),(.62,1.0,.85),(-.38,.72,.6),(.38,.72,.6),(0,1.5,.9))): fire(Q,t,x,y,s,0,j+13,w=.45)
            qa=np.asarray(cv).astype(np.float32)/255; qe=np.clip(Q.max(-1),0,1); aa=1-(1-qa[...,3])*(1-qe); qc=(qa[...,:3]*qa[...,3:]*(1-qe[...,None])+Q)/np.maximum(aa,1e-3)[...,None]; cv=Image.fromarray((np.clip(np.concatenate([qc,aa[...,None]],-1),0,1)*255).astype(np.uint8),'RGBA')
            roar=np.clip(math.sin(math.pi*min(1,max(0,(t-.12)/.80))),0,1); sc=1+.05*roar; cv=shadow(cv,LH[i],0,1.27); cv=place(cv,LH[i],0,1.27+.02*math.sin(T2),1.2*math.sin(T2),sc)
            cv=diamond(cv,0,2.0+.03*math.sin(T2),.135,[(250,250,255),(150,160,190),(60,64,92),(30,32,52),(84,90,120),(200,206,226)])
        else:
            dy=.03*math.sin(T2); ro=-3+4*math.sin(T2); cv=shadow(cv,DR[i],.10,.919,a=.75); cv=place(cv,DR[i],.10,.919+dy,ro,1+.025*math.sin(T2))
        w,h,y0=.78*.96,.255*.93,-1.42; pm=Image.new('L',(S*2,S*2),0); ImageDraw.Draw(pm).polygon([(px(x)*2,py(y0+y)*2) for x,y in ((-w,.02),(-w*.72,h),(w*.72,h),(w,.02),(w*.62,-h*.86),(0,-h*1.75),(-w*.62,-h*.86))],fill=255); pm=np.asarray(pm.resize((S,S),Image.LANCZOS)).astype(np.float32)[...,None]/255
        qa=np.asarray(cv).astype(np.float32)/255; g=np.random.default_rng(3).random((S,S)); g=ni.gaussian_filter((g>.985).astype(np.float32),.8)*3.2*(.5+.5*np.sin(T2*2+Xg*.09)); tint=np.array([.16,.15,.17]) if lv7 else np.array([.50,.42,.62])
        q3=qa[...,:3]*(1-pm*(1-tint))+g[...,None]*pm*(np.array([1,.75,.25]) if lv7 else np.array([.6,.8,1])); qa=np.concatenate([np.clip(q3,0,1),qa[...,3:]],-1)
        cv=Image.fromarray((qa*255).astype(np.uint8),'RGBA')
        c,m,e=label(k,t); f=np.asarray(cv).astype(np.float32)/255; a=f[...,3]; rgb=f[...,:3]*a[...,None]
        rgb=rgb*(1-e[...,None]*.85)+np.array([.10,.03,.02])*e[...,None]*.85; rgb=rgb*(1-m[...,None])+c*m[...,None]
        L=np.zeros((S,S,3),np.float32); B=np.zeros((S,S,3),np.float32); rr=np.hypot(Xg-S/2,Yg-S/2)/U; hole=np.clip((rr-.97)/.10,0,1); p=.8+.2*math.sin(T2)
        G1=np.array([1,.55,.10]) if lv7 else np.array([.45,.50,1]); G2=np.array([1,.86,.45]) if lv7 else np.array([.95,.65,1])
        B+=(np.clip(ni.gaussian_filter(a,17),0,1)**1.2*(1-a)*hole*.62*p)[...,None]*G1+(np.clip(ni.gaussian_filter(a,4)*1.25,0,1)*(1-a)*hole*.75*p)[...,None]*G2
        hi=np.clip(rgb-.82,0,1)*2.0; L+=ni.gaussian_filter(hi,(5,5,0))*.42*np.clip(hole+a,0,1)[...,None]
        lum=rgb.max(-1)
        if pts is None: ys,xs=np.where((lum>.93)&(a>.95)); q=rng.integers(0,len(xs),26); pts=(xs[q],ys[q])
        if lv7:
            Q=np.zeros_like(L)      # flames on the shoulders and inside the ring
            for j,(x,y,s) in enumerate(((-1.62,.95,1.0),(1.62,.95,1.0),(-1.75,-.75,.95),(1.75,-.75,.95))): fire(Q,t,x,y,s,0,j+1)
            B+=Q*.9
            Q=np.zeros_like(L)
            for j,(x,y,s) in enumerate(((-.93,.15,.62),(.93,.15,.62),(-.78,.50,.50),(.78,.50,.50))): fire(Q,t,x,y,s,0,j+7,w=.30)
            L+=Q*np.array([1,.55,.45])*.8
            env=float(np.clip((roar-.35)*2.2,0,1)); Q=np.zeros_like(L); fire(Q,t,-.02,.98,.95,0,3,True,env,.62); L+=Q
            for (x,y,ph) in burst:   # golden streaks shooting from the top corners
                q=(t+ph*.3+.45)%1
                if q<.35:
                    z=q/.35; dx,dy=x-math.copysign(.95,x),y-.8; n=math.hypot(dx,dy); ux,uy=dx/n,dy/n
                    for w in np.linspace(0,1,14): stamp(L,px(x+ux*(z*.35+w*.13)),py(y+uy*(z*.35+w*.13)),1.7,(1,.72,.25),(1-z)*.55)
            boltc=(.25,1,.95); r2=np.random.default_rng(900+i//2)
            if (i//2)%8 in(1,2,4,5): arc(L,r2,(-.55,-1.52),(.55,-1.38),boltc,.8)
            for sx in(-1,1):
                if (i//2)%8 in(3,4,6): arc(L,r2,(sx*1.62,-1.75),(sx*1.22,-1.50),boltc,.7)
                if (i//2)%3!=0: arc(L,r2,(sx*1.80,.02),(sx*1.32,.45),(1,.85,.35),.45)
            gl=1
        else:
            e1=float(np.clip((t-.38)*9,0,1)*np.clip((.90-t)*4.5,0,1)); Q=np.zeros_like(L)     # twin eruption over the plate
            for j,(x,y,s) in enumerate(((-.42,-1.08,1.25),(.42,-1.08,1.25),(-.68,-1.05,.85),(.68,-1.05,.85),(0,-1.1,.7))): fire(Q,t,x,y,s*(.5+.5*e1),0,j+2,False,e1,.30)
            L+=Q*.95; fl=np.exp(-((t-.46)/.055)**2); L+=(np.exp(-((Xg-S/2)/(U*.75))**2-((Yg-py(-1.02))/(U*.30))**2)*fl*1.1)[...,None]*np.array([1,.93,.65])
            Q=np.zeros_like(L)
            for j,(x,y,s) in enumerate(((-1.74,-.45,.95),(1.74,-.45,.95),(-1.5,.9,.8),(1.5,.9,.8))): fire(Q,t,x,y,s,1 if j<2 else 2,j+4)
            B+=Q*.85
            for j in range(34):      # blue embers over the photo
                rg=np.random.default_rng(j+50); q=(t+rg.random())%1; x0=rg.normal(0,.36); stamp(L,px(x0+.10*math.sin(6.28*(q+rg.random()))),py(-.92+q*rg.uniform(.5,1.15)),rg.uniform(1.6,4.2),(.08,.42,1),1.1*math.sin(math.pi*q)*(1-q*.4))
            envd=float(np.clip((OP[i]-.45)*2.4,0,1)); Q=np.zeros_like(L); fire(Q,t,-.40,.86,.82,2,5,True,envd,.60); L+=Q*1.05
            L+=(np.exp(-((Xg-S/2)/(U*.42))**2-((Yg-py(-.86))/(U*.26))**2)*(.42+.12*math.sin(T2)))[...,None]*np.array([.05,.35,1])
            r2=np.random.default_rng(400+i//2)
            for b in range(3):
                if r2.random()<.6: A0=r2.uniform(0,6.28); A1=A0+r2.uniform(.35,.8); arc(L,r2,(1.12*math.cos(A0),1.12*math.sin(A0)),(1.12*math.cos(A1),1.12*math.sin(A1)),(.55,.75,1),.75)
            L+=(np.exp(-((Xg-px(-.22))**2+(Yg-py(.98))**2)/(U*.22)**2)*(.18+.18*math.sin(T2+1)))[...,None]*np.array([1,.4,.9])
        colr=(1,.88,.55) if lv7 else (.85,.90,1)
        for (x,y,sp,ph,r) in em:
            q=(t+ph)%1; yy=y+sp*q; stamp(L,px(x+.06*math.sin(6.28*(q+ph))),py(yy),r,colr,.85*math.sin(math.pi*q)**.7*(1 if np.hypot(x,yy)>1 else .2))
        for j in range(26):
            z=(t+j*.618)%1; tw=max(0,1-abs(z-.5)/.15); star(L,pts[0][j],pts[1][j],(22,32,46)[j%3],colr,tw)
        if lv7: star(L,px(0),py(2.0),62,(1,1,1),.55+.45*math.sin(T2*2)); star(L,px(.68),py(-1.42),70,(1,.95,.75),max(0,1-abs(t-.55)/.10))
        else: star(L,px(0),py(-.98),66,(.8,.9,1),.5+.5*math.sin(T2*2))
        al=lambda c:np.clip(c.max(-1),0,1); B=np.clip(B,0,1); L=np.clip(L,0,1.3)
        pr=B*(1-a[...,None])+rgb; Aa=1-(1-a)*(1-al(B)); pr=pr+L*(1-.35*np.clip(pr,0,1)); Aa=1-(1-Aa)*(1-al(L)); pr=np.clip(pr,0,1); Aa=np.maximum(Aa,pr.max(-1))
        out=np.concatenate([pr/np.maximum(Aa,1e-4)[...,None],Aa[...,None]],-1); Image.fromarray((np.clip(out,0,1)*255+.5).astype(np.uint8),'RGBA').save(f'out2/{k}/{i:03d}.png',compress_level=1)
def arc(out,rng,p,q,col,a):
    n=16; s=np.linspace(0,1,n); d=np.array(q)-np.array(p); nrm=np.array([-d[1],d[0]]); off=np.cumsum(rng.normal(0,.11,n)); off-=np.linspace(0,off[-1],n); P=np.array(p)+s[:,None]*d+off[:,None]*nrm; P=np.stack([px(P[:,0]),py(P[:,1])],1); line=np.zeros((S,S),np.float32)
    for u,v in zip(P[:-1],P[1:]):
        L=max(2,int(np.hypot(*(v-u))*2)); w=np.linspace(0,1,L); line[np.clip(u[1]+(v[1]-u[1])*w,0,S-1).astype(int),np.clip(u[0]+(v[0]-u[0])*w,0,S-1).astype(int)]=1
    out+=(np.clip(ni.gaussian_filter(line,1.0)*2.4,0,1)[...,None]*np.array([.95,1,1])+np.clip(ni.gaussian_filter(line,5)*5,0,.6)[...,None]*np.array(col))*a
if __name__=='__main__': run(sys.argv[1])

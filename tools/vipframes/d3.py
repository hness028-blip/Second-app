from d2 import *
E3=lambda n,c,e=.10: mat('e3'+n,c,.75,.16,e,c,1)
def M(n,c,r=.18,e=0): return mat('m3'+n,c,1,r,e)
def each(f):
    for s in(1,-1): f(s)
def body(rm,rm2,inner=None,R=1.05):
    ring(R,.085,rm,.10); ring(R+.12,.07,rm2,.02)
    if inner: ring(R-.055,.022,inner,.17)
def plateset(face,rim,crownm,gemm_,wm=None,crown_s=.78,wing=True):
    """name plate, crown and small wings holding it"""
    if wing:
        for f in(1,-1):
            for i,(L,r) in enumerate(((1.0,-1.05),(.92,-1.35),(.78,-1.68),(.60,-2.0))): sb(L,.15,rim if i%2==0 else crownm,wm or metal('pale'),(.52,-1.38-.05*i,.36-.05*i),r,.35,f,shape='flame',wig=.03,ph=i*.5)
    bigcrown(-.98,crown_s,crownm,gemm_); bigshield(face,rim)
def fan(x,y,z,n,L0,L1,W,a0,a1,rim,face,bend=.4,dx=0,dy=0,shape='feather',wig=.04):
    """row of feathers, both sides"""
    for f in(1,-1):
        for i in range(n):
            t=i/max(1,n-1); o=blade(L0+(L1-L0)*t,W,rim,(x+dx*t,y+dy*t,z-.014*i),a0+(a1-a0)*t,bend,shape=shape,flip=f,inlay=face); o['wig']=wig*(1-.4*t); o['ph']=t*1.4
def arcs(specs,rim,face,**k):
    for f in(1,-1):
        for i,(x,y,z,L,W,r,b,sh) in enumerate(specs): sb(L,W,rim,face,(x,y,z),r,b,f,shape=sh,wig=k.get('wig',.018),ph=i*.6)
def gems(P,m,s,k=8,rot=0):
    for x,y,z,r in P:
        for f in(1,-1): gem((x*f,y,z),r,r*1.15,m,s,k=k,rot=rot)
def leaves(A0,A1,n,R,L,W,m,m2=None,z=.18,yo=-.05):
    """overlapping plates along the ring, degrees from +x"""
    for f in(1,-1):
        for i in range(n):
            t=i/(n-1); A=math.radians(A0+(A1-A0)*t); sb(L,W,m,m2,(R*math.cos(A),R*math.sin(A)+yo,z+.012*i),A-.35,.35,f,shape='leaf',wig=0)
def gleaf(): return metal('gold'),metal('dgold'),metal('pale')
# ------------------------------------------------ SVIP
def svip4():
    g,d,p=gleaf(); w=pearl(); org=E3('org',(1,.17,.015),.25); s=metal('silver'); st=metal('steel')
    body(M('or',(1,.36,.06),.2,.25),st,glow('l4',(1,.42,.08),1.6)); ring(1.30,.10,st,-.06); ring(1.42,.03,s,.0)
    D.upw(1.36,34,-34,13,.84,.15,s,M('sm4',(.52,.50,.56),.25),(34,22),.45,-.18,.04)                      # white feathers at the sides
    for i,(y,L,W) in enumerate(((-.05,2.25,.26),(.10,2.0,.24),(.25,1.72,.22),(.40,1.42,.20))):      # long golden wings closing the circle
        for f in(1,-1): sb(L,W,g if i%2 else d,mat('hon4',(1,.62,.20),.9,.2,.04,None,1),(1.92-.13*i,y,-.30+.07*i),.10,.92+.05*i,f,wig=.012,ph=i*.5)
    fan(1.20,1.02,.02,6,.60,.42,.10,.25,-.95,p,g,.5,.35,-.45)
    arcs([(.92,-1.52,-.10,1.75,.30,-1.05,1.05,'sharp'),(.98,-1.30,.0,1.45,.22,-.95,1.0,'sharp')],g,org)
    fan(.30,1.10,.20,6,1.15,.62,.115,-1.15,-1.95,g,p,.42,.06,-.24,wig=.05)       # spread wing behind the bird
    arcs([(1.33,-.60,.12,.95,.20,.02,.15,'leaf')],s,st,wig=0); gems([(1.36,-.12,.36,.125)],gemm('o4',(1,.25,.04)),g)
    for f in(1,-1):
        for i in range(5): sb(.38,.10,g,w,(1.02+.10*i,.98-.17*i,.22),-.5-.3*i+(.9 if i%2 else 0),.3,f,shape='leaf',wig=0)
    for row,(n,L,z,a0,a1,m) in enumerate(((11,1.35,.26,-.45,-2.25,g),(8,.95,.40,-.55,-2.0,p))):
        for f in(1,-1):
            for i in range(n):
                t=i/(n-1); o=blade(L*(1-.42*abs(t-.3)),.135,m,(.58+.10*math.sin(t*3),-1.10-.46*t,z-.012*i),a0+(a1-a0)*t,.42,flip=f,h=.09,inlay=(d if row==0 else mat('sal',(1,.45,.18),.85,.22,.05))); o['wig']=.06;o['ph']=t*1.5+row
    arcs([(.18,-1.72,.25,.70,.15,-2.55,.2,'leaf')],g,org,wig=0)
    plateset(E3('pl4',(.42,.10,.02),.03),g,g,gm('pur'),wing=False)
def svip5():
    g,d,p=gleaf(); red=E3('red',(.85,.012,.02),.28); s=metal('silver'); st=metal('steel')
    body(g,d,M('r5',(1,.12,.04),.2,.5)); ring(1.30,.09,d,-.04)
    fan(.92,.98,-.10,9,.95,.80,.145,-.30,-.62,g,p,.62,.62,-.35,wig=.04); fan(.98,.95,.04,6,.62,.55,.11,-.35,-.7,p,mat('hon4',(1,.62,.20),.9,.2,.04,None,1),.6,.5,-.35)
    arcs([(1.42,.20,-.06,1.55,.36,-.22,.25,'sharp'),(1.28,.10,.08,1.12,.26,-.10,.35,'sharp')],g,red)
    arcs([(1.55,-.95,-.20,1.30,.24,-.62,.55,'sharp'),(1.50,-1.25,-.24,1.20,.22,-.95,.6,'sharp'),(1.30,-1.55,-.26,1.10,.20,-1.35,.4,'sharp')],s,st,wig=.03)
    arcs([(1.22,-1.35,.10,1.50,.27,-.95,1.25,'sharp'),(1.30,-.95,.16,1.05,.20,-.85,1.35,'horn')],g,mat('honey',(1,.50,.08),.9,.18,.05,None,1))
    arcs([(1.62,-.80,.05,.80,.16,-.50,.6,'flame'),(1.55,-1.15,.0,.75,.15,-1.0,.6,'flame')],g,red,wig=.04)
    arcs([(.10,.72,-.02,1.62,.24,-1.42,1.95,'horn'),(.15,.72,.08,1.22,.15,-1.30,1.75,'horn')],g,p,wig=.012)        # crescent horns round the head
    arcs([(.55,-1.12,.30,.80,.16,-.62,.5,'leaf'),(.60,-1.20,.26,.85,.16,-1.05,.5,'leaf'),(.60,-1.32,.22,.78,.14,-1.45,.4,'leaf')],p,g,wig=.02)
    arcs([(.22,-1.65,.22,.62,.17,-2.75,.1,'leaf'),(.42,-1.62,.18,.52,.14,-2.4,.1,'leaf')],g,red,wig=0)
    plateset(red,g,g,gm('pur'),wing=False)
def svip6():
    g,d,p=gleaf(); pur=ramp_mat('p6',((.10,.0,.42),(.42,.05,.95),(.80,.45,1)),emit=.16); lil=M('lil',(.86,.80,1),.14); hon=mat('honey',(1,.50,.08),.9,.18,.05,None,1); bl=E3('b6',(.03,.35,1),.3)
    body(g,lil,glow('v6',(.6,.25,1),1.2)); ring(1.32,.08,M('dp',(.32,.12,.62),.2),-.04)
    arcs([(1.22,.55,-.30,1.55,.36,-.52,-.12,'sharp'),(1.45,.15,-.26,1.50,.32,-.30,.05,'sharp'),(1.55,-.40,-.22,1.40,.30,-.40,.30,'sharp'),(1.50,-.90,-.26,1.20,.28,-.75,.45,'sharp'),(1.20,-1.38,-.24,1.20,.26,-1.20,.35,'sharp')],lil,pur,wig=.02)
    arcs([(.75,1.05,-.16,1.32,.26,-1.02,.12,'spear'),(1.55,.75,-.38,1.05,.26,-.30,0,'spear')],g,p,wig=.01)      # corner plates
    arcs([(1.62,-.05,.06,1.42,.24,.02,.62,'sharp'),(1.45,-.15,.14,.95,.17,-.10,.55,'sharp')],g,hon)
    leaves(-8,-58,7,1.24,.52,.17,g,hon,.16)
    arcs([(.95,-1.25,.06,1.15,.20,-1.15,.55,'sharp'),(.90,-1.45,.02,1.15,.20,-1.55,.35,'sharp')],g,p); 
    for f in(1,-1):
        for i,(x,y,L,r) in enumerate(((.62,-1.12,.80,-.95),(.70,-1.22,.70,-1.25),(.50,-1.02,.55,-.65))): o=crystal((x,y,.40-.03*i),L,.10,bl if i%2==0 else pur,r,f); o['wig']=.03; o['ph']=i
        for (x,y,r) in((1.35,-1.78,.34),(.80,-1.90,.24)):
            for q in range(5): blade(r,r*.42,lil,(x,y,-.10),q*2*math.pi/5+.3,0,shape='leaf',flip=f,inlay=pur)
    gems([(1.38,.62,.42,.085),(1.47,.36,.42,.065)],gm('pur'),g); 
    each(lambda f:gem((1.50*f,-.02,.50),.235,.195,ramp_mat('dia6',((.01,.20,1),(.08,.60,1),(.75,.96,1)),emit=.35),lil,k=8))
    arcs([(.30,1.08,.10,1.35,.19,-1.32,.35,'horn'),(.30,1.28,.06,1.10,.17,-1.0,-.35,'leaf')],g,E3('r6',(.70,.05,.06)),wig=.02)
    arcs([(.25,-1.72,.22,.66,.15,-2.35,.25,'leaf')],p,g,wig=.02)
    plateset(E3('pl6',(.42,.05,.22),.05),g,g,gm('blue'),wing=False)
def svip1():
    s=metal('silver'); b=ramp_mat('b1',((.0,.05,.42),(.02,.28,.92),(.35,.75,1)),emit=.12); g,d,p=gleaf(); ice=M('ice1',(.62,.80,1),.14)
    body(s,metal('steel'),glow('l1',(.25,.6,1),1.2)); ring(1.30,.06,g,-.02)
    fan(1.24,.50,-.10,10,1.05,.62,.155,-.18,-1.55,s,b,.45,.05,-1.05,wig=.05); fan(1.22,.42,.06,7,.68,.45,.12,-.25,-1.5,ice,s,.5,.05,-.95)
    arcs([(1.05,-1.35,.06,1.45,.23,-1.02,1.15,'sharp'),(1.08,-1.12,.14,1.0,.16,-.85,1.1,'sharp')],g,p)
    arcs([(.35,1.12,.05,1.15,.17,-1.35,.65,'horn'),(.62,1.0,.0,.85,.14,-.85,.5,'horn')],g,s,wig=.02)
    gems([(1.22,.02,.36,.11)],gm('blue'),g); leaves(-15,-55,5,1.16,.42,.13,s,b,.18)
    plateset(E3('pl1',(.02,.09,.42),.04),s,g,gm('blue'),s)
def svip2():
    g,d,p=gleaf(); em=ramp_mat('g2',((.0,.13,.07),(.01,.50,.24),(.30,.95,.55)),emit=.12); s=metal('silver'); mint=M('mint',(.62,1,.80),.15)
    body(g,d,glow('l2',(.15,1,.5),1.0)); ring(1.30,.08,M('dg2',(.03,.30,.16),.2),-.04)
    arcs([(1.30,.38,-.22,1.42,.30,-.52,.30,'sharp'),(1.45,-.05,-.18,1.32,.28,-.55,.5,'sharp'),(1.42,-.55,-.20,1.20,.26,-.80,.6,'sharp'),(1.22,-1.05,-.22,1.15,.24,-1.10,.6,'sharp')],g,em,wig=.022)
    fan(1.18,.40,.02,8,.72,.50,.12,-.15,-1.6,p,mint,.5,.06,-1.1)
    arcs([(.32,1.12,.08,1.35,.20,-1.25,.85,'horn'),(.40,1.02,.16,.90,.13,-1.45,.8,'horn')],g,em,wig=.018)
    for f in(1,-1):
        for i in range(6): a=math.radians(100+i*13); o=crystal((1.22*math.sin(a),1.22*math.cos(a),.05),.55+.1*(i%2),.11,em if i%2 else mint,-a,f); o['wig']=.02;o['ph']=i
    gems([(1.24,.52,.36,.09),(1.30,.0,.36,.12)],gm('green'),g); plateset(E3('pl2',(.0,.20,.10),.04),g,g,gm('green'),mint)
def svip3():
    g,d,p=gleaf(); ro=ramp_mat('r3',((.35,.0,.05),(.90,.03,.12),(1,.35,.35)),emit=.14); k=obs(); rg=M('rg',(1,.52,.36),.16)
    body(rg,d,glow('l3',(1,.25,.2),1.1)); ring(1.30,.08,k,-.04)
    arcs([(1.22,.62,-.24,1.40,.30,-.55,.15,'sharp'),(1.48,.15,-.20,1.35,.27,-.42,.45,'sharp'),(1.48,-.40,-.22,1.22,.25,-.72,.6,'sharp')],g,k,wig=.02)
    fan(1.16,.62,-.02,9,.85,.62,.14,-.10,-1.75,rg,ro,.5,.10,-1.45,wig=.05)
    arcs([(1.50,.05,.10,1.25,.21,-.05,.60,'sharp')],g,ro); arcs([(1.08,-1.40,.12,1.45,.23,-1.0,1.15,'horn'),(1.05,-1.55,.06,1.10,.18,-1.45,.7,'horn')],g,p)
    arcs([(.30,1.05,.02,1.42,.20,-1.28,1.05,'horn'),(.45,1.0,.12,.95,.13,-1.55,.95,'horn')],g,ro,wig=.015)
    gems([(1.34,.02,.40,.125),(1.33,.36,.36,.07)],gm('red'),g,4,.78); leaves(-20,-56,5,1.18,.44,.14,g,k,.18)
    plateset(E3('pl3',(.40,.0,.05),.05),rg,g,gm('red'),ro)
# ------------------------------------------------ VIP : same quality, lighter outline
def vbody(rim,rim2,face,line,gemc,plate_c,fans,horn=True,lower=True,pf=None):
    body(rim,rim2,glow('v'+line[0],line[1],1.0)); 
    for a in fans: fan(*a)
    if horn: arcs([(.34,1.10,.05,1.05,.15,-1.30,.75,'horn')],rim,face,wig=.02)
    if lower: arcs([(1.02,-1.30,.08,1.20,.19,-1.0,1.05,'sharp')],rim,face)
    gems([(1.20,-.02,.34,.095)],gm(gemc),rim); plateset(plate_c,rim,rim,gm(gemc),pf or face,.70)
def vip1():
    b,db=metal('bronze'),metal('dbronze'); c=M('cu',(1,.70,.48),.18)
    vbody(b,db,c,('1',(1,.5,.25)),'amber',E3('v1',(.20,.06,.02),.03),[(1.14,.30,-.05,6,.70,.50,.14,-.35,-1.55,b,c,.5,.05,-.75)])
def vip2():
    s,st=metal('silver'),metal('steel'); w=pearl()
    vbody(s,st,w,('2',(.6,.8,1)),'cyan',E3('v2',(.06,.09,.16),.03),[(1.15,.42,-.05,7,.82,.52,.14,-.25,-1.55,s,w,.5,.05,-.85)])
def vip3():
    g,d,p=gleaf(); em=ramp_mat('ge3',((.0,.13,.07),(.01,.50,.24),(.30,.95,.55)),emit=.12)
    vbody(g,d,em,('3',(.2,1,.5)),'green',E3('v3',(.0,.16,.08),.04),[(1.15,.45,-.05,7,.80,.50,.14,-.25,-1.6,g,em,.45,.05,-.95)],lower=False); leaves(20,-55,9,1.20,.40,.12,p,em,.12)
def vip4():
    s=M('ls',(.90,.82,1),.14); pu=ramp_mat('pu4',((.12,.01,.45),(.45,.10,.95),(.85,.55,1)),emit=.14)
    vbody(s,M('dp4',(.30,.14,.60),.2),pu,('4',(.7,.35,1)),'pur',E3('v4',(.12,.02,.30),.05),[],lower=True)
    for f in(1,-1):
        for i in range(11): a=math.radians(38+i*10); o=crystal((1.18*math.sin(a),1.18*math.cos(a),-.10-.02*(i%2)),.55+.22*((i*3)%4)/3,.115,(pu,s,pu)[i%3],-a+.12*math.sin(i*5),f); o['wig']=.025;o['ph']=i*.7
def vip5():
    rg=M('rg5',(1,.60,.52),.15); pk=ramp_mat('pk5',((.45,.01,.16),(.95,.12,.42),(1,.60,.75)),emit=.13); w=pearl()
    vbody(rg,metal('drose'),pk,('5',(1,.4,.7)),'pink',E3('v5',(.32,.02,.13),.05),[(1.16,.55,-.08,8,.85,.60,.145,-.15,-1.65,rg,pk,.5,.05,-1.15),(1.16,.40,.05,5,.50,.40,.10,-.30,-1.5,w,rg,.5,.05,-.85)])
def vip6():
    s,st=metal('silver'),metal('steel'); ic=ramp_mat('ic6',((.02,.22,.65),(.18,.60,1),(.80,.96,1)),emit=.13)
    vbody(s,st,ic,('6',(.4,.8,1)),'cyan',E3('v6',(.02,.12,.28),.05),[(1.22,.30,-.02,6,.62,.45,.12,-.35,-1.6,s,pearl(),.5,.05,-.85)])
    for f in(1,-1):
        for i in range(12): a=math.radians(34+i*9.5); o=crystal((1.20*math.sin(a),1.20*math.cos(a),-.22-.02*(i%2)),.72+.30*((i*3)%4)/3,.12,(ic,s,ic)[i%3],-a+.10*math.sin(i*5),f); o['wig']=.02;o['ph']=i*.7
def vip7():
    g,d,p=gleaf(); bl=ramp_mat('bl7',((.0,.04,.38),(.02,.25,.92),(.25,.72,1)),emit=.14)
    vbody(g,d,bl,('7',(.2,.6,1)),'blue',E3('v7',(.0,.05,.26),.05),[(1.20,.62,-.12,9,1.0,.62,.155,-.15,-1.65,g,bl,.45,.05,-1.25),(1.18,.45,.05,6,.60,.42,.115,-.30,-1.55,p,g,.5,.05,-.95)])
    arcs([(1.48,.02,.10,1.10,.18,-.05,.60,'sharp')],g,bl)
def vip8():
    g,d,p=gleaf(); k=obs(); r=ramp_mat('r8',((.30,.0,.02),(.85,.03,.03),(1,.40,.10)),emit=.16)
    vbody(g,d,r,('8',(1,.3,.1)),'red',E3('v8',(.22,.0,.02),.05),[(1.18,.50,-.02,7,.66,.48,.125,-.2,-1.6,g,r,.5,.05,-1.0)])
    arcs([(1.25,.50,-.24,1.30,.27,-.55,.30,'sharp'),(1.42,.05,-.22,1.22,.25,-.60,.5,'sharp'),(1.36,-.50,-.24,1.12,.23,-.90,.6,'sharp')],g,k,wig=.02)

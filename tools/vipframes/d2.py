from lib import *
import designs as D
from designs import en,gm,G,DG,dark,crown,star
def pearl(): return mat('pearl',(.70,.62,.55),.55,.2,.03,(1,.9,.75),1)
def obs(): return mat('obs',(.05,.045,.07),.9,.16,0,None,1)
def ramp_mat(name,cols,axis='Y',scale=1,off=0,metal=.55,rough=.1,emit=.35,noise=0):
    if name in MAT: return MAT[name]
    m=mat(name,(1,1,1),metal,rough); nt=m.node_tree; p=nt.nodes['Principled BSDF']
    tc=nt.nodes.new('ShaderNodeTexCoord'); sp=nt.nodes.new('ShaderNodeSeparateXYZ'); r=nt.nodes.new('ShaderNodeValToRGB'); mt=nt.nodes.new('ShaderNodeMath'); mt.operation='MULTIPLY_ADD'; mt.inputs[1].default_value=scale; mt.inputs[2].default_value=off
    nt.links.new(tc.outputs['Generated'],sp.inputs[0]); nt.links.new(sp.outputs[axis],mt.inputs[0])
    if noise:
        n=nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=noise; nt.links.new(tc.outputs['Generated'],n.inputs['Vector']); nt.links.new(n.outputs[0],mt.inputs[0])
    nt.links.new(mt.outputs[0],r.inputs[0]); e=r.color_ramp.elements
    while len(e)<len(cols): e.new(.5)
    for i,c in enumerate(cols): e[i].position=i/(len(cols)-1); e[i].color=(*c,1)
    nt.links.new(r.outputs[0],p.inputs['Base Color']); nt.links.new(r.outputs[0],p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value=emit; p.inputs['Coat Weight'].default_value=.6
    return m
def sb(L,W,rim,face,loc,rot,bend=.3,flip=1,shape='sharp',wig=.03,ph=0,h=None,double=None):
    """wide smooth plate with a bright metal edge"""
    o=blade(L,W,rim,loc,rot,bend,h=(h or W*.32),shape=shape,flip=flip,n=22); o['wig']=wig; o['ph']=ph
    if face: 
        q=blade(L*.84,W*.68,face,(0,0,W*.20),rot,bend,h=(h or W*.42),kind='flat',shape=shape,parent=o,n=22,flip=1)
        if flip<0: q.scale[0]=-1
    return o
def strip(P,w,m,z=0,flip=1,th=.03):
    """ribbon: P = list of (x,y,z) centre line, w = half height"""
    from scipy.interpolate import CubicSpline
    P=np.array(P,float); t=np.linspace(0,1,len(P)); S=CubicSpline(t,P)(np.linspace(0,1,40)); V=[];F=[]
    for p in S: V+=[(p[0]*flip,p[1]-w,p[2]+z),(p[0]*flip,p[1]-w*.86,p[2]+z+.03),(p[0]*flip,p[1]+w*.86,p[2]+z+.03),(p[0]*flip,p[1]+w,p[2]+z)]
    for i in range(39):
        for j in range(3): F.append((i*4+j,i*4+4+j,i*4+5+j,i*4+1+j))
    return obj(V,F,m,True)
def bigshield(face,rim,y=-1.42,w=.78,h=.255,z=.75):
    P=[(-w,.02),(-w*.72,h),(w*.72,h),(w,.02),(w*.62,-h*.86),(0,-h*1.75),(-w*.62,-h*.86)]
    plate([(x*1.17,yy*1.26) for x,yy in P],metal('dgold'),z-.10,.05,.05,loc=(0,y,0))
    plate([(x*1.08,yy*1.13) for x,yy in P],rim,z-.02,.05,.05,loc=(0,y,0))
    plate([(x*.95,yy*.93) for x,yy in P],face,z+.08,.03,.02,loc=(0,y,0))
def bigcrown(y,s,rim,g1,z=.62):
    r=empty((0,y,z)); r.scale=(s,)*3
    for x,l,w,a in((0,.80,.17,0),(.30,.52,.14,-.32),(.60,.44,.12,-.62)):
        for f in((1,) if x==0 else (1,-1)): blade(l*1.12,w*1.75,rim,(x*.95,-.10+.12*x,.1-.1*x),a,.30 if x else 0,shape='spear',h=.13,flip=f,parent=r,inlay=metal('pale') if x==0 else None)
    V=[(-.72,.10,0),(-.66,-.06,.08),(-.60,-.16,0),(0,.02,.12),(0,-.12,.2),(0,-.26,.12),(.72,.10,0),(.66,-.06,.08),(.60,-.16,0)]
    obj(V,[(0,1,4,3)[::-1],(1,2,5,4)[::-1],(3,4,7,6)[::-1],(4,5,8,7)[::-1]],rim,False,parent=r)
    gem((0,-.10,.22),.10,.13,g1,rim,parent=r,pointed=True)
    return r
def orb(x,y,m,flip,s=.37):
    hot=glow('hot',(1,.80,.45),2.2); org=mat('orbo',(1,.33,.05),.6,.2,.75,(1,.3,.04),1)
    ball((x*flip,y,.10),s*.93,org,sc=(1,1,.25))
    a=np.linspace(0,1.75*2*math.pi,80); r=s*(1-.74*a/a.max()); w=s*.17*(1-.45*a/a.max())
    sp=np.stack([r*np.cos(a-1.9),r*np.sin(a-1.9),.10+0*a],1); V,F=blade_mesh(sp,w,w,'round',flip); obj(V,F,mat('pearl3',(.75,.50,.25),.85,.22,.03),True,(x*flip,y,.12))
    sp=np.stack([(r+s*.12)*np.cos(a-1.9),(r+s*.12)*np.sin(a-1.9),.13+0*a],1); V,F=blade_mesh(sp,w*.22,w*.4,'round',flip); obj(V,F,metal('gold'),True,(x*flip,y,.12))
    blade(.66,.085,mat('pearl2',(.62,.42,.22),.8,.2,.03),(x-.12,y-.30,.20),math.pi+.25,-1.5,kind='round',shape='horn',flip=flip); blade(.50,.055,org,(x-.16,y-.30,.27),math.pi+.25,-1.5,kind='round',shape='horn',flip=flip)
    b=ball((x*flip,y,.34),.115*s/.36,hot); b['pul']=1.0
def svip7():
    g,d,p,s,k=G(),DG(),pearl(),metal('silver'),obs()
    ring(1.05,.075,mat('fire',(1,.35,.05),.7,.2,.9,(1,.28,.03),1),.10); ring(1.16,.06,d,.02)
    for f in(1,-1):
        # steel and black back plates that square off the outline
        for i,(x,y,L,W,r,b) in enumerate(((1.42,.55,1.45,.27,-.42,.25),(1.48,.10,1.30,.25,-.40,.55),(1.50,-.55,1.35,.24,-.62,.75),(1.35,-1.25,1.20,.24,-1.10,.9),(1.05,-1.55,1.05,.22,-1.55,.6))):
            sb(L,W,s,k,(x,y,-.45+.03*i),r,b,f,wig=.025,ph=i*.5)
        # (pearl feathers are added below, both sides at once)
        # golden scimitars on the shoulders
        sb(1.50,.27,g,mat('honey',(1,.50,.08),.9,.18,.05,None,1),(1.62,.32,.05),-.10,.75,f,shape='sharp',wig=.018)
        sb(.95,.16,metal('pale'),g,(1.26,.45,.20),-.02,-.75,f,shape='sharp',wig=.02)
        gem((1.40*f,1.02,.42),.085,.085,gm('pur'),g)
        # dark crested horns beside the lion
        sb(1.55,.25,g,k,(.30,1.14,.12),-1.62,1.05,f,shape='horn',wig=.012); sb(1.30,.17,g,mat('honey',(1,.5,.08)),(.30,1.46,.20),-1.62,1.15,f,shape='horn',wig=.016); sb(.85,.12,metal('pale'),mat('fire',(1,.35,.05)),(.45,1.02,.22),-1.95,1.0,f,shape='horn',wig=.02)
        sb(.70,.13,g,k,(.30,1.70,.05),-.72,-.6,f,shape='horn',wig=.02)
        # black links at the photo's lower sides
        for i,(a) in enumerate((-14,-30,-46)): A=math.radians(a); sb(.50,.17,g,k,(1.22*math.cos(A),1.22*math.sin(A)-.10,.16+.02*i),A-.25,.4,f,shape='leaf',wig=0)
        orb(1.56,.22,p,f)
        # big golden fangs that carry the name plate
        sb(1.10,.24,g,metal('pale'),(.66,-1.42,.40),-.92,.95,f,shape='horn',wig=.012); sb(.85,.17,g,mat('honey',(1,.5,.08)),(.55,-1.22,.48),-.62,.8,f,shape='horn',wig=.015)
        for i,(L,r) in enumerate(((.95,-1.75),(.85,-2.0),(.66,-2.3))): sb(L,.12,metal('pale'),g,(.62,-1.58,.30-.05*i),r,.35,f,shape='flame',wig=.03,ph=i)
        sb(.62,.15,s,k,(.20,-1.72,.25),-2.65,.2,f,shape='leaf',wig=0)
    D.upw(1.22,-74,22,13,1.02,.155,g,p,(66,38),.55,-.24,.05); D.upw(1.18,-66,4,8,.62,.12,metal('pale'),mat('honey',(1,.5,.08)),(40,30),.6,-.06,.05)
    bigcrown(-.98,.78,g,gemm('dia',(.85,.9,1)))
    bigshield(mat('nite',(.004,.003,.006),.0,.45,.0,None,.25),g)
def svip8():
    g,d,s=G(),DG(),metal('silver'); cop=mat('cop',(1,.47,.14),1,.17)
    holo=ramp_mat('holo',((.75,.10,.38),(.10,.06,.75),(.02,.45,.80),(.80,.50,.22),(.50,.06,.70),(.03,.30,.90)),noise=2.2,scale=2.4,off=-.7,emit=.10,rough=.14)
    C=[ramp_mat('c1',((.01,.05,.50),(.02,.28,.95),(.30,.75,1)),emit=.12),ramp_mat('c2',((.12,.01,.45),(.38,.06,.90),(.85,.35,.85)),emit=.12),ramp_mat('c3',((.0,.16,.45),(.03,.55,.80),(.55,.35,.95)),emit=.12),ramp_mat('c4',((.03,.02,.35),(.18,.08,.85),(.08,.60,.95)),emit=.12)]
    rain=ramp_mat('rain',((.0,.60,.45),(.03,.25,.95),(.65,.03,.75),(1,.10,.18),(1,.50,.08)),emit=.22)
    ring(1.17,.17,holo,.02,squash=.35); ring(1.03,.045,cop,.14); ring(1.36,.05,cop,.05); ring(1.27,.025,metal('pale'),.12)
    for f in(1,-1):
        # golden spear corners
        for (L,W,r,b,x,y) in((1.02,.20,-.80,0,1.32,1.18),(.72,.13,-.12,-.35,1.58,1.18),(.72,.13,-1.48,.35,1.40,1.42)): sb(L*1.12,W*1.15,cop,g,(x,y,-.05),r,b,f,shape='spear',wig=.01)
        sb(1.35,.13,cop,None,(1.66,.40,-.10),-.06,-.22,f,shape='spear',wig=0)
        # crystal hedge along the outline
        rr=np.random.default_rng(8)
        for i in range(15):
            a=math.radians(14+i*7.2); R0=1.22; o=crystal((R0*math.sin(a),R0*math.cos(a)+.05,-.32-.02*(i%3)),rr.uniform(.62,1.0),rr.uniform(.10,.17),C[i%4],-a+rr.uniform(-.28,.28),f); o['wig']=.02;o['ph']=i
        for i,(x,y,L,r) in enumerate(((1.50,.75,.72,-.85),(1.56,.50,.68,-1.05),(1.58,.25,.62,-1.25),(1.50,-.95,.72,-1.35),(1.25,-1.45,.85,-1.75),(.95,-1.62,.70,-2.1),(.55,-1.75,.52,-2.6))): o=crystal((x,y,-.14),L,.13,C[(i+1)%4],r,f); o['wig']=.02;o['ph']=i
        # small crystal wings beside the dragon
        for i in range(8):
            t=i/7; o=blade(1.05-.62*t,.085,metal('silver'),(.62+.03*i,1.52-.035*i,.10-.012*i),-1.05-.62*t,.30,flip=f,inlay=C[i%3]); o['wig']=.07; o['ph']=t*1.5
        # ribbon
        strip([(.30,1.02,.35),(.62,.98,.52),(.92,1.06,.42),(1.12,1.00,.22),(.95,.92,.12),(1.18,.80,.10),(1.52,.86,.16),(1.78,.74,.10)],.145,cop,.05,f)
        # shoulder armour with gems
        for i,(x,y,L,W,r,b) in enumerate(((1.28,-.62,1.35,.23,-.52,.95),(1.30,-.82,1.15,.21,-.80,1.05),(1.30,-1.02,.95,.18,-1.05,1.1))): sb(L,W,cop,g,(x,y,.16+.05*i),r,b,f,shape='flame',wig=.02,ph=i)
        gem((1.52*f,-.05,.55),.10,.10,gm('cyan'),g,rot=.78,k=4); gem((1.62*f,-.33,.55),.085,.085,gm('pur'),g,rot=.78,k=4)
        # armoured pillars: chunky faceted plates and a sword blade pointing down
        for i,(y,w) in enumerate(((-.78,.30),(-1.00,.34),(-1.22,.31),(-1.42,.25))):
            for q in(-1,1): blade(w*1.5,.135,g if i%2 else cop,(1.70+q*.02,y,.34+.05*i),-1.25*q-.1,.5*q,shape='leaf',h=.13,flip=f)
            gem((1.70*f,y+.03,.56+.05*i),.075,.095,C[i%4],g,pointed=True)
        blade(.72,.15,cop,(1.70,-1.45,.42),math.pi,0,shape='leaf',h=.13,flip=f,inlay=C[2]); ball((1.70*f,-2.13,.42),.075,g)
        for i in range(3): blade(.42,.07,metal('pale'),(1.82,-.80-.16*i,.30),-1.0-.2*i,.4,shape='horn',flip=f,h=.07)
        # golden wings that carry the name plate
        for row,(n,L,z,a0,a1) in enumerate(((9,1.02,.22,-.72,-2.35),(7,.70,.36,-.80,-2.2))):
            for i in range(n):
                t=i/(n-1); o=blade(L*(1-.35*abs(t-.4)),.125,cop if row==0 else g,(.60+.10*math.sin(t*3),-1.12-.42*t,z-.012*i),a0+(a1-a0)*t,.45,flip=f,h=.09,inlay=metal('pale') if row else g); o['wig']=.05;o['ph']=t*1.4+row
        o=crystal((1.04,-.98,.30),.98,.115,rain,-.03,f,tilt=0); o['wig']=.006
        blade(.30,.14,g,(1.04,-1.02,.44),0,0,shape='leaf',flip=f,h=.12)
        for i,(r,L) in enumerate(((-.35,.62),(-.75,.60),(-1.1,.5))): o=crystal((.12+.1*i,-1.08,.42-.03*i),L,.085,C[i],r,f); o['wig']=.03;o['ph']=i
    r=empty((0,-.98,.80)); gem((0,0,0),.21,.16,ramp_mat('dia',((.1,.35,1),(.3,.9,1),(1,.7,.95)),emit=.45),g,k=8,parent=r); r['bob']=1.0; r['y0']=-.98
    crown((0,-.80,.72),.30,g,gm('pink'),en('blue'))
    bigshield(ramp_mat('cosmos',((.004,.002,.05),(.015,.006,.16),(.07,.012,.20),(.008,.006,.10)),noise=3.0,scale=2,off=-.5,emit=.05,metal=.4,rough=.25),cop)

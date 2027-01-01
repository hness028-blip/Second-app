# The richer bottom bar: frames (fr_A, fr_B, fr_C) and five detailed icons in three materials (A_home ... C_me).
# python bar3d.py OUT_DIR name [name ...]
import os,sys
H_=os.path.dirname(os.path.abspath(__file__)); _b=sys.argv; sys.argv=[_b[0],_b[1]]
exec(open(os.path.join(H_,'jewels3d.py')).read().rsplit("for n in _a[2:]",1)[0]); sys.argv=_b
_reset=reset
def reset(w,h,samples=64,cool=True,dim=1.0):
    s=_reset(w,h,samples); im=bpy.data.images['env']
    if cool:
        e=np.empty(512*256*4,np.float32); im.pixels.foreach_get(e); e=e.reshape(-1,4); g=e[:,:3].mean(1); g=np.where(g<1,g**1.5*dim,g)
        e[:,0]=g*.97; e[:,1]=g*.99; e[:,2]=g*1.04; im.pixels.foreach_set(e.ravel()); im.update()
    return s
def glit(col,scale=34,amt=.30,rough=.24,metal=.75):
    """enamel full of fine glitter"""
    m=mat(col,metal,rough,coat=1); nt=m.node_tree; b=nt.nodes['Principled BSDF']; N=nt.nodes.new
    tc=N('ShaderNodeTexCoord'); v=N('ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=scale; nt.links.new(tc.outputs['Object'],v.inputs['Vector'])
    s=N('ShaderNodeVectorMath'); s.operation='SUBTRACT'; s.inputs[1].default_value=(.5,.5,.5); nt.links.new(v.outputs['Color'],s.inputs[0])
    k=N('ShaderNodeVectorMath'); k.operation='SCALE'; k.inputs['Scale'].default_value=amt; nt.links.new(s.outputs[0],k.inputs[0])
    g=N('ShaderNodeNewGeometry'); a=N('ShaderNodeVectorMath'); nt.links.new(k.outputs[0],a.inputs[0]); nt.links.new(g.outputs['Normal'],a.inputs[1])
    n=N('ShaderNodeVectorMath'); n.operation='NORMALIZE'; nt.links.new(a.outputs[0],n.inputs[0]); nt.links.new(n.outputs[0],b.inputs['Normal']); return m
def box(x,y,z,sx,sy,sz,m,bev=.05,rz=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z),rotation=(0,0,rz)); o=bpy.context.object; o.scale=(sx,sy,sz)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); d=o.modifiers.new('b','BEVEL'); d.width=bev; d.segments=5; return add(o,m)
def blob(L,m,vox=.035,smooth=6):
    """melt balls (x,y,z,rx,ry,rz[,rot]) and make one soft body"""
    obs=[]
    for q in L:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=18,radius=1,location=q[:3],rotation=(0,0,q[6] if len(q)>6 else 0)); o=bpy.context.object; o.scale=q[3:6]; obs.append(o)
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active=obs[0]
    if len(obs)>1: bpy.ops.object.join()
    o=bpy.context.object; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    r=o.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=vox; r.use_smooth_shade=True
    k=o.modifiers.new('s','SMOOTH'); k.factor=.5; k.iterations=smooth; return add(o,m)
def sheet(fn,nu,nv,m,thick=.05):
    V=[fn(i/nu,j/nv) for i in range(nu+1) for j in range(nv+1)]; q=nv+1
    F=[(i*q+j,(i+1)*q+j,(i+1)*q+j+1,i*q+j+1) for i in range(nu) for j in range(nv)]
    me=bpy.data.meshes.new('q'); me.from_pydata(V,[],F); o=bpy.data.objects.new('q',me); bpy.context.collection.objects.link(o); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    d=o.modifiers.new('t','SOLIDIFY'); d.thickness=thick; d.offset=0; return add(o,m)
def bow(x,y,z,s,m,knot):
    for sx in (-1,1):
        blob([(x+sx*(.16+.085*i)*s,y+(.03+.035*i)*s,z+.02*s,(.10+.02*i)*s,(.07+.033*i)*s,(.08+.018*i)*s,sx*.25) for i in range(6)],m,.02,4)
        pl([(x+sx*a*s,y+b*s) for a,b in ((.02,-.05),(.16,-.02),(.50,-.72),(.33,-.66),(.24,-.80))],m,z-.06*s,.03*s,.035*s)
    sph(x,y,z+.08*s,.15*s,knot,1,1.1,.9)
def twist(path,wid,tw,m,thick=.05,n=90):
    """a band that turns over itself along a path"""
    def f(u,v):
        p=path(u); q=path(min(1,u+.004)); r=path(max(0,u-.004)); dx,dy=q[0]-r[0],q[1]-r[1]; l=math.hypot(dx,dy) or 1; a=tw(u); w=wid(u)*(v-.5)
        return (p[0]-dy/l*w*math.cos(a),p[1]+dx/l*w*math.cos(a),p[2]+w*math.sin(a)+.10*wid(u)*math.cos(2*PI*(v-.5)))
    return sheet(f,n,8,m,thick)
SIL=lambda:mat('EEF1F7',1,.10); GLD=lambda:mat('FFC65A',1,.14); PRL=lambda:mat('FFF9F2',.12,.16,coat=1)
def pal(k):
    """body, second body, trim, accent, snow, gem"""
    if k=='A': return dict(b=sat('EE2347','93062A',.2),b2=PRL(),t=SIL(),a=sat('F0264A','A00A2E',.18),sn=mat('FFFFFF',0,.3,coat=.4),g='FFFFFF',dk=mat('4A0616',.3,.15,coat=1))
    if k=='B': return dict(b=glit('E3E7EF',12,.5,.16,1),b2=SIL(),t=GLD(),a=glit('E0143E'),sn=mat('FFFFFF',0,.3,coat=.4),g='FF1838',dk=mat('20242E',.5,.12,coat=1))
    return dict(b=PRL(),b2=PRL(),t=GLD(),a=glit('E0143E'),sn=mat('FFFFFF',0,.3,coat=.4),g='0FB46A',dk=mat('0B6A45',.5,.12,coat=1))
def ic_home(c):
    box(0,-.42,0,1.56,1.20,1.1,c['b'],.07)
    for sg in (1,): pl([(-.78,.10),(.78,.10),(0,.86)],c['b'],0,.50,.05)
    box(0,-1.07,.02,1.90,.20,1.42,c['t'],.07); box(0,-1.20,.02,2.10,.14,1.60,c['sn'],.06)
    a=math.atan2(.86,1.06)
    for sx in (-1,1):
        box(sx*.56,.60,.05,1.56,.13,1.52,c['t'],.05,-sx*a)
        L=[(sx*(.02+1.16*q/14),1.17-.90*q/14,-.58+r*.145,.21,.13,.15) for q in range(15) for r in range(10)]
        L+=[(sx*(1.17+.01*(j%2)),.12-.06*((j*7)%4)/2,-.62+j*.21,.10,.20,.10) for j in range(8)]+[(sx*(.10+1.02*i/8),1.02-.90*i/8-.05*((i*5)%3),.84,.095,.19,.085) for i in range(9)]
        blob(L,c['sn'],.032,14)
    box(-.62,1.02,-.28,.34,.62,.34,c['b'],.04); blob([(-.62,1.36,-.28,.26,.13,.26),(-.72,1.33,-.1,.13,.12,.10)],c['sn'])
    w=mat('FFD87A',0,.3,emit=2.4)
    box(-.26,-.45,.56,.62,.66,.08,w,.03)
    for x in (-.60,-.26,.08): box(x,-.45,.62,.07,.74,.10,c['t'],.025)
    for y in (-.81,-.45,-.09): box(-.26,y,.62,.74,.07,.10,c['t'],.025)
    box(.81,-.42,.05,.06,.5,.5,w,.02); gem(0,.40,.56,.17,c['g'],c['t']); bow(.72,.10,.86,.66,c['a'],c['t'])
    return 16,-24,3.15,(0,.10)
def ic_live(c):
    P=rrect(2.6,1.9,.5,10); P=[(x,y-.12) for x,y in P]; pl(P,c['b'],0,.30,.12); tube(P,.085,c['t'],True,.34)
    Q=[(x-.20,y-.10) for x,y in rrect(1.72,1.34,.30,10)]; pl(Q,c['dk'],.36,.05,.05); tube(Q,.06,c['t'],True,.44)
    pl(rpoly([(-.56,-.62),(-.56,.42),(.34,-.10)],.16),c['sn'],.50,.05,.08)
    for y,k in ((.32,1),(-.06,1)): sph(.98,y,.42,.155,c['t'],1,1,.7); sph(.98,y,.52,.09,c['a'],1,1,.6)
    for i in range(3): box(.98,-.42-.14*i,.44,.32,.06,.06,c['t'],.02)
    for sx in (-1,1): tube([(sx*.06,.86,0),(sx*.58,1.48,0)],.055,c['t']); sph(sx*.60,1.52,0,.15,c['a'])
    blob([(-.9+.20*i,.95+.02*(i%2),.0+.18*j,.17,.12,.18) for i in range(6) for j in range(-1,3)]+[(-.8+.33*i,.80,.38,.10,.15+.05*(i%2),.08) for i in range(4)],c['sn'])
    for sx in (-1,1): tube([(sx*.8,-1.05,0),(sx*1.0,-1.36,0)],[.13,.09],c['t'])
    bow(.92,.92,.42,.58,c['a'],c['t']); return 12,-16,3.35,(0,.10)
def ic_games(c):
    L=[(sx*.78,-.12,0,.62,.60,.36) for sx in (-1,1)]+[(0,.02,0,.95,.50,.34)]+[(sx*(.98+.10*i),-.34-.17*i,0,.44-.03*i,.42,.32-.02*i) for i in range(4) for sx in (-1,1)]
    blob(L,c['b'],.035,8)
    P=[(0,-.30)]+arc(1.05,-.60,.58,175,345,16)+arc(.80,.02,.62,-18,85,12); P=P+[(-x,y) for x,y in P[::-1]]; 
    sph(-.78,.04,.30,.36,c['t'],1,1,.28); sph(.78,.04,.30,.36,c['t'],1,1,.28); 
    for w,h in ((.44,.15),(.15,.44)): box(-.78,.04,.44,w,h,.16,c['a'],.04)
    for x,y,k in ((0,.17,'FFC93C'),(0,-.17,'12B86C'),(.17,0,'E0143E'),(-.17,0,'FFFFFF')): sph(.78+x,.04+y,.43,.10,mat(k,.35,.08,emit=.15,coat=1),1,1,.7)
    for sx in (-1,1): sph(sx*.34,-.26,.32,.20,c['t'],1,1,.5); sph(sx*.34,-.26,.43,.145,c['dk'],1,1,.5)
    gem(0,.14,.33,.17,c['g'],c['t']); [box(sx*.25,.20,.36,.14,.05,.05,c['t'],.02) for sx in (-1,1)]
    for sx in (-1,1): tube([(sx*(1.10-.04*i*.5),.38-.02*i+.10*math.sin(PI*i/12),.02) for i in range(0,1)]+[(sx*(1.18-.62*i/12),.34+.16*math.sin(PI*(i/12)**.8),.05) for i in range(13)],.075,c['t'])
    # crown
    C=[(-.62,.58),(-.80,1.16),(-.40,.90),(0,1.36),(.40,.90),(.80,1.16),(.62,.58)]; pl(C,c['t'],.02,.10,.04); tube([(-.62,.60,.14),(.62,.60,.14)],.085,c['t'])
    for x,y,r in ((-.82,1.24,.10),(0,1.46,.12),(.82,1.24,.10),(-.40,.96,.06),(.40,.96,.06)): sph(x,y,.06,r,c['a'])
    gem(0,.90,.14,.14,c['g'],c['t']); [sph(x,.60,.22,.05,c['a']) for x in (-.4,-.2,0,.2,.4)]
    return 14,-12,3.35,(0,.08)
def ic_msg(c):
    P=arc(0,.12,1.30,-62,236,44); P=[(x,.12+(y-.12)*.80) for x,y in P]+[(-1.02,-1.28)]
    pl(P,c['b'],0,.26,.16); tube(P,.085,c['t'],True,.34)
    Q=[(x*.80,.12+(y-.12)*.78) for x,y in arc(0,.12,1.30,0,360,48)[:-1]]; Q=[(x,.12+(y-.12)*.80) for x,y in Q]; pl(Q,c['dk'],.36,.03,.05); tube(Q,.035,c['t'],True,.42)
    for x in (-.50,0,.50): sph(x,.12,.48,.19,PRL() if c['g']!='FF1838' else c['t'],1,1,.8)
    blob([(-.95+.19*i,.96-.28*abs((i-4)/4.5)**2*1.6-.02,.06+.16*j,.16,.11,.17) for i in range(7) for j in range(-1,3)]+[(-.80+.34*i,.74-.03*(i%2)+.10*(1-abs(i-2)/2),.42,.10,.15+.04*(i%2),.08) for i in range(4)],c['sn'])
    bow(.82,.86,.44,.74,c['a'],c['t']); return 12,-14,3.25,(0,.0)
def ic_me(c):
    C=lambda r:[(r*math.cos(2*PI*i/64),-.12+r*math.sin(2*PI*i/64)) for i in range(64)]
    pl(C(1.02),c['dk'],0,.10,.04); tube(C(1.06),.13,c['t'],True,.12); beads(C(1.06),.24,.05,c['a'],.26)
    pl([(.80*math.cos(a),-.98+.56*math.sin(a)) for a in [PI*q/24 for q in range(25)]],c['a'],.26,.12,.12)
    sph(0,-.42,.28,.17,c['b2'],1,1.2,.9); sph(0,.02,.34,.37,c['b2'],.92,1.05,.85); sph(0,-.66,.50,.07,c['t'])
    for sx in (-1,1):
        for i in range(7):
            a=-PI/2+.50+i*.27; x=1.34*math.cos(a)*sx; y=-.12+1.34*math.sin(a); d=a+PI/2; d=d if sx>0 else PI-d; leaf(x,y,d-.45*sx,.52,.14,c['t'] if i%2 else c['a'],.05)
    K=[(-.46,.86),(-.60,1.34),(-.28,1.10),(0,1.50),(.28,1.10),(.60,1.34),(.46,.86)]; pl(K,c['t'],.22,.10,.04); tube([(-.46,.88,.34),(.46,.88,.34)],.08,c['t'])
    for x,y in ((-.61,1.40),(0,1.58),(.61,1.40)): sph(x,y,.24,.085,c['a'])
    gem(0,1.12,.34,.13,c['g'],c['t']); bow(0,-1.30,.34,.52,c['a'],c['t']); return 10,-12,3.45,(0,.04)
def sat(c1,c2,rough=.27,metal=0,coat=.7,lo=-1.2,hi=1.2,emit=.10):
    """smooth satin body, lighter above and deeper below"""
    m=mat(c1,metal,rough,coat=coat); nt=m.node_tree; b=nt.nodes['Principled BSDF']; N=nt.nodes.new
    g=N('ShaderNodeNewGeometry'); s=N('ShaderNodeSeparateXYZ'); r=N('ShaderNodeMapRange'); r.inputs[1].default_value=lo; r.inputs[2].default_value=hi; x=N('ShaderNodeMix'); x.data_type='RGBA'
    x.inputs[6].default_value=srgb(c2); x.inputs[7].default_value=srgb(c1); L=nt.links.new; L(g.outputs['Position'],s.inputs[0]); L(s.outputs['Y'],r.inputs[0]); L(r.outputs[0],x.inputs[0]); L(x.outputs[2],b.inputs['Base Color']); L(x.outputs[2],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=emit
    b.inputs['Coat Roughness'].default_value=.12; return m
def rpoly(P,r,n=8):
    """polygon with round corners"""
    O=[]
    for i,p in enumerate(P):
        a=Vector(P[i-1]); p=Vector(p); b=Vector(P[(i+1)%len(P)]); u=(a-p).normalized(); v=(b-p).normalized(); A=p+u*r; B=p+v*r
        O+=[tuple(A*(1-t)**2+p*2*t*(1-t)+B*t*t) for t in [k/n for k in range(n+1)]]
    return O
def cl_home(M,w,d):
    pl(rpoly([(-.92,-1.12),(.92,-1.12),(.92,.30),(0,1.10),(-.92,.30)],.26),w,0,.20,.20); box(.66,.92,-.05,.30,.62,.30,M,.07)
    tube([(-1.24,.16,.12),(-.06,1.19,.12),(0,1.215,.12),(.06,1.19,.12),(1.24,.16,.12)],.235,M)
    pl(rpoly([(-.33,-1.16),(.33,-1.16),(.33,-.12),(-.33,-.12)],.20),M,.32,.05,.09); sph(.17,-.66,.50,.065,w)
    return 10,-20,3.15,(0,-.02)
def cl_live(M,w,d):
    pl(rpoly([(-1.30,-.82),(.62,-.82),(.62,.72),(-1.30,.72)],.42),M,0,.24,.18); pl(rpoly([(.70,-.28),(1.42,-.70),(1.42,.60),(.70,.18)],.16),M,0,.18,.15)
    pl(rpoly([(-.66,-.46),(-.66,.36),(.08,-.05)],.14),w,.40,.06,.10)
    sph(-.94,.42,.42,.10,mat('FF3B4E' if d.name else 'FF3B4E',0,.15,emit=.6,coat=1),1,1,.5)
    return 10,-20,3.05,(.04,-.04)
def cl_games(M,w,d):
    L=[(sx*.78,-.06,0,.64,.60,.40) for sx in (-1,1)]+[(0,.10,0,.95,.50,.38)]+[(sx*(.98+.085*i),-.28-.16*i,0,.44-.03*i,.42,.36-.03*i) for i in range(4) for sx in (-1,1)]
    blob(L,M,.032,40)
    for a,b in ((.50,.17),(.17,.50)): box(-.72,.08,.40,a,b,.16,w,.07)
    for x,y in ((0,.20),(0,-.20),(.20,0),(-.20,0)): sph(.72+x,.08+y,.41,.115,w,1,1,.6)
    for sx in (-1,1): sph(sx*.28,-.30,.36,.17,d,1,1,.5)
    return 16,-16,3.3,(0,-.10)
def cl_msg(M,w,d):
    B=lambda s,x0,y0,f=1:[(x0+f*x*s,y0+y*s) for x,y in rpoly([(-1.10,-.62),(1.10,-.62),(1.10,.98),(-1.10,.98)],.44)]
    pl(B(.72,.66,-.62),w,-.50,.14,.13); pl(rpoly([(.60,-.80),(1.36,-.80),(1.36,-1.46)],.10),w,-.50,.10,.10)
    pl(B(1,-.22,.10),M,0,.22,.17); pl(rpoly([(-1.20,-.10),(-.30,-.45),(-1.20,-1.12)],.12),M,0,.16,.14)
    for x in (-.74,-.22,.30): sph(x,.28,.41,.155,w,1,1,.6)
    return 10,-18,3.3,(.05,-.06)
def cl_me(M,w,d):
    dome=[(-1.02,-1.36)]+[(1.02*math.cos(a),-1.00+.80*math.sin(a)) for a in [PI-PI*i/24 for i in range(25)]]+[(1.02,-1.36)]
    sph(0,.62,.05,.58,w,1,1.03,.95); pl(rpoly([(-1.02,-1.34)],0) if 0 else dome[::-1],M,0,.20,.22)
    return 8,-16,3.1,(0,-.16)
def line(M,n,A):
    """icons bent from one polished wire, like jewellery"""
    T=.125; c=lambda P,m=M,r=T:tube(P,r,m,True,0); o=lambda P,m=M,r=T:tube(P,r,m,False,0)
    if n=='home': o(rpoly([(-1.30,.10),(0,1.22),(1.30,.10)],.12)[9:18] and [(-1.30,.10)]+rpoly([(-1.30,.10),(0,1.22),(1.30,.10)],.14)[9:18]+[(1.30,.10)]); o([(-.95,.38)]+rpoly([(-.95,.38),(-.95,-1.10),(.95,-1.10),(.95,.38)],.30)[9:27]+[(.95,.38)]); o([(-.30,-1.05)]+rpoly([(-.30,-1.05),(-.30,-.22),(.30,-.22),(.30,-1.05)],.24)[9:27]+[(.30,-1.05)],A,.10)
    if n=='live': c(rpoly([(-1.30,-.86),(1.30,-.86),(1.30,.74),(-1.30,.74)],.42)); pl(rpoly([(-.34,-.52),(-.34,.40),(.50,-.06)],.14),A,0,.06,.08); o([(-.46,1.24),(0,.80),(.46,1.24)])
    if n=='games':
        P=rpoly([(-.95,.66),(-1.45,-.85),(-.86,-.98),(-.42,-.36),(.42,-.36),(.86,-.98),(1.45,-.85),(.95,.66)],.27); c(P); o([(-.84,.16),(-.34,.16)],M,.09); o([(-.59,-.09),(-.59,.41)],M,.09); sph(.44,.06,0,.14,A); sph(.78,.28,0,.14,A)
    if n=='msg': P=rpoly([(-1.25,-.62),(1.25,-.62),(1.25,.96),(-1.25,.96)],.40); c(P[:9]+[(-.72,-.62),(-.72,-1.16),(-.14,-.62)]+P[9:]); [sph(x,.17,0,.15,A) for x in (-.55,0,.55)]
    if n=='me': c([(.52*math.cos(2*PI*i/40),.62+.52*math.sin(2*PI*i/40)) for i in range(40)]); c(rpoly([(-1.05,-1.12),(1.05,-1.12),(.92,-.22),(-.92,-.22)],.40))
    return 10,-14,3.2,(0,.02)
def icons(k,n):
    s=reset(300,300,72); tw=mat('FFFDF9',0,.25,coat=.6)
    if k in ('LR','LW'):
        M,A=(sat('E0244A','8A0526',.20,.55),sat('E0244A','8A0526',.20,.55)) if k=='LR' else (sat('FFFFFF','D9DEE8',.2,.25),sat('FFFFFF','D9DEE8',.2,.25))
        rx,ry,wd,(cx,cy)=line(M,n,A)
    elif k=='W':
        q=[sat('FFFFFF','C3CAD8',.22,.15),sat('E8284C','A00A30',.24)]; q=[q[0],q[0]] if n=='me' else [q[1],q[0]] if n=='home' else q  # white bodies: they stand on ruby
        rx,ry,wd,(cx,cy)=globals()['cl_'+n](*q,mat('8B95A8',.9,.15))
    elif k in 'DSR':
        cols=dict(home=('F0324E','A80A2E'),live=('1FC4A4','04705F'),games=('5B6476','20263A'),msg=('35CF72','0A7C3E'),me=('E9BE62','A5731C'))[n]
        if k=='D': M,w,d=sat(*cols),tw,mat('D9DEE8',.6,.2)
        if k=='S': M,w,d=sat('B4BDCB','6F7A8E',.24,.9,.4,emit=.02),tw,mat('5B6476',.8,.2)
        if k=='R': M,w,d=sat('EE2B4C','98062A',.24,.25),tw,mat('E6EAF2',.9,.15)
        rx,ry,wd,(cx,cy)=globals()['cl_'+n](M,w,d)
    else: rx,ry,wd,(cx,cy)=globals()['ic_'+n](pal(k))
    empty_parent(rx,ry,0); tilt_cam(s,wd,cx,cy); key(330,-3,4,6); save(s,f'{k}_{n}')
def track(w,h,y0): return lambda o:[(x,y+y0) for x,y in rrect(w-2*o,h-2*o,(h-2*o)/2-.01,48)]
def dia(x,y,z,w,h,col,g,seed=4,hh=.26):
    P=[(0,h),(-w,0),(0,-h),(w,0)]; st=[]
    for a,b in zip(P,P[1:]+P[:1]): st+=[(x+a[0]+(b[0]-a[0])*t/3,y+a[1]+(b[1]-a[1])*t/3) for t in range(3)]
    stone(st,hh,col,z,seed); tube(grow(st,1.20),.05,g,True,z); beads(grow(st,1.40),.085,.028,g,z-.03); tube(grow(st,1.58),.030,g,True,z-.05)
def frame(k):
    W=10.8; s=reset(1620,450,72,True,.8); S=SIL(); G=GLD(); w,h,y0=W-.34,1.72,-.52; R=track(w,h,y0); top=y0+h/2
    cryst=mat('FFFFFF',.9,.02)
    if k=='A':   # twisted silver ribbons round the rim, a big clear diamond with a small crown
        tube(R(0),.095,S,True,.06); tube(R(.13),.03,S,True,.02); tube(R(-.085),.028,G,True,.0)
        for sx in (-1,1):
            for ph,L,A,wd in ((0,3.3,.15,.20),(PI,2.7,.13,.15)):
                twist(lambda u,sx=sx,ph=ph,L=L,A=A:(sx*(.30+L*u),top+.03+(A*math.cos(ph+u*4.2*PI))*(1-.75*u)+.10*(1-u)**2,.22+.10*math.sin(ph+u*4.2*PI)),lambda u,wd=wd:wd*(math.sin(PI*min(1,u*.92+.10))**.6)+.004,lambda u,ph=ph:ph+u*2.1*PI,S,.035)
            for i in range(4): leaf(sx*(.34+.05*i),top+.10+.03*i,(.30+.30*i if sx>0 else PI-.30-.30*i),.62-.07*i,.085,S,.18+.02*i)
            for a in (20,-20): pass
        dia(0,top+.16,.36,.30,.42,'F2F7FF',S,5,.30); gem(0,top+.80,.30,.085,'E0143E',S)
        for sx in (-1,1): gem(sx*(w/2-.02),y0,.10,.10,'F2F7FF',S)
    if k=='B':   # platinum rim set with small diamonds, silver wings and a ruby
        tube(R(.0),.06,S,True,.06); tube(R(.20),.05,S,True,.06); tube(R(.10),.07,mat('8E96A6',1,.3),True,-.02)
        ico=None; P=R(.10); L=0; bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.062,location=(0,0,-9)); me=bpy.context.object.data; me.materials.append(cryst); rn=random.Random(2)
        Pc=P+[P[0]]; acc=0
        for a,b in zip(Pc,Pc[1:]):
            d=math.dist(a,b); 
            while acc<d: t=acc/d; o=bpy.data.objects.new('i',me); o.location=(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,.07); o.rotation_euler=(rn.random()*6,rn.random()*6,rn.random()*6); bpy.context.collection.objects.link(o); acc+=.128
            acc-=d
        for sx in (-1,1):
            for i in range(7):
                t=i/6; a=.06+.95*t; ln=1.75*(1-.50*t); leaf(sx*(.22+.03*i),top+.02+.045*i,a if sx>0 else PI-a,ln,.105*ln**.3,S,.14+.025*i); 
                if i<6: leaf(sx*(.20+.03*i),top+.04+.045*i,a+.08 if sx>0 else PI-a-.08,ln*.55,.07,S,.24+.025*i)
            scroll(sx*.50,top-.03,(-.06 if sx>0 else PI+.06),.60,S,flip=-sx,z=.24,th=.06)
        H=heart(26,.36); H=[(x,y+top+.22) for x,y in H]; stone(H,.26,'F0123C',.40,3); HH=[(x,y+top+.22) for x,y in heart(90,.36)]; tube(grow(HH,1.14),.05,S,True,.38); beads(grow(HH,1.34),.085,.03,cryst,.34)
    if k=='C':   # pearls all round, thin gold lines, a royal crown in the middle
        tube(R(.0),.035,G,True,.05); tube(R(.25),.035,G,True,.05); tube(R(.125),.10,mat('E9ECF3',1,.22),True,-.05); beads(R(.125),.232,.098,PRL(),.06)
        for sx in (-1,1):
            scroll(sx*.50,top+.04,(.10 if sx>0 else PI-.10),1.05,G,flip=sx,z=.22,th=.055); scroll(sx*.45,top+.0,(-.03 if sx>0 else PI+.03),1.75,G,flip=sx,z=.16,th=.032,turn=1.2)
            for i in range(5): leaf(sx*(.62+.27*i),top+.10-.01*i,(.55-.09*i if sx>0 else PI-.55+.09*i),.46-.05*i,.10,S,.20+.01*i)
            gem(sx*1.28,top+.02,.26,.12,'0FB46A',G); gem(sx*2.2,top+.0,.20,.08,'E0143E',G); gem(sx*(w/2-.12),y0,.12,.13,'E0143E',G)
        y=top-.02; c=[(-.44,0),(-.62,.62),(-.30,.34),(0,.80),(.30,.34),(.62,.62),(.44,0)]; pl([(a,y+b) for a,b in c],G,.30,.07,.035)
        tube([(-.46,y,.40),(.46,y,.40)],.075,G); beads([(-.44+.0*i,y,.48) [:2] for i in range(1)]+[(.44,y)],.14,.04,PRL(),.48)
        for a,b in ((-.62,.68),(0,.87),(.62,.68)): sph(a,y+b,.34,.085,PRL())
        gem(0,y+.34,.40,.15,'E0143E',G); [gem(q*.34,y+.22,.38,.07,'0FB46A',G) for q in (-1,1)]
    tilt_cam(s,W); key(900,-3,5,6); save(s,'fr_'+k)
for n in _b[2:]:
    if n.startswith('fr_'): frame(n[3:])
    else: icons(*n.split('_'))

# The big jewels, the photo frames, the bar, its icons, the rank crests and the golden words. Uses gold3d.py's tools.
# python jewels3d.py OUT_DIR name [name ...]
import sys, os, random
HERE=os.path.dirname(os.path.abspath(__file__)); _a=sys.argv; sys.argv=[_a[0],_a[1]]
exec(open(os.path.join(HERE,'gold3d.py')).read().split("E_,R_,P_,B_,G_=")[0]); sys.argv=_a
from mathutils import Vector, Matrix
def empty_parent(rx=0,ry=0,rz=0):
    """tilt everything made so far"""
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    for o in list(bpy.context.collection.objects):
        if o is not e and o.type not in('CAMERA','LIGHT') and o.parent is None: o.parent=e
    e.rotation_euler=(math.radians(rx),math.radians(ry),math.radians(rz)); return e
def foil(col,rough=.06,var=.55):
    """cut stone: every face its own brightness, like light broken inside"""
    m=mat(col,.8,rough,emit=.06,coat=.35); nt=m.node_tree; b=nt.nodes['Principled BSDF']
    a=nt.nodes.new('ShaderNodeAttribute'); a.attribute_name='shade'; mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'
    c=srgb(col); mx.inputs[6].default_value=[c[0]*.20,c[1]*.10,c[2]*.20,1]; mx.inputs[7].default_value=[min(1,x*1.1+.035) for x in c[:3]]+[1]
    nt.links.new(a.outputs['Fac'],mx.inputs[0]); nt.links.new(mx.outputs[2],b.inputs['Base Color']); nt.links.new(mx.outputs[2],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=.38
    return m
def stone(P,h,col,z=0,seed=1,rings=((1,0),(.86,.42),(.62,.80),(.40,1.0))):
    """brilliant cut over any outline P (counter-clockwise)"""
    n=len(P); cx=sum(p[0] for p in P)/n; cy=sum(p[1] for p in P)/n; V=[];F=[]
    for k,(s,zz) in enumerate(rings):
        for i in range(n):
            if k%2: q=((P[i][0]+P[(i+1)%n][0])/2,(P[i][1]+P[(i+1)%n][1])/2)
            else: q=P[i]
            V.append((cx+(q[0]-cx)*s,cy+(q[1]-cy)*s,z+zz*h))
    for k in range(len(rings)-1):
        for i in range(n):
            a,b=k*n+i,k*n+(i+1)%n; c,d=(k+1)*n+i,(k+1)*n+(i+1)%n
            F+=[(a,b,c),(b,d,c)] if k%2==0 else [(a,d,c),(a,b,d)]
    F.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    me=bpy.data.meshes.new('s'); me.from_pydata(V,[],F); o=bpy.data.objects.new('s',me); bpy.context.collection.objects.link(o)
    r=random.Random(seed); at=me.attributes.new('shade','FLOAT','FACE')
    for i,_ in enumerate(F): at.data[i].value=.80 if i==len(F)-1 else .15+.85*r.random()
    return add(o,foil(col))
def heart(n,s=1):
    P=[]
    for i in range(n):
        t=2*PI*i/n; P.append((-s*.0625*16*math.sin(t)**3,s*.0625*(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))))
    return P
def star(r1,r2,n=5): return [((r1 if i%2==0 else r2)*math.cos(PI/2+PI*i/n),(r1 if i%2==0 else r2)*math.sin(PI/2+PI*i/n)) for i in range(2*n)]
def grow(P,k): 
    cx=sum(p[0] for p in P)/len(P); cy=sum(p[1] for p in P)/len(P); return [(cx+(x-cx)*k,cy+(y-cy)*k) for x,y in P]
def key(e=420,x=-3,y=4,z=6):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=1.6; l.color=(1,.96,.9); o=bpy.data.objects.new('l',l); o.location=(x,y,z); o.rotation_euler=(-Vector((x,y,z))).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o)
def gold(): return mat('FFC04E',1,.14)
def wing(x,y,side,n,L,g,z=0,c=None,up=.35):
    for i in range(n):
        t=i/(n-1); a=1.12-1.42*t; ln=L*(1-.42*t)
        for q,(k,w,m) in enumerate(((1,.13,g),(.62,.12,c or g))): leaf(x,y-.05*i,a if side>0 else PI-a,ln*k,ln*w,m,z+.05*q+.02*(n-i)*0+.012*i)
def tilt_cam(s,w,cx=0,cy=0): cam(s,w); s.camera.location=(cx,cy,10)
def j_heart():
    s=reset(560,560,64); g=gold(); P=heart(26,1.05); stone(P,.62,'FF1450',.12,3)
    Q=heart(110,1.05); tube(grow(Q,1.10),.10,g,True,.05); beads(grow(Q,1.20),.115,.052,g,.06); tube(grow(Q,1.29),.075,g,True,0)
    for sx in (-1,1):
        [leaf(sx*(1.22-.20*k),.62-.42*k,(.75-.42*k if sx>0 else PI-.75+.42*k),.62-.05*k,.13,g,-.02) for k in range(5)]
        scroll(sx*.08,-1.36,(.55 if sx>0 else PI-.55),.52,g,flip=-sx,z=.05)
    for a in (-.55,0,.55): leaf(0,.72,PI/2+a,.80-abs(a)*.25,.15,g,.10)
    gem(0,.80,.24,.14,'FFF0F4',g); gem(0,-1.42,.12,.12,'FFF0F4',g)
    empty_parent(-8,16,-12); tilt_cam(s,4.0); key(); save(s,'j_heart')
def j_star():
    s=reset(560,560,64); g=gold(); st=star(1.32,.70); stone(st,.62,'9A2CFF',.12,8,((1,0),(.80,.5),(.52,.9),(.30,1.05)))
    P=[]
    for a,b in zip(st,st[1:]+st[:1]): P+=[(a[0]+(b[0]-a[0])*t/8,a[1]+(b[1]-a[1])*t/8) for t in range(8)]
    tube(grow(P,1.10),.095,g,True,.05); beads(grow(P,1.22),.12,.05,g,.03)
    for i in range(5):
        a=PI/2+2*PI*i/5; gem(1.62*math.cos(a),1.62*math.sin(a),.06,.12,'FF2E78' if i else 'FFF0F4',g); b=a+PI/5
        leaf(.72*math.cos(b),.72*math.sin(b),b,.62,.13,g,-.02); leaf(.72*math.cos(b),.72*math.sin(b),b+.5,.45,.10,g,-.04); leaf(.72*math.cos(b),.72*math.sin(b),b-.5,.45,.10,g,-.04)
    empty_parent(-8,16,-10); tilt_cam(s,4.0); key(); save(s,'j_star')
def royal(col='1C6CFF',gems=('FF1F4A','12C86A')):
    """crown with arches and velvet, standing on z"""
    g=gold(); C=lambda r,z:[(r*math.cos(2*PI*i/96),r*math.sin(2*PI*i/96),z) for i in range(96)]
    tube(C(1.02,.0),.10,g,True); tube(C(1.04,.42),.075,g,True)
    bpy.ops.mesh.primitive_cylinder_add(vertices=96,radius=.99,depth=.42,location=(0,0,.21)); bpy.ops.object.shade_smooth(); add(bpy.context.object,mat('F0A030',1,.28))
    for i in range(48): a=2*PI*i/48; sph(1.12*math.cos(a),1.12*math.sin(a),.0,.042,mat('FFF6E8',.0,.15,coat=1) if i%2 else g)
    for i in range(16):
        a=2*PI*(i+.5)/16; sph(1.03*math.cos(a),1.03*math.sin(a),.21,.115 if i%2==0 else .06,mat(gems[(i//2)%2],.55,.05,emit=.12,coat=1) if i%2==0 else mat('FFF6E8',0,.12,coat=1),.6,1,1,a)
    v=mat(col,.25,.32,coat=.6)
    for i in range(8): 
        a=2*PI*(i+.5)/8; sph(.42*math.cos(a),.42*math.sin(a),.80,.60,v,1.0,.62,.95,a)
    for i in range(8):
        a=2*PI*i/8; P=[];R=[]
        for k in range(25):
            t=k/24; th=t*PI*.5; r=1.04*math.cos(th)**.62 if t<1 else 0; z=.42+1.12*math.sin(th); r=r*(1+.16*math.sin(PI*t)); P.append((r*math.cos(a),r*math.sin(a),z)); R.append(.062)
        tube(P,R,g); 
        for k in range(2,22,2): x,y,z=P[k]; q=1.055; sph(x*q,y*q,z+.03,.038,mat('FFF6E8',0,.12,coat=1))
        # lily between the arches
        b=a+PI/8
        for d,h,rr in ((0,.50,.12),): 
            o=sph(1.09*math.cos(b+d),1.09*math.sin(b+d),.42+h*.55,rr,g,.55,1,h/rr*.55,b+d)
        sph(1.12*math.cos(b),1.12*math.sin(b),1.02,.055,mat('FFF6E8',0,.12,coat=1))
    sph(0,0,1.62,.17,g); gem(0,0,1.60,.01,'FFFFFF',g); sph(0,0,1.62,.10,g)
    sph(0,0,1.90,.12,mat(gems[0],.5,.05,emit=.15,coat=1),.8,.8,1.3); sph(0,0,2.08,.05,g)
def aim(s,loc,at,lens): 
    c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); o.location=loc; bpy.context.collection.objects.link(o); s.camera=o; o.rotation_euler=(Vector(at)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
def j_crown(name='j_crown',col='1C6CFF',size=560,gems=('FF1F4A','12C86A')):
    s=reset(size,size,64); royal(col,gems); empty_parent(0,9,0); aim(s,(1.6,-9.5,3.2),(0.05,0,.88),118); 
    l=bpy.data.lights.new('l','AREA'); l.energy=520; l.size=2; o=bpy.data.objects.new('l',l); o.location=(-4,-6,6); o.rotation_euler=(Vector((0,0,.8))-o.location).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o); save(s,name)
def minicrown(x,y,w,g,c,z=.2):
    P=[(-1,0),(-1.15,.72),(-.58,.36),(0,1.0),(.58,.36),(1.15,.72),(1,0)]
    pl([(x+a*w,y+b*w) for a,b in P],g,z,.05,.03)
    for a,b in ((-1.15,.78),(0,1.08),(1.15,.78)): sph(x+a*w,y+b*w,z+.05,w*.16,g)
    tube([(x-w,y,z+.1),(x+w,y,z+.1)],w*.13,g); gem(x,y+w*.36,z+.1,w*.22,c,g)
def pl(P,m,z,depth,bev,smooth=False):
    """flat shape with thickness and round edges"""
    c=bpy.data.curves.new('p','CURVE'); c.dimensions='2D'; c.fill_mode='BOTH'; c.extrude=depth; c.bevel_depth=bev; c.bevel_resolution=5
    for ring in (P if isinstance(P[0][0],(tuple,list)) else [P]):
        s=c.splines.new('POLY'); s.points.add(len(ring)-1); s.use_cyclic_u=True
        for i,p in enumerate(ring): s.points[i].co=(p[0],p[1],0,1)
    o=bpy.data.objects.new('p',c); o.location=(0,0,z); bpy.context.collection.objects.link(o); return add(o,m)
def ribbon(y,w,h,g,dk):
    """banner for the words Top 1"""
    def strip(x0,x1,yf,z0,m,taper=0):
        V=[];F=[];n=30
        for i in range(n+1):
            t=i/n; x=x0+(x1-x0)*t; c=yf(x)
            for j in range(5): 
                q=j/4; V.append((x,c+h*(q-.5),z0+.10*math.cos(PI*(q-.5))-.02))
        for i in range(n):
            for j in range(4): F.append((i*5+j,(i+1)*5+j,(i+1)*5+j+1,i*5+j+1))
        me=bpy.data.meshes.new('r'); me.from_pydata(V,[],F); o=bpy.data.objects.new('r',me); bpy.context.collection.objects.link(o); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); add(o,m)
        for q in (-.5,.5): tube([(x0+(x1-x0)*i/n,yf(x0+(x1-x0)*i/n)+h*q,z0+.02) for i in range(n+1)],.026,g)
    f=lambda x:y-.10*(1-(x/w)**2)
    for sx in (-1,1): strip(sx*w*.80,sx*w*1.32,lambda x:y+.17+.05*abs(x)-.08,.12,dk)
    strip(-w,w,f,.30,mat('F6B544',.95,.24))
def photo(name,kind,acc,big=True):
    """frame for a face: 4.4 units wide, the hole is 2.2 across, centre (0,.1)"""
    s=reset(440,440,56); g=gold(); dk=mat('A85C0C',1,.3); ac=mat(acc,.75,.16,coat=1); cy=.10; r0=1.10
    C=lambda r:[(r*math.cos(2*PI*i/96),cy+r*math.sin(2*PI*i/96)) for i in range(96)]
    tube(C(r0+.08),.10,g,True,.10); beads(C(r0+.21),.115,.045,g,.12); tube(C(r0+.30),.055,g,True,.06)
    if kind=='wreath':
        for sx in (-1,1):
            for i in range(9):
                a=-PI/2+.42+i*.255; x=1.52*math.cos(a); y=cy+1.52*math.sin(a); d=a+PI/2
                if sx<0: x=-x; d=PI-d
                l=.60-.022*i; out=.55*sx
                leaf(x,y,d-out*1.0,l,.125,ac if i%2 else g,.02+.01*i); leaf(x,y,d+out*.65,l*.72,.10,g if i%2 else ac,-.03)
        ribbon(-1.30,1.12,.50,g,mat('C8741A',.95,.28))
    else:
        for sx in (-1,1): wing(sx*.72,-1.06,sx,6,1.22,g,.02)
        P=heart(24,.40); P=[(x,y-1.30) for x,y in P]; stone(P,.26,acc,.20,5); tube(grow([(x,y-1.30) for x,y in heart(70,.40)],1.12),.05,g,True,.18)
    minicrown(0,cy+r0+.30,.34 if kind=='wreath' else .28,g,acc,.16)
    for sx in (-1,1): scroll(sx*.38,cy+r0+.30,(-.18 if sx>0 else PI+.18),.42,g,flip=sx,z=.12)
    tilt_cam(s,4.4); key(380); save(s,name)
def bar():
    W,H=10.8,2.12; s=reset(1080,240,64); g=gold(); dk=mat('9A540C',1,.3); w,h=W-.44,H-.62; y0=-.13
    R=lambda o:[(x,y+y0) for x,y in rrect(w-2*o,h-2*o,(h-2*o)/2-.02,40)]
    tube(R(0),.115,g,True,.05); tube(R(.17),.045,g,True,.0); tube(R(.09),.06,dk,True,-.02)
    top=y0+h/2
    for sx in (-1,1):
        for k,(L,A,th) in enumerate(((2.1,.20,.075),(1.55,.30,.055))):
            P=[];Q=[]
            for i in range(41): t=i/40; P.append((sx*(.26+L*t),top+.04+A*math.sin(PI*(1-t)**1.25)*(1-t*.2),.16+.05*math.sin(6*t+k*2)+.05*k)); Q.append(th*(1.15-t)*1.0+.012)
            tube(P,Q,g)
    P=[(0,.34),(-.27,0),(0,-.34),(.27,0)]; P=[(x,y+top+.05) for x,y in P]; st=[]
    for a,b in zip(P,P[1:]+P[:1]): st+=[(a[0]+(b[0]-a[0])*t/3,a[1]+(b[1]-a[1])*t/3) for t in range(3)]
    stone(st,.20,'FF1F6A',.34,4); tube(grow(P,1.22),.055,g,True,.32)
    tilt_cam(s,W); key(700,-3,5,6); save(s,'nbar')
def arc(cx,cy,r,a0,a1,n=16): return [(cx+r*math.cos(math.radians(a0+(a1-a0)*i/n)),cy+r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)]
def rr(x0,y0,x1,y1,r): return arc(x1-r,y1-r,r,0,90)+arc(x0+r,y1-r,r,90,180)+arc(x0+r,y0+r,r,180,270)+arc(x1-r,y0+r,r,270,360)
def icon(n):
    s=reset(260,260,56); g=gold(); E=lambda c:mat(c,.35,.16,coat=1); wh=mat('FFF8EE',.0,.16,coat=1)
    def rim(P,k=1.0,z=.30,t=.055): tube(P,t,g,True,z)
    if n=='home':
        pl(rr(-.95,-1.15,.95,.35,.12),E('FF3D86'),0,.22,.06); pl([(-.95,.2),(0,1.0),(.95,.2)],E('FF3D86'),0,.22,.05); roof=[(-1.5,.22),(0,1.42),(1.5,.22),(1.22,-.02),(0,.98),(-1.22,-.02)]; pl(roof,g,.12,.26,.07)
        door=[(-.34,-1.12),(.34,-1.12)]+arc(0,-.42,.34,0,180); pl(door,mat('7A0A3A',.3,.3),.26,.06,.02); rim(door,z=.36,t=.05); sph(.2,-.72,.38,.06,g); stone(grow(heart(18,.26),1),.12,'FFD0E4',.36,2); bpy.context.collection.objects[-1].location=(0,.42,0)
    if n=='live':
        P=rr(-1.35,-.95,1.35,.80,.34); pl(P,E('8A3CFF'),0,.22,.08); rim(P,z=.22,t=.075); pl(rr(-1.02,-.66,1.02,.52,.18),mat('2A0A66',.3,.12,coat=1),.26,.05,.03)
        T=[(-.30,-.48),(.52,-.06),(-.30,.36)]; pl(T,wh,.36,.06,.08); 
        for sx in (-1,1): tube([(0,.84,.05),(sx*.62,1.40,.05)],.055,g); sph(sx*.62,1.42,.05,.12,mat('FF2E78',.5,.1,coat=1))
        for sx in (-1,1): tube([(sx*.7,-1.0,0),(sx*.86,-1.28,0)],.09,g)
    if n=='games':
        P=arc(-.95,-.02,.62,95,200)+arc(-1.05,-.72,.40,200,330)+[(-.42,-.52),(.42,-.52)]+arc(1.05,-.72,.40,210,340)+arc(.95,-.02,.62,-20,85); P=P[::-1][::-1]
        pl(P,E('1E86FF'),0,.24,.10); rim(P,z=.20,t=.07)
        pl([(-.98,.36),(-.78,.36),(-.78,.12),(-.54,.12),(-.54,-.08),(-.78,-.08),(-.78,-.32),(-.98,-.32),(-.98,-.08),(-1.22,-.08),(-1.22,.12),(-.98,.12)],wh,.36,.05,.03)
        for x,y,c in ((.88,.30,'FFC93C'),(.88,-.26,'22D47A'),(.60,.02,'FF3D86'),(1.16,.02,'B26CFF')): sph(x,y,.36,.14,mat(c,.4,.1,emit=.1,coat=1),1,1,.7)
        gem(0,.18,.34,.17,'FF1F4A',g); minicrown(0,.62,.34,g,'FF1F4A',.1)
    if n=='msg':
        P=arc(0,.16,1.28,-55,232,40); P=[(x,.16+(y-.16)*.80) for x,y in P]+[(-1.05,-1.22)]; P=P
        pl(P,E('10C878'),0,.22,.10); rim(P,z=.22,t=.075)
        for x in (-.55,0,.55): sph(x,.16,.36,.17,wh)
        for sx in (-1,1): leaf(.88,.98,(.35 if sx>0 else PI-.35),.55,.20,mat('FF2E5A',.4,.2,coat=1),.36)
        sph(.88,.98,.44,.13,g)
    if n=='me':
        P=arc(0,-1.10,1.18,0,180,30); P=[(x,-1.10+(y+1.10)*.92) for x,y in P]; pl(P,E('FF8A1E'),0,.30,.12); rim(P,z=.26,t=.07); sph(0,.50,.1,.66,E('FFB43C'))
        minicrown(0,1.02,.36,g,'FF1F4A',.30); gem(0,-.55,.44,.16,'2C8CFF',g)
    empty_parent(-10,14,0); tilt_cam(s,3.5,0,.05); key(300); save(s,'ic_'+n)
def crest(n,metal,stonec):
    s=reset(300,300,56); g=mat(metal,1,.15); ac=foil(stonec)
    sh=lambda k:[(x*k,y*k) for x,y in [(0,1.05),(-.45,.88),(-.86,.86),(-.86,.05),(-.70,-.45),(-.38,-.86),(0,-1.12),(.38,-.86),(.70,-.45),(.86,.05),(.86,.86),(.45,.88)]]
    P=sh(1); stone(sh(.80),.22,stonec,.20,n); pl(P,g,0,.10,.06); tube(sh(.90),.07,g,True,.22); tube(sh(1.08),.055,g,True,.10)
    for sx in (-1,1):
        for i in range(8):
            a=-PI/2+.38+i*.27; x=1.28*math.cos(a); y=1.28*math.sin(a); d=a+PI/2
            if sx<0: x=-x; d=PI-d
            leaf(x,y,d-.5*sx,.58,.12,g,.02); leaf(x,y,d+.35*sx,.42,.10,g,-.03)
    minicrown(0,1.10,.42,g,stonec,.16)
    words(str(n),'Anton',1.15,mat('FFF8EE',.1,.15,coat=1) ,0,-.10,.46,.05,.025); tilt_cam(s,3.8,0,.12); key(300); save(s,f'crest{n}')
FONT={'Anton':'/home/user/second-app/fonts/Anton-Regular.ttf','Play':'/tmp/w/f/Playball-Regular.ttf','Vibes':'/tmp/w/f/GreatVibes-Regular.ttf'}
def words(t,f,size,m,x,y,z,ex,bv,rot=0):
    c=bpy.data.curves.new('t','FONT'); c.body=t; c.font=bpy.data.fonts.load(FONT[f]); c.size=size; c.align_x='CENTER'; c.align_y='CENTER'; c.extrude=ex; c.bevel_depth=bv; c.bevel_resolution=5
    o=bpy.data.objects.new('t',c); o.location=(x,y,z); o.rotation_euler=(0,0,rot); bpy.context.collection.objects.link(o); return add(o,m)
def title():
    s=reset(1040,500,64); g=gold(); d=mat('8A3A0A',1,.35)
    for m,z,b in ((g,.2,.045),(d,0,.085)): words('Happy','Play',2.0,m,-.35,1.0,z,.06,b,.07); words('New Year','Play',2.25,m,.25,-.75,z,.06,b,.07)
    tube([(-3.2+6.6*t,-2.02+.32*t+.16*math.sin(6*t),.1) for t in [i/50 for i in range(51)]],[.012+.075*math.sin(PI*i/50) for i in range(51)],g)
    tilt_cam(s,10.0); key(900,-3,5,7); save(s,'title3d')
def hello():
    s=reset(1000,520,64); g=gold(); d=mat('7A2A0A',1,.35)
    for m,z,b in ((g,.2,.05),(d,0,.10)): words('Hello','Play',1.7,m,-1.2,1.35,z,.06,b,.06); words('2027','Play',3.3,m,0,-.55,z,.08,b*1.1,.06)
    tilt_cam(s,8.6); key(900,-3,5,7); save(s,'hello3d')
J={'j_heart':j_heart,'j_star':j_star,'j_crown':j_crown,'nbar':bar,'title3d':title,'hello3d':hello,
 'ph_charm':lambda:photo('ph_charm','wreath','A040FF'),'ph_family':lambda:photo('ph_family','wreath','1E7CFF'),'ph_cp':lambda:photo('ph_cp','wings','FF1F50'),
 'crest1':lambda:crest(1,'FFC04E','FF1F4A'),'crest2':lambda:crest(2,'E4EAF4','2C7CFF'),'crest3':lambda:crest(3,'E59A78','12B060')}
for n in ('home','live','games','msg','me'): J['ic_'+n]=(lambda n:lambda:icon(n))(n)
for n in _a[2:]: J[n]()

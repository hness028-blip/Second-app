import bpy, math, numpy as np
from mathutils import Vector, Matrix
from skimage import measure
rng=np.random.default_rng(3)
MAT={}
def reset(res=512,samples=24):
    bpy.ops.wm.read_factory_settings(use_empty=True); MAT.clear()
    s=bpy.context.scene; s.render.engine='CYCLES'; c=s.cycles
    c.device='CPU'; c.samples=samples; c.use_adaptive_sampling=True; c.adaptive_threshold=.05
    c.use_denoising=True; c.max_bounces=4; c.glossy_bounces=3; c.diffuse_bounces=1; c.transmission_bounces=0; c.caustics_reflective=False
    s.render.film_transparent=True; s.render.resolution_x=s.render.resolution_y=res
    s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'
    s.render.use_persistent_data=True
    s.view_settings.view_transform='Standard'
    cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=4.7
    o=bpy.data.objects.new('c',cam); o.location=(0,0,10); s.collection.objects.link(o); s.camera=o
    # studio environment picture
    H,W=256,512
    v,u=np.mgrid[0:H,0:W]; th=(v+.5)/H*math.pi; ph=(u+.5)/W*2*math.pi
    d=np.stack([np.sin(th)*np.cos(ph),np.sin(th)*np.sin(ph),-np.cos(th)],-1)
    img=np.zeros((H,W,3))+np.array([.10,.09,.12])
    def box(dirv,size,col,p=6):
        dirv=np.array(dirv,float);dirv/=np.linalg.norm(dirv)
        a=np.arccos(np.clip(d@dirv,-1,1))/size
        img[:]+=np.exp(-a**p)[...,None]*np.array(col)
    box((-.5,.9,.9),.42,(7,6.6,6)); box((.9,.5,.8),.25,(4,3.8,3.6)); box((0,-1,.5),.35,(1.6,1.2,1.5))
    box((-1,-.1,.25),.3,(2.4,2.2,2.6)); box((1,-.4,.3),.3,(2.2,1.9,1.6)); box((.05,.1,1),.22,(1.1,1.05,1),2); box((.1,1,.1),.3,(3,3,3.2))
    im=bpy.data.images.new('env',W,H,float_buffer=True); im.pixels.foreach_set(np.concatenate([img,np.ones((H,W,1))],-1).astype(np.float32).ravel())
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; nt=w.node_tree; nt.nodes.clear()
    e=nt.nodes.new('ShaderNodeTexEnvironment'); e.image=im; b=nt.nodes.new('ShaderNodeBackground'); out=nt.nodes.new('ShaderNodeOutputWorld')
    nt.links.new(e.outputs[0],b.inputs[0]); nt.links.new(b.outputs[0],out.inputs[0])
    l=bpy.data.lights.new('sweep','AREA'); l.shape='RECTANGLE'; l.size=.7; l.size_y=9; l.energy=420; l.color=(1,.96,.88)
    lo=bpy.data.objects.new('sweep',l); s.collection.objects.link(lo); lo.location=(-9,0,5)
    k=bpy.data.lights.new('key','AREA'); k.size=2; k.energy=160
    ko=bpy.data.objects.new('key',k); s.collection.objects.link(ko); ko.location=(-3,5,6); ko.rotation_euler=(Vector((3,-5,-6)).to_track_quat('-Z','Y')).to_euler()
    return s
def mat(name,col,metal=1,rough=.2,emit=0,ecol=None,coat=0):
    if name in MAT: return MAT[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*col,1); p.inputs['Metallic'].default_value=metal; p.inputs['Roughness'].default_value=rough
    if emit: p.inputs['Emission Color'].default_value=(*(ecol or col),1); p.inputs['Emission Strength'].default_value=emit
    if coat: p.inputs['Coat Weight'].default_value=coat; p.inputs['Coat Roughness'].default_value=.05
    MAT[name]=m; return m
METAL={'gold':(1,.60,.14),'dgold':(.62,.27,.045),'pale':(1,.80,.42),'silver':(.88,.90,.96),'steel':(.30,.33,.42),'bronze':(.85,.38,.15),'dbronze':(.38,.14,.05),'rose':(1,.55,.45),'drose':(.55,.18,.17),'black':(.035,.03,.045)}
def metal(n): return mat(n,METAL[n],1,.20 if n not in('dgold','steel','dbronze','drose','black') else .3)
def enamel(n,col): return mat('en_'+n,tuple(c*.8 for c in col),.8,.2,.10,col,.8)
def gemm(n,col): return mat('gem_'+n,col,.55,.06,.55,col,1)
def glow(n,col,s=4): return mat('gl_'+n,col,0,.5,s,col)
def obj(verts,faces,m,smooth=False,loc=(0,0,0),rot=0,parent=None,name='o'):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(map(float,v)) for v in verts],[],[tuple(map(int,f)) for f in faces]); me.update()
    if smooth: me.shade_smooth()
    me.materials.append(m); o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
    o.location=loc; o.rotation_euler=(0,0,rot)
    if parent: o.parent=parent
    return o
def empty(loc=(0,0,0),parent=None):
    o=bpy.data.objects.new('e',None); bpy.context.scene.collection.objects.link(o); o.location=loc
    if parent:o.parent=parent
    return o
def blade_mesh(spine,w,h,kind='ridge',flip=1):
    """spine Nx3; half widths; heights"""
    sp=np.array(spine,float); N=len(sp); T=np.gradient(sp,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9
    side=np.stack([-T[:,1],T[:,0],np.zeros(N)],1); side/=np.linalg.norm(side,axis=1,keepdims=True)+1e-9
    if kind=='ridge': prof=[(-1,-.25),(-.86,.30),(-.70,.22),(0,1),(.70,.22),(.86,.30),(1,-.25)]
    elif kind=='flat': prof=[(-1,-.1),(-.5,.62),(0,1),(.5,.62),(1,-.1)]
    else: prof=[(math.cos(a),math.sin(a)) for a in np.linspace(math.pi*1.12,-math.pi*.12,11)]
    V=[];F=[];K=len(prof)
    for i in range(N):
        for (a,b) in prof: V.append(sp[i]+side[i]*a*w[i]+np.array([0,0,b*h[i]]))
    for i in range(N-1):
        for j in range(K-1):
            q=(i*K+j,(i+1)*K+j,(i+1)*K+j+1,i*K+j+1); F.append(q)
    V=np.array(V); 
    if flip<0: V[:,0]*=-1; F=[f[::-1] for f in F]
    return V,F
def blade(L,W,m,loc=(0,0,0),rot=0,bend=.0,h=None,kind='ridge',shape='feather',flip=1,parent=None,tilt=0,n=14,inlay=None,smooth=None):
    """blade that grows along +y from its root; rot in radians; flip=-1 mirrors in x (loc given unmirrored)"""
    s=np.linspace(0,1,n); a=bend*s; y=np.cumsum(np.cos(a))/n*L; x=-np.cumsum(np.sin(a))/n*L; y-=y[0]; x-=x[0]
    w={'feather':(np.clip(s*4,0,1)**.5*.72+.28*s)*np.sqrt(np.clip(1-s**5,0,1))*np.clip((1-s)*5,0,1)**.7,
       'sharp':np.clip(s*4.5,0,1)**.55*(1-s)**.62*1.12,
       'spear':np.where(s<.34,.45+.55*(s/.34),((1-s)/.66)**.95),
       'leaf':np.sin(np.pi*np.clip(s,0,1)**.75)**.85,'horn':(1-s)**.8*np.clip(.6+s*3,0,1),'flame':np.sin(np.pi*s**.55)**1.0*(1-.35*s)}[shape]*W+.002
    H=(h or W*.55)*(w/W)**.6
    z=tilt*s*L
    sp=np.stack([x,y,z],1)
    c,sn=math.cos(rot),math.sin(rot); R=np.array([[c,-sn,0],[sn,c,0],[0,0,1]]); sp=sp@R.T
    V,F=blade_mesh(sp,w,H,kind,flip)
    l=(loc[0]*flip,loc[1],loc[2])
    o=obj(V,F,m,smooth if smooth is not None else kind=='round',l,0,parent,'blade'); o['flip']=flip
    if inlay:
        k=slice(1,n-1); V2,F2=blade_mesh((sp+np.array([0,0,W*.10]))[k],w[k]*.60,H[k]*1.0,'flat',flip); q=obj(V2,F2,inlay,False,(0,0,0),0,o,'inlay')
    return o
def wing(root,angs,lens,W,m,inlay=None,bend=.5,layers=1,flips=(1,-1),z=0,parent=None,wig=.05,flares=None,kind='ridge'):
    """fan of feathers. angs (start,end) degrees from +y towards +x negative rot"""
    out=[]
    for fl in flips:
        n=len(lens)
        for i,L in enumerate(lens):
            t=i/(n-1) if n>1 else 0; a=math.radians(angs[0]+(angs[1]-angs[0])*t)
            o=blade(L,W*(.75+.25*L/max(lens)),m,(root[0]+root[2]*t if len(root)>2 else root[0],root[1]+(root[3]*t if len(root)>3 else 0),z-.012*i),-a,bend,shape='feather',flip=fl,parent=parent,inlay=inlay,kind=kind)
            o['wig']=wig*(1-.4*t); o['ph']=t*1.3; out.append(o)
    return out
def ring(R,r,m,z=0,sy=1,squash=.8,seg=128,parent=None,prof=None):
    prof=prof or [(math.cos(a)*r,math.sin(a)*r*squash) for a in np.linspace(math.pi,0,12)]
    V=[];F=[];K=len(prof)
    for i in range(seg):
        a=2*math.pi*i/seg
        for p,q in prof: V.append(((R+p)*math.cos(a),(R+p)*math.sin(a)*sy,z+q))
    for i in range(seg):
        for j in range(K-1): i2=(i+1)%seg; F.append((i*K+j,i*K+j+1,i2*K+j+1,i2*K+j))
    return obj(V,[f[::-1] for f in F],m,True,parent=parent,name='ring')
def beads(R,n,r,m,z=0,a0=0,a1=360,skip=None):
    for i in range(n):
        a=math.radians(a0+(a1-a0)*i/(n if a1-a0==360 else n-1))
        if skip and skip(math.degrees(a)): continue
        ball((R*math.cos(a),R*math.sin(a),z),r,m)
BALL=None
def ball(loc,r,m,parent=None,sc=(1,1,1)):
    u=np.linspace(0,math.pi,9);V=[];F=[];K=14
    for t in u:
        for j in range(K): p=2*math.pi*j/K; V.append((r*sc[0]*math.sin(t)*math.cos(p),r*sc[1]*math.sin(t)*math.sin(p),r*sc[2]*math.cos(t)))
    for i in range(8):
        for j in range(K): F.append((i*K+j,(i+1)*K+j,(i+1)*K+(j+1)%K,i*K+(j+1)%K))
    return obj(V,F,m,True,loc,0,parent,'ball')
def gem(loc,rx,ry,m,setting=None,rot=0,k=8,parent=None,pointed=False,h=.55):
    def outline(s,off=0):
        P=[]
        for i in range(k):
            a=2*math.pi*(i+off)/k+math.pi/2
            f=1
            if pointed: f=1/(abs(math.cos(a))+abs(math.sin(a)))**.75
            P.append((rx*s*f*math.cos(a),ry*s*f*math.sin(a)))
        return P
    r=min(rx,ry); V=[(*p,0) for p in outline(1)]+[(*p,r*h*.75) for p in outline(.72,.5)]+[(*p,r*h) for p in outline(.45)]
    F=[]
    for i in range(k):
        j=(i+1)%k; F+= [(i,j,k+i),(k+i,j,k+j),(k+i,k+j,2*k+j),(2*k+i,k+i,2*k+j)]
    F.append(tuple(range(2*k,3*k)))
    o=obj(V,F,m,False,loc,rot,parent,'gem')
    if setting:
        P=outline(1.0);Q=outline(1.28);V=[];F=[]
        for i in range(k): V+=[(*P[i],0),(P[i][0]*1.03,P[i][1]*1.03,r*.30),((P[i][0]+Q[i][0])/2,(P[i][1]+Q[i][1])/2,r*.36),(*Q[i],-.02)]
        for i in range(k):
            j=(i+1)%k
            for a in range(3): F.append((i*4+a,j*4+a,j*4+a+1,i*4+a+1)[::-1])
        obj(V,F,setting,False,(0,0,0),0,o,'set')
    return o
def crystal(loc,L,W,m,rot,flip=1,parent=None,tilt=.2):
    P=[(-1,0),(-.45,.75),(.4,.95),(1,.1)]
    V=[];ys=[0,.70*L,L]
    for y,s in ((0,.65),(.68*L,1)): V+=[(a*W*s,y,b*W*s+tilt*y) for a,b in P]
    V.append((.12*W,L,tilt*L+.1*W)); F=[(i,i+1,4+i+1,4+i)[::1] for i in range(3)]+[(4+i,4+i+1,8) for i in range(3)]
    V=np.array(V,float);c,s=math.cos(rot),math.sin(rot);V=V@np.array([[c,-s,0],[s,c,0],[0,0,1]]).T
    if flip<0: V[:,0]*=-1;F=[f[::-1] for f in F]
    return obj(V,[f[::-1] for f in F],m,False,(loc[0]*flip,loc[1],loc[2]),0,parent,'crys')
def plate(pts,m,z,depth=.12,bev=.05,parent=None,loc=(0,0,0)):
    cu=bpy.data.curves.new('p','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; s=cu.splines.new('POLY'); s.points.add(len(pts)-1)
    for q,p in zip(s.points,pts): q.co=(p[0],p[1],0,1)
    s.use_cyclic_u=True; cu.extrude=depth; cu.bevel_depth=bev; cu.bevel_resolution=0; cu.materials.append(m)
    o=bpy.data.objects.new('plate',cu); bpy.context.scene.collection.objects.link(o); o.location=(loc[0],loc[1],z)
    if parent:o.parent=parent
    return o
def text(t,m,loc,size,parent=None,font='/home/user/second-app/fonts/Anton-Regular.ttf',ext=.02,sx=1.12):
    cu=bpy.data.curves.new('t','FONT'); cu.body=t; cu.font=bpy.data.fonts.load(font); cu.size=size; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.extrude=ext; cu.bevel_depth=.008; cu.space_character=1.08
    cu.materials.append(m); o=bpy.data.objects.new('t',cu); bpy.context.scene.collection.objects.link(o); o.location=loc; o.scale=(sx,1,1)
    if parent:o.parent=parent
    return o
# ---------- sculpted heads from smooth distance fields ----------
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def smax(a,b,k): return -smin(-a,-b,k)
def ell(P,c,r,rx=0,rz=0):
    x,y,z=P[0]-c[0],P[1]-c[1],P[2]-c[2]
    if rz: ca,sa=math.cos(rz),math.sin(rz); x,y=x*ca+y*sa,-x*sa+y*ca
    if rx: ca,sa=math.cos(rx),math.sin(rx); y,z=y*ca+z*sa,-y*sa+z*ca
    k0=np.sqrt((x/r[0])**2+(y/r[1])**2+(z/r[2])**2); return (k0-1)*min(r)
def sculpt(fn,m,name,n=110,ext=1.15):
    g=np.linspace(-ext,ext,n); X,Y,Z=np.meshgrid(g,g,g,indexing='ij'); f=fn((np.abs(X),Y,Z),X)
    v,fa,_,_=measure.marching_cubes(f,0); v=v/(n-1)*2*ext-ext
    return obj(v,fa[:,::-1],m,True,name=name)
def lion(m,md,eye,loc,s,mane=None,mane2=None,parent=None,nm=(15,17,15),L=(.75,1.0,1.18),tooth=None):
    root=empty(loc,parent); root.scale=(s,)*3; root['bob']=s; root['y0']=loc[1]
    def f(P,X):
        d=ell(P,(0,.12,0),(.60,.66,.45))
        d=smin(d,ell(P,(.24,.33,.36),(.27,.10,.15),0,.42),.07)       # brows slant down to the nose
        d=smin(d,ell(P,(0,.10,.50),(.145,.40,.17),-.18),.08)            # nose bridge
        d=smin(d,ell(P,(.17,-.24,.50),(.21,.17,.20)),.06)               # muzzle pads
        d=smin(d,ell(P,(0,-.12,.70),(.16,.085,.10)),.03)                # nose tip
        d=smin(d,ell(P,(.42,-.06,.26),(.17,.30,.20),0,-.25),.09)        # cheek bones
        d=smin(d,ell(P,(0,-.66,.24),(.24,.14,.24)),.07)                 # chin
        d=smin(d,ell(P,(.27,-.46,.20),(.10,.28,.18),0,.3),.07)          # jaw sides
        d=smax(d,-ell(P,(0,-.47,.52),(.20,.155,.42)),.03)               # open mouth
        d=smax(d,-ell(P,(.235,.165,.52),(.145,.062,.16),0,.35),.025)    # eye sockets
        d=smax(d,-ell(P,(0,.50,.52),(.022,.20,.12)),.03)                # forehead groove
        d=smax(d,-ell(P,(.055,-.135,.80),(.035,.022,.06)),.01)          # nostrils
        d=smax(d,-ell(P,(0,-.27,.72),(.014,.10,.09)),.02)
        return d
    o=sculpt(f,m,'lion'); o.parent=root
    for fl in(1,-1):
        ball((.225*fl,.165,.40),.062,eye,root,(1.25,.65,.8))
        for x,y,l in((.13,-.33,.19),(.10,-.60,-.13)):
            blade(abs(l),.036,tooth or metal('silver'),(x,y,.56),math.pi if l>0 else 0,0,kind='round',shape='horn',flip=fl,parent=root)
        e=ball((.50*fl,.66,-.02),.17,m,root,(1,1.1,.5)); ball((.50*fl,.66,.06),.10,md,root,(1,1.1,.5))
    b=ball((0,-.46,.12),.24,mat('mouth',(.25,.02,.01),0,.5,.5,(.8,.08,.01)),root,(1,.8,.5))
    mane=mane or m; mane2=mane2 or md
    for k,(n,l) in enumerate(zip(nm,L)):
        for i in range(n):
            a=(i+.5*(k%2))/n*2*math.pi; d=math.degrees(a)%360     # 0 = up
            ll=l*(1+.10*math.sin(i*2.7))*(1.0 if d<130 or d>230 else 1.12)
            c,sn=math.cos(a),math.sin(a); r=.50-.06*k
            q=blade(ll-.25,.155,(mane,mane2,mane)[k],(-sn*r*.95,c*r+.05,.20-.16*k),a,.75 if a<math.pi else -.75,h=.12,shape='flame',parent=root); q['wig']=.05; q['ph']=i*.8
    return root
def dragon(m,md,eye,loc,s,horn=None,fin=None,parent=None,tooth=None,spikes=True):
    root=empty(loc,parent); root.scale=(s,)*3; root['bob']=s; root['y0']=loc[1]; horn=horn or m; fin=fin or md
    def f(P,X):
        d=ell(P,(0,.28,0),(.44,.46,.40))
        d=smin(d,ell(P,(0,-.10,.36),(.225,.52,.21),-.30),.10)           # long snout
        d=smin(d,ell(P,(.115,-.46,.58),(.115,.12,.11)),.05)             # nostril bumps
        d=smin(d,ell(P,(.23,.36,.36),(.29,.085,.16),0,.60),.05)         # angry brow
        d=smin(d,ell(P,(.38,.02,.10),(.16,.30,.17),0,-.35),.07)         # cheek
        d=smin(d,ell(P,(0,.55,.28),(.07,.33,.12),.3),.05)               # crest
        d=smin(d,ell(P,(.20,-.62,.10),(.085,.34,.13),0,.32),.05)        # lower jaw
        d=smin(d,ell(P,(0,-.86,.20),(.17,.10,.14)),.05)
        d=smax(d,-ell(P,(.255,.205,.46),(.155,.06,.18),0,.50),.02)
        d=smax(d,-ell(P,(.12,-.50,.70),(.045,.03,.06),0,.6),.01)
        for i in range(4): d=smax(d,-ell(P,(0,.02-.11*i,.66+.03*i),(.17,.016,.12)),.015)   # snout ridges
        return d
    o=sculpt(f,m,'dragon'); o.parent=root
    ball((0,-.62,.12),.2,mat('mouth',(.25,.02,.01),0,.5,.5,(.8,.08,.01)),root,(1,1.1,.5))
    for fl in(1,-1):
        ball((.245*fl,.20,.37),.07,eye,root,(1.25,.62,.7))
        for x,y,l in((.16,-.52,.20),(.09,-.56,.14),(.15,-.84,-.15)): blade(abs(l),.034,tooth or metal('silver'),(x,y,.44),math.pi if l>0 else 0,0,kind='round',shape='horn',flip=fl,parent=root)
        blade(1.08,.135,horn,(.24,.56,.12),-1.0,1.0,kind='round',shape='horn',flip=fl,parent=root)
        blade(.80,.10,horn,(.36,.42,.05),-1.05,.75,kind='round',shape='horn',flip=fl,parent=root)
        for i,(x,y,r,l) in enumerate(((.44,.22,-1.45,.72),(.48,.02,-1.75,.66),(.44,-.20,-2.05,.58),(.36,-.42,-2.4,.46))):
            q=blade(l,.13,fin,(x-.06,y,-.02-.03*i),r,.45,shape='flame',flip=fl,parent=root); q['wig']=.09; q['ph']=i*.6
    for i in range(3): blade(.42-.07*i,.075,horn,(0,.62-.20*i,.30+.05*i),0,0,shape='horn',parent=root)
    return root
def anim(t,sweep=True):
    for o in bpy.data.objects:
        if 'wig' in o: o.rotation_euler[2]=o.get('flip',1)*o['wig']*math.sin(2*math.pi*t-o.get('ph',0))
    for o in bpy.data.objects:
        if 'bob' in o:
            b=math.sin(2*math.pi*t); o.scale=(o['bob']*(1+.035*b),)*3; o.location[1]=o['y0']+.03*b*o['bob']
    for o in bpy.data.objects:
        if 'pul' in o: o.scale=(1+.35*math.sin(2*math.pi*t),)*3
    lo=bpy.data.objects['sweep']; x=-7+14*((t*1.0)%1); lo.location=(x,x*.35,4.2); lo.rotation_euler=(Vector((-x*.55,-x*.2,-4.2)).to_track_quat('-Z','Y')).to_euler(); lo.rotation_euler[2]+=-.5
def render(path):
    s=bpy.context.scene; s.render.filepath=path; bpy.ops.render.render(write_still=True)

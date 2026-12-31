# Real 3D gold for Home: frames (Charm / CP / Family, banner, bar, room pictures), photo rings and the small crown.
# Blender as a module: pip install bpy (Python 3.13), then  python gold3d.py OUT_DIR name [name ...]
import bpy, sys, math, os
import numpy as np
OUT=sys.argv[1]; PI=math.pi
def srgb(h): c=[int(h[i:i+2],16)/255 for i in (0,2,4)]; return [x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c]+[1]
def reset(w,h,samples=48):
    bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
    s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.samples=samples; s.cycles.use_denoising=True
    s.cycles.max_bounces=6; s.render.film_transparent=True; s.render.resolution_x=w; s.render.resolution_y=h
    s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'
    s.view_settings.view_transform='Standard'; s.view_settings.look='None'
    # studio: warm softboxes on deep brown, so the gold has bright and dark bands
    W,H=512,256; e=np.zeros((H,W,4),np.float32); e[...,3]=1
    v=np.linspace(-1,1,H)[:,None]; u=np.linspace(0,1,W,endpoint=False)[None,:]
    base=.30+.40*np.clip(v,0,1); e[...,0]=base; e[...,1]=base*.93; e[...,2]=base*.88
    def box(u0,v0,su,sv,p,c=(1,.95,.84)):
        d=np.minimum(abs(u-u0),1-abs(u-u0)); m=np.clip((su-d)/.012,0,1)*np.clip((sv-abs(v-v0))/.04,0,1)
        for k in range(3): e[...,k]+=m*p*c[k]
    box(.30,.62,.07,.16,7); box(.62,.45,.03,.30,5); box(.86,.30,.05,.10,3.5,(1,.7,.4)); box(.10,.25,.025,.25,4); box(.45,.9,.30,.05,2.2)
    im=bpy.data.images.new('env',W,H,float_buffer=True); im.pixels.foreach_set(e.ravel()); im.update()
    wd=bpy.data.worlds.new('w'); s.world=wd; wd.use_nodes=True; n=wd.node_tree
    t=n.nodes.new('ShaderNodeTexEnvironment'); t.image=im; n.links.new(t.outputs[0],n.nodes['Background'].inputs[0]); n.nodes['Background'].inputs[1].default_value=1.0
    return s
def mat(col,metal=1,rough=.17,emit=0,trans=0,coat=0):
    m=bpy.data.materials.new('m'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=srgb(col); b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough
    b.inputs['Transmission Weight'].default_value=trans; b.inputs['Coat Weight'].default_value=coat
    if emit: b.inputs['Emission Color'].default_value=srgb(col); b.inputs['Emission Strength'].default_value=emit
    return m
def add(ob,m): ob.data.materials.append(m); return ob
def sph(x,y,z,r,m,sx=1,sy=1,sz=1,rot=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28,ring_count=16,location=(x,y,z),radius=r,rotation=(0,0,rot)); o=bpy.context.object
    o.scale=(sx,sy,sz); bpy.ops.object.shade_smooth(); return add(o,m)
def tube(P,R,m,cyc=False,z=0):
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='3D'; c.bevel_depth=1; c.bevel_resolution=6; c.use_fill_caps=True
    s=c.splines.new('POLY'); s.points.add(len(P)-1); s.use_cyclic_u=cyc
    for i,p in enumerate(P): s.points[i].co=(p[0],p[1],p[2] if len(p)>2 else z,1); s.points[i].radius=R[i] if hasattr(R,'__len__') else R
    o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); s.use_smooth=True; return add(o,m)
def rrect(w,h,r,n=14,step=.05):
    P=[]
    for cx,cy,a in [(w/2-r,h/2-r,0),(-w/2+r,h/2-r,PI/2),(-w/2+r,-h/2+r,PI),(w/2-r,-h/2+r,1.5*PI)]:
        P+=[(cx+r*math.cos(a+PI/2*i/n),cy+r*math.sin(a+PI/2*i/n)) for i in range(n+1)]
    return P
def beads(P,d,r,m,z):
    P=P+[P[0]]; L=[0]
    for a,b in zip(P,P[1:]): L.append(L[-1]+math.dist(a,b))
    n=int(L[-1]/d); me=None; j=0
    for i in range(n):
        t=L[-1]*i/n
        while L[j+1]<t: j+=1
        f=(t-L[j])/max(L[j+1]-L[j],1e-6); x=P[j][0]+(P[j+1][0]-P[j][0])*f; y=P[j][1]+(P[j+1][1]-P[j][1])*f
        if me is None: o=sph(x,y,z,r,m); me=o.data
        else:
            o=bpy.data.objects.new('b',me); o.location=(x,y,z); bpy.context.collection.objects.link(o)
def scroll(x,y,ang,size,m,flip=1,z=.1,turn=1.35,th=.09):
    """C-scroll: runs out and curls in"""
    P=[];R=[];n=54
    for i in range(n+1):
        t=i/n; 
        if t<.42: a=t/.42; px=a*size*1.0; py=size*.16*math.sin(a*PI/2)
        else:
            a=(t-.42)/.58; rr=size*.36*(1-a*.80); th0=PI/2-a*2*PI*turn; cx=size; cy=size*.16-size*.36
            px=cx+rr*math.cos(th0)*1; py=cy+rr*math.sin(th0)+0*(1-a)
        py*=flip; P.append((x+px*math.cos(ang)-py*math.sin(ang),y+px*math.sin(ang)+py*math.cos(ang),z+.05*t)); R.append(size*th*(.55+1.0*math.sin(PI*min(1,t*1.25))*.6+.12))
    tube(P,R,m); e=P[-1]; sph(e[0],e[1],z+.07,size*.135,m)
def leaf(x,y,ang,l,w,m,z=.12):
    """pointed leaf with a middle rib, lying flat and bulging"""
    V=[];F=[];n=16;k=8
    for i in range(n+1):
        t=i/n; hw=w*math.sin(PI*t**.75)*(1-t*.15)
        for j in range(-k,k+1):
            s=j/k; V.append((t*l,s*hw,(.30*w*math.sin(PI*t)*(1-s*s)**.6+.22*w*math.exp(-(s/.16)**2)*(1-t)+ .55*w*t*t)))
    q=2*k+1
    for i in range(n):
        for j in range(q-1): F.append((i*q+j,(i+1)*q+j,(i+1)*q+j+1,i*q+j+1))
    me=bpy.data.meshes.new('l'); me.from_pydata(V,[],F); o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o)
    o.location=(x,y,z); o.rotation_euler=(0,0,ang); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); return add(o,m)
def gem(x,y,z,r,col,gold,sx=1,sy=1):
    """cut stone in a golden setting with little claws"""
    V=[];F=[];n=8
    for rr,zz in [(1,0),(.93,.22),(.58,.46)]:
        off=PI/8 if rr==.93 else 0
        V+=[(rr*r*sx*math.cos(2*PI*i/n+off),rr*r*sy*math.sin(2*PI*i/n+off),zz*r) for i in range(n)]
    for a in (0,1):
        for i in range(n):
            p,q=a*n+i,a*n+(i+1)%n; u,v=(a+1)*n+i,(a+1)*n+(i+1)%n
            if a==0: F+=[(p,q,u),(q,v,u)]
            else: F+=[(p,q,v),(p,v,u)]
    F.append(tuple(range(2*n,3*n)))
    me=bpy.data.meshes.new('g'); me.from_pydata(V,[],F); o=bpy.data.objects.new('g',me); o.location=(x,y,z+.02); bpy.context.collection.objects.link(o)
    add(o,mat(col,.55,.06,emit=.10,coat=1))
    N=40; tube([(x+1.08*r*sx*math.cos(2*PI*i/N),y+1.08*r*sy*math.sin(2*PI*i/N)) for i in range(N)],r*.17,gold,True,z)
    for i in range(8):
        a=2*PI*i/8+PI/8; sph(x+1.06*r*sx*math.cos(a),y+1.06*r*sy*math.sin(a),z+r*.17,r*.13,gold)
def cam(s,w): 
    c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=w; o=bpy.data.objects.new('c',c); o.location=(0,0,10); bpy.context.collection.objects.link(o); s.camera=o
def light():
    l=bpy.data.lights.new('l','AREA'); l.energy=260; l.size=2.5; l.color=(1,.93,.8); o=bpy.data.objects.new('l',l); o.location=(-3.2,4,5)
    o.rotation_euler=(math.radians(-38),math.radians(-30),0); bpy.context.collection.objects.link(o)
def save(s,n): s.render.filepath=os.path.join(OUT,n+'.png'); bpy.ops.render.render(write_still=True)
def frame(name,W,H,th,c1,c2,metal='FF2E78',orn=1.0,k=2):
    """W,H = size of the app's picture in px; 100 px = 1 unit; th = width of the moulding in px"""
    s=reset(W*k,H*k); g=mat('FFC560',1,.15); en=mat(metal,.85,.16,coat=1); dk=mat(metal,.6,.35)
    w,h,t=W/100,H/100,th/100; m=t*.95
    r=min(w,h)*.085
    def R(o): return rrect(w-2*o,h-2*o,max(.03,r-(o-m)*.5))
    tube(R(m),t*.42,en,True,0); tube(R(m-t*.40),t*.12,g,True,.06); tube(R(m+t*.66),t*.30,dk,True,-.05); beads(R(m+t*.62),t*.42,t*.17,g,t*.22); tube(R(m+t*1.12),t*.17,g,True,.02)
    q=t*2.05*orn; d=m+t*.30
    for sx in (-1,1):
        for sy in (-1,1):
            x,y=sx*(w/2-d),sy*(h/2-d); a=math.atan2(sy,sx)
            for da,l in ((0,1.0),(.62,.74),(-.62,.74)): leaf(x-math.cos(a)*q*.32,y-math.sin(a)*q*.32,a+da,q*.80*l,q*.21*l,g,.12)
            scroll(x-sx*q*.05,y+sy*q*.02,0 if sx<0 else PI,q*1.0,g,flip=(1 if sx<0 else -1)*sy,z=.13); 
            scroll(x+sx*q*.02,y-sy*q*.05,-sy*PI/2,q*1.0,g,flip=sx*sy*1,z=.13)
            sph(x,y,.18,q*.17,g)
    for sy,c,f in ((1,c1,1.0),(-1,c2,.78)):
        y=sy*(h/2-m-t*.10); Q=q*f
        for sx in (-1,1):
            scroll(sx*Q*.30,y+sy*Q*.05,0 if sx>0 else PI,Q*.95,g,flip=sx*sy*1,z=.14)
            leaf(sx*Q*.2,y+sy*Q*.05,(PI/2 if sy>0 else -PI/2)-sx*sy*.95,Q*.62,Q*.17,g,.12)
        gem(0,y,.22,Q*.33,c,g,1.12,1)
    cam(s,max(w,h)); light(); save(s,name)
def ring(name,S=400,k=1,c='E0162E'):
    s=reset(S,S); g=mat('FFB83C'); dk=mat('B8680E',1,.3); C=lambda r:[(r*math.cos(2*PI*i/96),r*math.sin(2*PI*i/96)) for i in range(96)]
    tube(C(1.72),.13,g,True,0); tube(C(1.52),.12,dk,True,-.04); beads(C(1.53),.145,.062,g,.08); tube(C(1.36),.055,g,True,.02)
    for i in range(4):
        a=i*PI/2+PI/4; gem(1.72*math.cos(a),1.72*math.sin(a),.14,.12,c,g)
    cam(s,4); light(); save(s,name)
def crown(name,S=360):
    s=reset(S,int(S*.86),96); g=mat('FFB83C',1,.15); N=240
    V=[];F=[]
    for lay in range(13):
        v=lay/12
        for i in range(N):
            a=2*PI*i/N; u=(i*8/N)%1; pk=1-abs(2*u-1); big=1 if int(i*8/N)%2==0 else .72
            top=.40+big*.92*pk**1.15; z=.12+(top)*v; r=1+.20*z*z*.6
            V.append((r*math.cos(a),r*math.sin(a),z))
    for l in range(12):
        for i in range(N): F.append((l*N+i,l*N+(i+1)%N,(l+1)*N+(i+1)%N,(l+1)*N+i))
    me=bpy.data.meshes.new('k'); me.from_pydata(V,[],F); o=bpy.data.objects.new('k',me); bpy.context.collection.objects.link(o); add(o,g)
    me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); d=o.modifiers.new('s','SOLIDIFY'); d.thickness=.07; b=o.modifiers.new('b','BEVEL'); b.width=.015; b.segments=2
    C=lambda r,z:[(r*math.cos(2*PI*i/96),r*math.sin(2*PI*i/96),z) for i in range(96)]
    tube(C(1.03,.05),.095,g,True); tube(C(1.05,.40),.055,g,True)
    for i in range(44):
        a=2*PI*i/44; sph(1.13*math.cos(a),1.13*math.sin(a),.05,.035,g)
    for i in range(8):
        a=2*PI*(i+.5)/8; big=1 if i%2==0 else .72; z=.12+.34+big*.98; r=1+.12*z*z
        sph(r*math.cos(a),r*math.sin(a),z+.06,.105 if i%2==0 else .08,g if i%2 else mat('FFF3E2',0,.12,coat=1))
    for i in range(8):
        a=2*PI*(i+.5)/8; big=1 if i%2==0 else .72; m=mat(['FF2E78','2C8CFF','FF2E78','12B460'][i%4],.5,.05,emit=.15,coat=1); r=1.09
        sph(r*math.cos(a),r*math.sin(a),.12+.62*big,.125 if i%2==0 else .10,m,.5,.8,1.35,a)
    cols=['E0162E','1C7CF0','12B460','E0162E']
    for i in range(16):
        a=2*PI*(i+.5)/16; r=1.07; m=mat(cols[(i//2)%4] if i%2==0 else 'FFF6E8',0,.05,emit=.3,coat=1)
        sph(r*math.cos(a),r*math.sin(a),.22,.10 if i%2==0 else .06,m,.6,1,1.0,a)
    sph(0,0,.42,.90,mat('A01FE0',0,.45,coat=.4),1,1,.62)
    c=bpy.data.cameras.new('c'); c.lens=85; o=bpy.data.objects.new('c',c); o.location=(2.2,-9.2,3.1); bpy.context.collection.objects.link(o); s.camera=o
    from mathutils import Vector
    o.rotation_euler=(Vector((0,0,.70))-o.location).to_track_quat('-Z','Y').to_euler(); c.lens=100
    l=bpy.data.lights.new('l','AREA'); l.energy=500; l.size=2; lo=bpy.data.objects.new('l',l); lo.location=(-4,-6,6); lo.rotation_euler=(Vector((0,0,.5))-lo.location).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(lo)
    save(s,name)
E_,R_,P_,B_,G_='12C86A','FF1F4A','A040FF','2C8CFF','FFC23C'
JOB={'crown':lambda:crown('crown'),'ring':lambda:ring('ring'),
 'charm':lambda:frame('charm',372,334,17,R_,R_,'8A3CFF'),'cp':lambda:frame('cp',372,334,17,R_,R_,'FF5AA8'),'family':lambda:frame('family',372,334,17,G_,G_,'1E7CFF'),
 'banner':lambda:frame('banner',1080,270,22,B_,E_,'F0245E',k=1),'bar':lambda:frame('bar',1080,204,20,R_,E_,'8A3CFF',k=1),
 'rf_gold':lambda:frame('rf_gold',320,320,16,R_,R_,'FF9A2C'),'rf_amethyst':lambda:frame('rf_amethyst',320,320,16,R_,R_,'9A4CFF'),'rf_emerald':lambda:frame('rf_emerald',320,320,16,G_,G_,'12B87A'),
 'rf_rose':lambda:frame('rf_rose',320,320,16,B_,B_,'FF4C9A'),'rf_crystal':lambda:frame('rf_crystal',320,320,16,R_,R_,'2C9CFF')}
for n in sys.argv[2:]: JOB[n]()

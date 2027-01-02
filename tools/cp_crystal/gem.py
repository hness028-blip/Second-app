# ruby hearts in gold frames, own model, for the CP design with the butterflies
import bpy,math,random,sys
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene;S.render.engine='CYCLES';S.cycles.samples=40;S.cycles.use_denoising=True
S.render.film_transparent=True;S.render.resolution_x=S.render.resolution_y=720 if sys.argv[3]=='pink' else 480;S.view_settings.view_transform='Standard'
def H(t,s=1):
    x=16*math.sin(t)**3;y=13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t);return Vector((x/17*s*1.06,(y+2.5)/17*s,0))
def mat(n,**k):
    m=bpy.data.materials.new(n);m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF']
    for a,v in k.items():b.inputs[a.replace('_',' ')].default_value=v
    return m,b
gold,_=mat('g',Base_Color=(1,.40,.07,1),Metallic=1,Roughness=.17)
gold2,_=mat('g2',Base_Color=(1,.62,.16,1),Metallic=1,Roughness=.12)
dia,_=mat('d',Base_Color=(1,.93,.97,1),Roughness=.03,Metallic=.55,Emission_Color=(1,.85,.95,1),Emission_Strength=.28)
ruby,b=mat('r',Roughness=.06,Coat_Weight=1,Coat_Roughness=.02,Specular_IOR_Level=.8)
a=ruby.node_tree.nodes.new('ShaderNodeVertexColor');a.layer_name='c';ruby.node_tree.links.new(a.outputs[0],b.inputs['Base Color']);ruby.node_tree.links.new(a.outputs[0],b.inputs['Emission Color']);b.inputs['Emission Strength'].default_value=.40 if sys.argv[3]=='pink' else .34
random.seed(4)
PINK=sys.argv[3]=='pink'
def rings(R,N,shift=0):
    vs=[];M=1200;P=[H(i/M*2*math.pi) for i in range(M)];d=[0]
    for i in range(M):d.append(d[-1]+(P[(i+1)%M]-P[i]).length)
    def A(u):
        u=(u%1)*d[-1];i=min(range(M),key=lambda j:abs(d[j]-u));return P[i]
    for s,z,o in R:
        for i in range(N):
            p=A((i+o*.5)/N)*s;p.z=z;vs.append(p)
    return vs
def quads(nr,N):
    fs=[]
    for r in range(nr-1):
        for i in range(N):
            a0,a1=r*N+i,r*N+(i+1)%N;b0,b1=a0+N,a1+N
            fs+=[(a0,a1,b0),(a1,b1,b0)] if r%2==0 else [(a0,b1,b0),(a0,a1,b1)]
    return fs
def gem():
    N=26
    # the bottom of the stone: coloured facets that go down to a point, seen through the clear top
    vs=rings([(1.0,.0,0),(.80,-.10,1),(.58,-.24,0),(.30,-.38,1)],N);fs=quads(4,N);vs.append(Vector((0,.02,-.55)));n=len(vs)-1
    for i in range(N):fs.append((3*N+i,3*N+(i+1)%N,n))
    me=bpy.data.meshes.new('pav');me.from_pydata(vs,[],fs);me.update();L=me.color_attributes.new('c','FLOAT_COLOR','CORNER')
    for f in me.polygons:
        c=f.center;q=random.random();up=(c.y+.9)/1.8
        if PINK:
            col=(1,.10+.22*q,.55+.2*q) if up>.34 else ((.12,.42,1) if q<.75 else (.55,.75,1))
            if q>.86 and up>.34:col=(1,.72,.95)
        else:
            col=(.62*(.30+.9*q),.002+.012*q,.02+.04*q)
            if q>.80:col=(1,.07,.10)
            if q>.93:col=(1,.38,.36)
            if up<.42 and q<.42:col=(.20,.02,.62)
        for l in f.loop_indices:L.data[l].color=(*col,1)
    o=bpy.data.objects.new('pav',me);S.collection.objects.link(o);me.materials.append(ruby)
    vs=rings([(.985,.01,0),(.84,.16,1),(.60,.25,0)],N);fs=quads(3,N);fs.append(tuple(2*N+i for i in range(N)))
    me=bpy.data.meshes.new('crown');me.from_pydata(vs,[],fs);me.update();o=bpy.data.objects.new('crown',me);S.collection.objects.link(o)
    g,_=mat('glass',Base_Color=(1,.80,.95,1) if PINK else (1,.62,.64,1),Roughness=.0,IOR=1.45,Transmission_Weight=1,Coat_Weight=1,Coat_Roughness=0,Specular_IOR_Level=1);me.materials.append(g)
def tube(s,r,z,m):
    c=bpy.data.curves.new('t','CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=5;sp=c.splines.new('POLY');n=140;sp.points.add(n-1)
    for i in range(n):p=H(i/n*2*math.pi,s);sp.points[i].co=(p.x,p.y,z,1)
    sp.use_cyclic_u=True;c.materials.append(m);o=bpy.data.objects.new('t',c);S.collection.objects.link(o)
def curls():
    # leaves and small scrolls all the way round, like a goldsmith's frame
    pts=[H(i/700*2*math.pi,1.08) for i in range(700)];d=[0]
    for i in range(700):d.append(d[-1]+(pts[(i+1)%700]-pts[i]).length)
    n=30
    for k in range(n):
        if k==n//2: continue
        u=d[-1]*k/n;i=min(range(700),key=lambda j:abs(d[j]-u));p=pts[i];q=pts[(i+2)%700]-pts[i-2];ang=math.atan2(q.y,q.x)
        c=bpy.data.curves.new('s','CURVE');c.dimensions='3D';c.bevel_depth=.028;c.bevel_resolution=4;sp=c.splines.new('POLY');m=26;sp.points.add(m-1)
        for j in range(m):
            e=j/(m-1);an=e*4.9+(.3);rr=.105*(1-.78*e);sg=1 if k%2 else -1
            sp.points[j].co=(math.cos(an)*rr*sg,-math.sin(an)*rr-.02,.03+.05*e,1);sp.points[j].radius=1.25-.6*e
        c.materials.append(gold2 if k%3 else gold);o=bpy.data.objects.new('s',c);o.location=p+Vector((0,0,.02));o.rotation_euler[2]=ang+math.pi;S.collection.objects.link(o)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=.058,location=p*1.06+Vector((0,0,.05)),segments=7,ring_count=5);s=bpy.context.object;s.data.materials.append(dia)
gem()
if PINK:
    tube(1.0,.03,.0,dia);tube(1.66,.085,-.05,gold2);lite,_=mat('l',Base_Color=(1,.78,.28,1),Roughness=.1,Metallic=.5,Emission_Color=(1,.72,.22,1),Emission_Strength=.75);tube(1.66,.045,.03,lite)
    pearl,_=mat('p',Base_Color=(1,.84,.95,1),Roughness=.12,Metallic=.5,Coat_Weight=1,Emission_Color=(1,.66,.90,1),Emission_Strength=.2)
    D=Vector((.81,.586,0)).normalized();Nn=Vector((-D.y,D.x,0))
    def cyl(a,b,r0,r1):
        v=b-a;bpy.ops.mesh.primitive_cone_add(vertices=4 if r1==0 else 20,radius1=r0,radius2=r1,depth=v.length,location=(a+b)/2);o=bpy.context.object;o.rotation_euler=v.to_track_quat('Z','Y').to_euler();o.data.materials.append(pearl);return o
    Z=Vector((0,.05,-.25));cyl(D*-2.3+Z,D*-1.05+Z,.065,.065);cyl(D*1.1+Z,D*2.45+Z,.065,.065);cyl(D*2.35+Z,D*3.0+Z,.30,0)
    for sgn in(1,-1):
        for j in range(3):
            a=D*(-1.72-.38*j)+Z;v=[a+Nn*sgn*.03,a+D*.31+Nn*sgn*.03,a+D*.01+Nn*sgn*(.46-.04*j),a-D*.30+Nn*sgn*(.46-.04*j)]
            v=[q+Vector((0,0,.05*j+.12*abs((q-Z).dot(Nn)))) for q in v]+[q+Vector((0,0,.05*j+.07+.12*abs((q-Z).dot(Nn)))) for q in v]
            me=bpy.data.meshes.new('f');me.from_pydata(v,[],[(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]);me.update();o=bpy.data.objects.new('f',me);me.materials.append(pearl);S.collection.objects.link(o)
else:tube(.97,.055,.05,gold2);tube(1.05,.06,0,gold);curls()
w=bpy.data.worlds.new('w');S.world=w;w.use_nodes=True;nt=w.node_tree;bg=nt.nodes['Background'];tc=nt.nodes.new('ShaderNodeTexCoord');cr=nt.nodes.new('ShaderNodeValToRGB');sx=nt.nodes.new('ShaderNodeSeparateXYZ');mp=nt.nodes.new('ShaderNodeMath');mp.operation='MULTIPLY_ADD';mp.inputs[1].default_value=.5;mp.inputs[2].default_value=.5
nt.links.new(tc.outputs['Generated'],sx.inputs[0]);nt.links.new(sx.outputs['Y'],mp.inputs[0]);nt.links.new(mp.outputs[0],cr.inputs[0]);nt.links.new(cr.outputs[0],bg.inputs[0])
e=cr.color_ramp.elements;e[0].position=.15;e[0].color=(.25,.05,.02,1);e[1].position=.9;e[1].color=(1,.9,.75,1);x=e.new(.55);x.color=(.5,.2,.12,1)
def area(loc,size,en,col):
    l=bpy.data.lights.new('a','AREA');l.size=size;l.energy=en;l.color=col;o=bpy.data.objects.new('a',l);o.location=loc;o.rotation_euler=(-Vector(loc)).to_track_quat('-Z','Y').to_euler();S.collection.objects.link(o)
area((-2.2,2.6,3),.8,150,(1,.95,.9));area((2.3,1.6,2.5),.35,60,(1,.8,.7));area((0,-3,1.5),1.5,45,(.7,.5,1))
c=bpy.data.cameras.new('c');c.type='ORTHO';c.ortho_scale=6.2 if PINK else 2.75;o=bpy.data.objects.new('c',c);o.location=(0,-.05,5);S.collection.objects.link(o);S.camera=o
# light runs over the stone: 8 pictures with the key light going round
S.render.image_settings.file_format='PNG'
key=[q for q in S.objects if q.type=='LIGHT'][0]
n=int(sys.argv[1])
for i in range(int(sys.argv[2]),n,2):
    a=2*math.pi*i/max(n,1);L=Vector((-2.2+1.5*math.sin(a),2.4+.7*math.cos(a),3));key.location=L;key.rotation_euler=(-L).to_track_quat('-Z','Y').to_euler()
    S.render.filepath=f'/tmp/gem/{sys.argv[3]}{i}.png';bpy.ops.render.render(write_still=True)

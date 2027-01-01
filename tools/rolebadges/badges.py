# Role badges of the app, rendered in 3D (Blender / Cycles). Usage: python badges.py OUTDIR [slug ...]
# Every post its own colour and medallion shape; gold only here and there as an accent.
import bpy, math, sys, os
HERE=os.path.dirname(os.path.abspath(__file__))
SIL=(.80,.84,.92); ROSE=(.95,.56,.50); GOLD=(.98,.66,.22); PEARL=(.93,.88,.96); ICE=(.62,.84,1.0); LILAC=(.76,.62,1.0); MINT=(.62,.95,.82)
# slug: text, light, dark, rim, medallion rim, medallion colour, gem, icon (material rounded), shape
B={
 'official':('Official','#38A8FF','#0B3FC4',SIL,SIL,'#0A2F9E','#19B8FF','verified','burst'),
 'cs':('CS','#2EE6B0','#00795F',SIL,MINT,'#005A48','#19E0A8','support_agent','round'),
 'superadmin':('Super Admin','#FF5C6E','#A1002E',GOLD,GOLD,'#6E0020','#FFD54F','security','shield'),
 'admin':('Admin','#FF6FB0','#C2116B',ROSE,ROSE,'#8C0A4C','#FF4FA6','shield','shield'),
 'agency':('Agency','#22D3EE','#04718E',SIL,ICE,'#045069','#1FD0FF','apartment','hexa'),
 'supervisor':('Supervisor','#7C8CFF','#2B2FB0',SIL,LILAC,'#1D1F80','#8B7BFF','visibility','round'),
 'coowner':('Co-Owner','#FF8A3D','#C22B00',GOLD,GOLD,'#7E1600','#FF5252','handshake','burst'),
 'supermanager':('Super Manager','#C86BFF','#5E10B8',ROSE,LILAC,'#420A86','#FF9CF3','manage_accounts','flower'),
 'moderator':('Moderator','#5FDB5A','#12752F',SIL,MINT,'#0B5321','#A6F03A','gavel','hexa'),
 'superreseller':('Super Reseller','#FFB020','#D65A00',ROSE,GOLD,'#8F3300','#FF6F61','store','flower'),
 'vipreseller':('VIP Reseller','#4FC3FF','#6A2BE0',ICE,ICE,'#3B1599','#59D0FF','diamond','gem'),
 'subreseller':('Sub Reseller','#B7DB3A','#4F7D0A',SIL,PEARL,'#355706','#C8F03A','shopping_bag','round'),
 'superagency':('Super Agency','#1FE0C8','#0A5FA8',GOLD,MINT,'#063F78','#1FF0D0','domain','gem'),
 'superhost':('Super Host','#FF7A8A','#B4148C',ROSE,ROSE,'#7C0C63','#FF6FD0','mic_external_on','heart'),
}
CP=dict(l.split() for l in open(HERE+'/icons.txt') if l.strip())
def lin(h):
    if not isinstance(h,str): return (*h,1)
    c=[int(h[i:i+2],16)/255 for i in (1,3,5)]
    return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)+(1,)
def metal(c,r=.2):
    m=bpy.data.materials.new('m');m.use_nodes=True;p=m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value=lin(c);p.inputs['Metallic'].default_value=1;p.inputs['Roughness'].default_value=r;return m
def enamel(hi,lo,h=.8,glow=.2):
    m=bpy.data.materials.new('e');m.use_nodes=True;t=m.node_tree;n=t.nodes;p=n['Principled BSDF']
    g=n.new('ShaderNodeNewGeometry');s=n.new('ShaderNodeSeparateXYZ');mr=n.new('ShaderNodeMapRange');cr=n.new('ShaderNodeValToRGB')
    mr.inputs[1].default_value=-h;mr.inputs[2].default_value=h*1.1
    cr.color_ramp.elements[0].color=lin(lo);cr.color_ramp.elements[1].color=lin(hi)
    t.links.new(g.outputs['Position'],s.inputs[0]);t.links.new(s.outputs['Y'],mr.inputs[0]);t.links.new(mr.outputs[0],cr.inputs[0])
    t.links.new(cr.outputs[0],p.inputs['Base Color']);t.links.new(cr.outputs[0],p.inputs['Emission Color'])
    p.inputs['Emission Strength'].default_value=glow;p.inputs['Roughness'].default_value=.25
    p.inputs['Coat Weight'].default_value=1;p.inputs['Coat Roughness'].default_value=.04;return m
def white():
    m=bpy.data.materials.new('w');m.use_nodes=True;p=m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value=(1,1,1,1);p.inputs['Emission Color'].default_value=(1,.98,.94,1);p.inputs['Emission Strength'].default_value=.55;p.inputs['Roughness'].default_value=.3;return m
def poly(pts,z,ext,bev,mat,smooth=6):
    cu=bpy.data.curves.new('c','CURVE');cu.dimensions='2D';cu.fill_mode='BOTH';s=cu.splines.new('POLY');s.points.add(len(pts)-1)
    for i,(x,y) in enumerate(pts): s.points[i].co=(x,y,0,1)
    s.use_cyclic_u=True;cu.extrude=ext;cu.bevel_depth=bev;cu.bevel_resolution=smooth;cu.offset=-bev
    o=bpy.data.objects.new('o',cu);o.location.z=z;cu.materials.append(mat);bpy.context.collection.objects.link(o);return o
def rrect(x0,x1,h,n=40):
    r=h;return [(x1-r+r*math.cos(a),r*math.sin(a)) for a in [math.pi*(i/n-.5) for i in range(n+1)]]+[(x0+r+r*math.cos(a),r*math.sin(a)) for a in [math.pi*(i/n+.5) for i in range(n+1)]]
def soft(P,n,k):
    # n points evenly along the outline, then corners rounded: sharp ones tear the bevelled edge
    L=[0]
    for i in range(len(P)): L.append(L[-1]+math.dist(P[i],P[(i+1)%len(P)]))
    Q=[];j=0
    for i in range(n):
        d=L[-1]*i/n
        while L[j+1]<d: j+=1
        t=(d-L[j])/max(L[j+1]-L[j],1e-9);p,q=P[j],P[(j+1)%len(P)];Q.append((p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t))
    for _ in range(k): Q=[((Q[i-1][0]+2*Q[i][0]+Q[(i+1)%n][0])/4,(Q[i-1][1]+2*Q[i][1]+Q[(i+1)%n][1])/4) for i in range(n)]
    return Q
def shape(k,r,cx,n=144):
    P=[]
    if k=='shield':
        P=[(0,1.12),(-.42,.93),(-.98,.88),(-.98,.05),(-.80,-.48),(-.45,-.88),(0,-1.16),(.45,-.88),(.80,-.48),(.98,.05),(.98,.88),(.42,.93)]
        return soft([(cx+x*r,y*r) for x,y in P],160,14)
    if k=='heart':
        for i in range(200):
            t=-2*math.pi*i/200;x=16*math.sin(t)**3;y=13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t)
            P.append((cx+x/15.4*r,(y+2.4)/14.6*r))
        return soft(P,160,34)
    for i in range(n):
        a=2*math.pi*i/n+math.pi/2
        if k=='burst': q=r*(1+.055*math.cos(12*a))
        elif k=='flower': q=r*(.94+.105*abs(math.sin(4*a)))
        elif k=='hexa': q=min(r*1.09*math.cos(math.pi/6)/math.cos(((a-math.pi/2)%(math.pi/3))-math.pi/6),r*1.05)
        elif k=='gem': q=r*1.06*math.cos(math.pi/8)/math.cos(((a-math.pi/8)%(math.pi/4))-math.pi/8)
        else: q=r
        P.append((cx+q*math.cos(a),q*math.sin(a)))
    return P
def text(s,font,size,mat,x,y,z,ext=.05,bev=.012,center=False):
    c=bpy.data.curves.new('t','FONT');c.body=s;c.font=bpy.data.fonts.load(HERE+'/'+font);c.size=size;c.extrude=ext;c.bevel_depth=bev;c.bevel_resolution=2;c.offset=-bev*.9;c.space_character=1.03
    c.align_x='CENTER' if center else 'LEFT';c.materials.append(mat);o=bpy.data.objects.new('t',c);bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    bb=[v[:] for v in o.bound_box];x0=min(v[0] for v in bb);x1=max(v[0] for v in bb);y0=min(v[1] for v in bb);y1=max(v[1] for v in bb)
    o.location=(x-(x0+x1)/2 if center else x-x0, y-(y0+y1)/2 if center else y, z);return o,x1-x0
def gem(x,y,r,col,rim):
    poly(shape('gem',r*1.35,x) if y==0 else [(px,py+y) for px,py in shape('gem',r*1.35,x)],.36,.05,.04,rim)
    bpy.ops.mesh.primitive_cone_add(vertices=8,radius1=r,radius2=r*.55,depth=r*.8,location=(x,y,.42+r*.4));o=bpy.context.object
    m=enamel(col,tuple(x*.55 for x in lin(col)[:3]),glow=.15);m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.05;o.data.materials.append(m)
def light(loc,size,e,col=(1,1,1),sy=None):
    l=bpy.data.lights.new('l','AREA');l.energy=e;l.size=size;l.color=col
    if sy: l.shape='RECTANGLE';l.size_y=sy
    o=bpy.data.objects.new('l',l);o.location=loc;bpy.context.collection.objects.link(o)
    from mathutils import Vector
    o.rotation_euler=(Vector((loc[0]*.6,0,0))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
def make(slug,out,H=192):
    t,hi,lo,rim,mrim,mcol,gcol,ic,sh=B[slug]
    bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
    R=1.22;cx=R+.12
    w=white();o,tw=text(t,'Poppins-ExtraBold.ttf',1.36,w,cx+R+.14,-.31,.52)
    W=cx+R+.16+tw+.62
    rm=metal(rim,.18);mm=metal(mrim,.16)
    x0=cx-.9
    poly(rrect(x0,W,1.0),0,.12,.10,rm)
    poly(rrect(x0+.1,W-.13,.87),.17,.05,.03,metal(tuple(c*.45 for c in rim),.35))
    poly(rrect(x0+.1,W-.18,.82),.24,.06,.16,enamel(hi,lo),10)
    # glass highlight along the upper half
    poly(shape(sh,R,cx),.24,.16,.12,mm)
    poly(shape(sh,R*.86,cx),.45,.02,.03,metal(tuple(c*.4 for c in mrim),.35))
    poly(shape(sh,R*.81,cx),.50,.04,.14,enamel(hi,mcol,1.0,.3),10)
    text(chr(int(CP[ic],16)),'MaterialIcons-Regular.otf',1.42 if sh!='heart' else 1.2,w,cx,.0 if sh!='heart' else .08,.72,.05,.015,True)
    gem(W-.02,0,.17,gcol,rm);gem((cx+R+W)/2,.97,.13,gcol,rm);gem((cx+R+W)/2,-.97,.10,gcol,rm)
    light((W*.3,5,5),W,330,(1,1,1),1.4);light((W*.7,-5,4),W,120,(.85,.9,1),1.2);light((-4,1,4),3,160,(1,.95,.9));light((W+4,1,4),3,160)
    # studio sky with bright and dark bands: that is what makes metal and glass look real
    wd=bpy.data.worlds.new('w');S.world=wd;wd.use_nodes=True;t=wd.node_tree;n=t.nodes;bg=n['Background']
    tc=n.new('ShaderNodeTexCoord');sp=n.new('ShaderNodeSeparateXYZ');mr=n.new('ShaderNodeMapRange');cr=n.new('ShaderNodeValToRGB')
    mr.inputs[1].default_value=-1;mr.inputs[2].default_value=1
    e=cr.color_ramp.elements;e[0].position=0;e[0].color=(.10,.11,.18,1);e[1].position=1;e[1].color=(1,1,1,1)
    for q,v in ((.22,.75),(.34,.16),(.47,.45),(.56,1.25),(.66,1.1),(.74,.22),(.86,1.5)): x=e.new(q);x.color=(v,v,v*1.06,1)
    t.links.new(tc.outputs['Generated'],sp.inputs[0]);t.links.new(sp.outputs['Y'],mr.inputs[0]);t.links.new(mr.outputs[0],cr.inputs[0]);t.links.new(cr.outputs[0],bg.inputs[0]);bg.inputs[1].default_value=.72
    VH=2.86;x1=W+.30;xa=-.06;VW=x1-xa
    c=bpy.data.cameras.new('c');c.type='ORTHO';c.ortho_scale=max(VW,VH);co=bpy.data.objects.new('c',c);co.location=((x1+xa)/2,0,10);bpy.context.collection.objects.link(co);S.camera=co
    r=S.render;r.engine='CYCLES';S.cycles.samples=48;S.cycles.use_denoising=True;r.film_transparent=True;r.resolution_y=H;r.resolution_x=round(H*VW/VH);r.resolution_percentage=100
    S.view_settings.view_transform='Standard';r.image_settings.file_format='PNG';r.image_settings.color_mode='RGBA';r.threads_mode='FIXED';r.threads=2
    r.filepath=out+'/roleb_'+slug+'.png';bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    os.makedirs(sys.argv[1],exist_ok=True)
    for s in sys.argv[2:] or B: make(s,os.path.abspath(sys.argv[1]))

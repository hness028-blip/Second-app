# our own film: an old cream car (no maker) full of roses drives into the sunset, the roses fly up and become a heart
from lib import *
import random
T=9.
SPEED=7.;CH=3.0;HZ=470          # camera height, horizon line on the 1200 screen
CARD=11.2                       # car's tail from the camera
HX,HD,HY=270,14.,262            # middle of the heart on the screen, distance
def P3(x,y,d):return Vector(((x-W/2)*d/FOC,d,CH+(HZ-y)*d/FOC))
def rosemat(n,c,c2,ek=.0):
    m=mat(n,c,.48,0,Sheen_Weight=.15,Sheen_Roughness=.5,Subsurface_Weight=.12,Subsurface_Scale=.04,Specular_IOR_Level=.25)
    N=m.node_tree.nodes;L=m.node_tree.links;b=N['Principled BSDF'];oi=N.new('ShaderNodeObjectInfo');at_=N.new('ShaderNodeAttribute');at_.attribute_name='dep'
    mx=N.new('ShaderNodeMix');mx.data_type='RGBA';mx.inputs[6].default_value=(*[x*.22 for x in c],1);mx.inputs[7].default_value=(*c2,1);L.new(at_.outputs['Fac'],mx.inputs[0])
    hs=N.new('ShaderNodeHueSaturation');mr=N.new('ShaderNodeMapRange');mr.inputs[3].default_value=.72;mr.inputs[4].default_value=1.3;L.new(oi.outputs['Random'],mr.inputs[0]);L.new(mr.outputs[0],hs.inputs['Value']);L.new(mx.outputs[2],hs.inputs['Color']);L.new(hs.outputs[0],b.inputs['Base Color'])
    L.new(hs.outputs[0],b.inputs['Emission Color']);b.inputs['Emission Strength'].default_value=ek
    return m
def rose(name,mr,mg,np_=34,g=7,stem=0.):
    """open rose, bloom looks up (z), radius about 1"""
    V=[];F=[];D=[];R=random.Random(5)
    for k in range(np_):
        q=k/(np_-1);a0=k*2.39996+R.uniform(-.1,.1);r=.035+.66*q**1.05;h=1.06-.50*q**1.3;wd=1.9-.95*q**.6;op=-.16*(1-q)**2+.60*q**2.0;base=len(V)
        for i in range(g+1):
            v=i/g
            for j in range(g+1):
                u=2*j/g-1;w=wd*(math.sin(min(1,.18+v*.95)*pi/2))*(1-.30*max(0,v-.65)/.35*abs(u)**2);a=a0+u*w
                rr=r*(.35+.65*math.sin(min(1,v*1.25)*pi/2))+op*v**2.4*.62+.02*math.sin(u*5+k)*v+.05*q*(1-u*u)*v
                z=h*v**(.85)-op*.42*max(0,v-.62)**1.3*2.1-.05*abs(u)**3*v
                V.append((rr*cos(a),rr*sin(a),z-.25));D.append(min(1,.02+.18*q+.95*v**3))
        for i in range(g):
            for j in range(g):b=base+i*(g+1)+j;F.append((b,b+1,b+g+2,b+g+1))
    b=len(V);A=10
    for i in range(6):
        e=i/5*pi*.5
        for j in range(A):V.append((.50*cos(e)*cos(j*2*pi/A),.50*cos(e)*sin(j*2*pi/A),-.22+.62*sin(e)));D.append(.06)
    for i in range(5):
        for j in range(A):k2=(j+1)%A;F.append((b+i*A+j,b+i*A+k2,b+(i+1)*A+k2,b+(i+1)*A+j))
    n1=len(F)
    def leaf(a,l,w,z0,drop,d):
        b=len(V);n=5
        for i in range(n+1):
            v=i/n
            for j in(-1,0,1):x=.25+l*v;y=j*w*math.sin(pi*min(1,v*.93+.05))**.8;V.append((x*cos(a)-y*sin(a),x*sin(a)+y*cos(a),z0-drop*v*v+.10*abs(j)*w));D.append(d+.3*v)
        for i in range(n):
            for j in(0,1):c=b+i*3+j;F.append((c,c+1,c+4,c+3))
    for i in range(5):leaf(i*2*pi/5,.75,.16,-.22,.25,.3)
    if stem:
        for i in range(3):leaf(i*2.2+.4,1.05,.30,-.7-.5*i,.1,.35)
        b=len(V);A=6
        for i in range(7):
            v=i/6
            for j in range(A):V.append((.07*cos(j*2*pi/A)+.25*v*v,.07*sin(j*2*pi/A),-.2-stem*v));D.append(.4)
        for i in range(6):
            for j in range(A):k2=(j+1)%A;F.append((b+i*A+j,b+i*A+k2,b+(i+1)*A+k2,b+(i+1)*A+j))
    me=bpy.data.meshes.new(name);me.from_pydata(V,[],F);at_=me.attributes.new('dep','FLOAT','POINT');at_.data.foreach_set('value',D);o=obj(name,me,[mr,mg]);me.shade_smooth()
    for i,p in enumerate(me.polygons):p.material_index=int(i>=n1)
    o.hide_render=True;return o
def car():
    cream=mat('cream',(.80,.66,.47),.22,0,Coat_Weight=1.,Coat_Roughness=.03);ch=mat('chrome',(.92,.92,.94),.06,1.);blk=mat('tyre',(.012,.012,.013),.6);red=mat('lens',(.75,.0,.01),.08,0,emit=(1,.02,.01),ek=1.6,Coat_Weight=1.);dk=mat('dk',(.02,.015,.012),.5);wh=mat('ww',(.85,.83,.78),.5);pl=mat('plate',(.93,.9,.82),.35);lea=mat('lea',(.35,.03,.035),.5)
    O=[];n=72;A=np.linspace(0,2*pi,n,endpoint=False)
    def sec(y,w,z0,z1,e=4.2):
        c=(z0+z1)/2;h=(z1-z0)/2;r=[]
        for a in A:
            x=abs(cos(a))**(2/e)*np.sign(cos(a))*w;z=abs(sin(a))**(2/e)*np.sign(sin(a))*h;x*=1-.06*max(0,z/h)**2;r.append((x,y,c+z))
        return r
    S_=[(-.10,.30,.55,.80),(-.095,.60,.47,.90),(-.06,.80,.40,.965),(.0,.875,.36,1.0),(.12,.915,.33,1.03),(.4,.94,.31,1.05),(1.2,.955,.30,1.07),(2.4,.96,.30,1.07),(3.6,.94,.30,1.02),(4.3,.88,.33,.96),(4.6,.6,.4,.85)]
    O.append(mesh('body',*loft([sec(*s) for s in S_]),cream,180))
    for s in(1,-1):
        # wing with the long fin, ends in a tall lamp
        R=[]
        for y,r,z in((-.17,.075,.93),(-.15,.105,.93),(-.05,.125,.935),(.3,.135,.96),(1.,.135,.975),(2.,.12,.965),(3.2,.08,.93)):R.append([(s*.83+r*.85*cos(a),y,z+r*1.5*sin(a)) for a in A[::3]])
        O.append(mesh('fin',*loft(R),cream,60))
        O.append(ball('lamp',(s*.83,-.165,.945),.085,red,(.85,.55,1.45),24));O.append(tube('lr',[(s*.83+.080*cos(a),-.165,.945+.132*sin(a)) for a in np.linspace(0,2*pi,28,endpoint=False)],.015,ch,8,True))
        O.append(ball('rv',(s*.83,-.15,.735),.05,mat('rv',(.9,.9,.85),.05,emit=(1,.9,.7),ek=.5),(1,.5,1),16));O.append(tube('rr',[(s*.83+.055*cos(a),-.16,.735+.055*sin(a)) for a in np.linspace(0,2*pi,20,endpoint=False)],.010,ch,8,True))
        O.append(tube('side',[(s*.965,y,.72) for y in np.linspace(.15,4.2,12)],.016,ch,8))
        # over-riders and exhaust
        O.append(rbox('ov',(s*.42,-.29,.50),(.085,.13,.25),ch,.035));t=lathe('ex',[(.032,0),(.036,-.02),(.036,.3)],ch,20,35,(False,True));t.rotation_euler=(-pi/2,0,0);t.location=(s*.55,-.17,.27);O.append(t)
        for y in(.95,3.7):
            w=lathe('w',[(.16,-.11),(.28,-.115),(.335,-.085),(.345,0),(.335,.085),(.28,.115),(.16,.11)],blk,48);w.rotation_euler=(0,pi/2,0);w.location=(s*.76,y,.345);O.append(w)
            w=lathe('ww',[(.20,.116),(.275,.120),(.20,.124)],wh,48);w.rotation_euler=(0,s*pi/2,0);w.location=(s*.76,y,.345);O.append(w)
    # bumper: a bent chrome bar, wraps round the corners
    X=np.linspace(-1,1,41);bp=[(.99*x,-.27+.42*abs(x)**7+.05*x*x,.47) for x in X]
    O.append(tube('bump',bp,.055,ch,16,False,1.55));O.append(tube('bump2',[(x*.985,y+.01,.35) for x,y,_ in bp],.026,ch,12))
    # boot lid line, handle, plate, trim under the lid
    lid=[(.62*cos(a)*abs(cos(a))**-.55 if abs(cos(a))>1e-3 else 0,-.101+.0*a,.79+.155*sin(a)*abs(sin(a))**-.5 if abs(sin(a))>1e-3 else .79) for a in np.linspace(0,2*pi,80,endpoint=False)]
    O.append(tube('trim',[(x,-.085+.10*abs(x)**4,.665) for x in np.linspace(-.72,.72,24)],.012,ch,8))
    O.append(tube('hd',[(-.15,-.11,.86),(-.11,-.15,.865),(.11,-.15,.865),(.15,-.11,.86)],.014,ch,10));h=heart('bh',ch,.35,50,6);h.scale=(.042,)*3;h.location=(0,-.155,.915);O.append(h)
    O.append(rbox('pf',(0,-.135,.755),(.40,.03,.135),ch,.012));O.append(rbox('pl',(0,-.150,.755),(.375,.02,.112),pl,.008))
    c=text('LOVE',mat('pt',(.45,.0,.02),.4),.115,.004,.0008);c.location=(0,-.163,.755);O.append(c)
    O.append(rbox('tub',(0,1.75,1.03),(1.50,3.0,.10),lea,.04))
    return group(O,'CAR')
def build():
    S=bpy.context.scene;cam=S.camera;cam.location=(0,0,CH);cam.data.shift_y=(HZ-600)/1200*1.0
    S.cycles.max_bounces=5;S.cycles.diffuse_bounces=2;S.cycles.glossy_bounces=3;S.render.film_transparent=True
    E=env(warm=(1,.66,.34),cool=(1.,.62,.55),floor=(.34,.20,.12),amb=.34,sky=(1.,.76,.58));world(E,.55)
    red=rosemat('r1',(.55,.0,.008),(.72,.004,.012),.0);pk=rosemat('r2',(.85,.25,.28),(.95,.52,.52),.03);wh=rosemat('r3',(.85,.66,.50),(.95,.88,.78),.02);gr=mat('leaf',(.035,.13,.022),.42,0,col2=(.07,.22,.04),Coat_Weight=.25,Subsurface_Weight=.1)
    hot=rosemat('r4',(.60,.0,.008),(.86,.004,.016),.10)
    RO=rose('R',red,gr);PK=rose('K',pk,gr);WH=rose('H',wh,gr);HR=rose('HR',hot,gr);SR=rose('S',red,gr,26,6,3.4);LO=rose('L',red,gr,14,4);LP=rose('LP',pk,gr,14,4);LW=rose('LW',wh,gr,14,4)
    rg=random.Random(3)
    def put(o,par,p,dr,s,spin=None):
        i=inst(o,par);q=Vector(dr).to_track_quat('Z','Y');i.rotation_mode='QUATERNION';i.rotation_quaternion=q@Euler((0,0,rg.random()*6.28)).to_quaternion();i.location=p;i.scale=(s,)*3;return i
    # road, verge, fields
    road=mat('road',(.014,.013,.016),.26,0,bump=.15,col2=(.028,.026,.028),ns=14.,Coat_Weight=.35,Coat_Roughness=.18);line=mat('ln',(.85,.50,.06),.5);wl=mat('wl',(.8,.76,.68),.5);grass=mat('gs',(.06,.085,.014),.9,0,col2=(.26,.17,.035),ns=.35)
    def quad(x0,x1,y0,y1,z,m):return mesh('q',[(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)],[(0,1,2,3)],m,None,0)
    quad(-900,900,2,1900,-.03,grass);quad(-2.75,2.75,2,1900,0,road)
    for s in(1,-1):quad(s*.10-.045,s*.10+.045,2,1900,.006,line);quad(s*2.5-.05,s*2.5+.05,2,1900,.006,wl)
    # rolling rows: one tile of 12 m, repeated, moves towards us
    TL=12.;row=[]
    tile=[]
    for s in(1,-1):
        for k in range(330):
            y=rg.random()*TL;u=rg.random();a=rg.uniform(-.2,pi*.92);x=s*(3.75-.72*cos(a)+ (.5*u));z=.10+.86*max(0,sin(a))*(.8+.3*math.sin(y*pi/3+s)**2);o=rg.choices((LO,LP,LW),(6,2.2,1.6))[0];tile.append((o,(x,y,z),(-s*cos(a)*.7+rg.uniform(-.3,.3),-.55+rg.uniform(-.3,.3),.35+sin(a)),rg.uniform(.13,.21)))
    bush=mat('bush',(.018,.055,.012),.8,bump=1.,ns=9.)
    col=bpy.data.collections.new('tile');
    for o,p,d,s in tile:
        i=put(o,None,p,d,s);bpy.context.collection.objects.unlink(i);col.objects.link(i)
    for s in(1,-1):
        b=tube('bk',[(s*3.95,y,.36+.07*math.sin(y*pi/3+s)) for y in np.linspace(0,TL,25)],[.66]*25,bush,14);bpy.context.collection.objects.unlink(b);col.objects.link(b)
    for k in range(46):  # petals and loose blooms on the road edge
        x=rg.choice((1,-1))*rg.uniform(1.5,3.1);i=put(LO,None,(x,rg.random()*TL,.03),(rg.uniform(-.6,.6),rg.uniform(-.6,.6),1),rg.uniform(.04,.085));bpy.context.collection.objects.unlink(i);col.objects.link(i)
    for s in(1,-1):
        for q in range(5):
            for k in range(46):y=rg.random()*TL;i=put(rg.choice((LO,LO,LP)),None,(s*(6.2+q*2.3+rg.uniform(-.35,.35)),y,.22+rg.uniform(-.1,.15)),(rg.uniform(-.4,.4),-.6,1),rg.uniform(.15,.23));bpy.context.collection.objects.unlink(i);col.objects.link(i)
            b=tube('bk',[(s*(6.2+q*2.3),y,.02) for y in(0,TL/2,TL)],.42,bush,10);bpy.context.collection.objects.unlink(b);col.objects.link(b)
    TILES=[]
    for k in range(9):e=bpy.data.objects.new('tl',None);e.instance_type='COLLECTION';e.instance_collection=col;bpy.context.collection.objects.link(e);TILES.append(e)
    # the car and its load
    C=car();bed=[]
    N=300
    for k in range(N):
        u=(k+.5)/N;el=math.asin(u**.9);az=k*2.39996;x,y,z=cos(el)*cos(az),cos(el)*sin(az),sin(el)
        if y>.55:continue
        p=(x*.92,1.45+y*1.30,1.05+z*1.02);o=rg.choices((RO,PK,WH),(9,1.1,.5) if z>.28 else (3,2.6,2.))[0];d=Vector((x/.9,y/1.3,z*1.05+.12));bed.append((put(o,C,(0,0,0),d,rg.uniform(.135,.19)),Vector(p),z,rg.random()))
    for k in range(60):
        el=rg.uniform(.05,1.4);az=rg.uniform(pi,2*pi);x,y,z=cos(el)*cos(az),cos(el)*sin(az),sin(el);i=put(SR,C,(0,0,0),(x,y*.8,z+.3),rg.uniform(.10,.14));bed.append((i,Vector((x*1.06,1.45+y*1.42,1.05+z*1.22)),z,rg.random()))
    # the heart: two rows round the edge, every bloom flies up from the car
    c=hc(400);cl=np.concatenate([c,c[:1]]);L=np.concatenate([[0],np.cumsum(np.hypot(*np.diff(cl,axis=0).T))]);Hs=1.62;HP=[];cen=np.array([0,.02])
    for sc,n,sz,dy in((1.0,46,.155,0),(.865,38,.145,-.10),(1.09,40,.11,.10)):
        for k in range(n):
            l=(k+.5*(sc<.95))/n*L[-1];p=np.array([np.interp(l,L,cl[:,0]),np.interp(l,L,cl[:,1])]);p=cen+(p-cen)*sc;HP.append((p*Hs,dy,sz*rg.uniform(.92,1.12),l/L[-1]))
    HG=group([],'HG');FL=[]
    for p,dy,sz,l in HP:
        a=min(l,1-l)*2   # the point of the heart is ready first
        t0=.9+(1-a)*2.1+rg.uniform(0,.55);d=Vector((p[0]*.16,-1,p[1]*.10+.12));i=put(HR,None,(0,0,0),d,sz);FL.append((i,Vector((p[0],dy,p[1])),sz,t0,rg.uniform(1.15,1.5),rg,i.rotation_quaternion.copy(),Vector((rg.uniform(-.7,.7),rg.uniform(.6,2.0),0)),rg.uniform(-1,1),rg.random()*6))
    vel=heart('vh',mat('vh',(.16,.0,.012),.75,0,Sheen_Weight=1.,Sheen_Tint=(1,.15,.2,1),emit=(.5,0,.02),ek=.16),.28,110,12)
    # loose stems that only rise and fall away
    EX=[]
    for k in range(46):i=put(SR if k%3 else PK,None,(0,0,0),(0,0,1),.11);i.rotation_mode='XYZ';EX.append((i,rg.uniform(1.0,6.6),rg.uniform(-1,1),rg.uniform(0,1),rg.uniform(2.6,3.9),rg.random()*6))
    tg=mat('tg',(1.,.62,.20),.22,1.,emit=(1,.50,.10),ek=1.1,Coat_Weight=1.);tr=mat('tr',(.30,.0,.02),.3,.3)
    TX=[]
    for w,x,z in(('I',-.80,.42),('Love',.20,.42),('You',0,-.30)):
        g=[]
        for m,off,y in((tg,0,0),(tr,.035,.10)):
            cu=bpy.data.curves.new('T','FONT');cu.body=w;cu.font=bpy.data.fonts.load('/tmp/g/fnt/lobster.ttf');cu.align_x='CENTER';cu.align_y='CENTER';cu.extrude=.05;cu.bevel_depth=.022;cu.bevel_resolution=2;cu.offset=off;cu.size=.98;o=bpy.data.objects.new('T',cu);bpy.context.collection.objects.link(o);cu.materials.append(m);o.rotation_euler=(pi/2,0,0);o.location=(0,y,0);g.append(o)
        TX.append((group(g),Vector((x,-.42,z))))
    light('SUN',(0,0,0),(-.45,-1.,-.33),6.5,(1,.56,.26));light('AREA',(2.5,2.,6.5),(0,13,1.2),420,(1,.84,.70),5);light('AREA',(-4,5,3.5),(0,13,1.),170,(1,.55,.5),3)
    gl=light('POINT',P3(HX,HY,HD-1.6),(0,0,0),0,(1,.22,.16),1.2)
    c0=P3(HX,HY,HD)
    def go(t):
        for k,e in enumerate(TILES):e.location=(0,2+(k*TL-(SPEED*t))%(len(TILES)*TL)-TL,0)
        cy=CARD-1.6*(1-ss(t,0,1.6))+1.1*ss(t,6.5,9);C.location=(.05*sin(t*.9),cy,.012*sin(t*9)+.008*sin(t*13.7));C.rotation_euler=(rad(.25)*sin(t*7.3),rad(.5)*sin(t*2.3),rad(.5)*sin(t*.9+1.2))
        sink=ss(t,1.2,5.)*.34
        for i,p,z,r in bed:i.location=(p.x*(1-.05*sink)+.010*sin(t*6+r*30),p.y,1.05+(p.z-1.05)*(1-sink)+.014*sin(t*8+r*40))
        bt=1+sum(.05*math.exp(-((t-c)/.10)**2)+.03*math.exp(-((t-c-.22)/.10)**2) for c in(5.3,6.3,7.3,8.2));fl=Vector((0,0,.05*sin(t*1.5)))
        for i,p,sz,t0,du,_,q0,arc,sp,ph in FL:
            u=(t-t0)/du;i.hide_render=bool(u<=0)
            if u<=0:continue
            u=min(1,u);e=u*u*(3-2*u);tgt=c0+fl+p*bt;src=Vector((arc.x*.9,cy+1.2+arc.y*.25,1.75));m=src.lerp(tgt,.45)+Vector((arc.x*2.1,-arc.y*1.1,.9))
            i.location=src*(1-e)**2+m*2*e*(1-e)+tgt*e*e;k=(1-e)**1.2;i.rotation_quaternion=Euler((sp*5*k,sp*4*k+.06*sin(t*3+ph),ph*k)).to_quaternion()@q0;i.scale=(sz*(.72+.28*e)*min(1,u*7)*(1+.18*math.exp(-((t-t0-du)/.12)**2)),)*3
        v=ss(t,2.9,4.3);vel.hide_render=bool(v<.02);vel.location=c0+fl+Vector((0,.12,0));vel.scale=(Hs*.90*bt*max(v,.01),)*3
        for i,t0,x,d,h,ph in EX:
            g=t-t0;on=0<g<2.5;i.hide_render=bool(not on)
            if on:i.location=(x*(.35+g*.85),cy+.9-g*1.3*d-g*.5,1.7+h*g-2.35*g*g);i.rotation_euler=(ph+g*3*x,g*2.4*(d-.5),ph*2+g*2);i.scale=(.115*min(1,g*6),)*3
        for n,(e,p) in enumerate(TX):
            g=t-4.25-n*.32;hide(e,g<=0)
            if g>0:s=1-math.exp(-g*5)*cos(g*10);pose(e,c0+fl+p*bt,(rad(3)*sin(t*1.6+n),0,rad(6)*sin(t*1.3)),max(.01,s)*bt)
        gl.data.energy=90*ss(t,1.8,4.)*(1+(bt-1)*9);return True
    return go

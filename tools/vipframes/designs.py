from lib import *
E_=dict(red=(.75,.015,.02),pur=(.32,.03,.85),blue=(.02,.12,.85),cyan=(.03,.55,.9),green=(.01,.50,.16),pink=(.95,.10,.42),orange=(1,.22,.02),black=(.03,.02,.05),white=(.85,.88,1),amber=(1,.42,.03),teal=(.0,.5,.45))
en=lambda n:enamel(n,E_[n]); gm=lambda n:gemm(n,E_[n])
def upw(R,p0,p1,n,L,W,m,inlay,out=(40,30),bend=.7,z=0,wig=.05,peak=.62):
    if L>.6: L*=1.16; out=(out[0]-2,out[1]+16); bend*=.62; p1-=6
    for fl in(1,-1):
        for i in range(n):
            t=i/(n-1); p=math.radians(p0+(p1-p0)*t); l=L*(1-.42*abs(t-peak)/max(peak,1-peak)); d=math.radians(out[0]+(out[1]-out[0])*t)
            o=blade(l,W*(.8+.2*l/L),m,(R*math.cos(p),R*math.sin(p),z+.016*(n-i)),p-d,bend,h=W*.7,flip=fl,inlay=inlay); o['wig']=wig*(.7+.6*t); o['ph']=t*1.6
def dark(face):
    n=face.name+'_d'
    if n in MAT: return MAT[n]
    c=face.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value
    return mat(n,tuple(x*.34 for x in c[:3]),.55,.3,.05,tuple(c[:3]),.3)
def shield(txt,m,face,w=.56,y=-1.46,z=.62,h=.20,tm=None,wingm=None,sz=.31):
    P=[(-w,h*.75),(-w*.80,h),(w*.80,h),(w,h*.75),(w*.93,-h*.35),(w*.45,-h*.95),(0,-h*1.75),(-w*.45,-h*.95),(-w*.93,-h*.35)]
    plate([(x*1.13,yy*1.24) for x,yy in P],m,z-.06,.05,.05,loc=(0,y,0))
    plate([(x*.98,yy*.98) for x,yy in P],dark(face),z+.06,.03,.02,loc=(0,y,0))
    text(txt,tm or mat('txt',(1,.96,.82),0,.4,.75,(1,.95,.80)),(0,y+.0,z+.15),sz,font='/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf',ext=.01,sx=1)
    c=wingm or m
    for f in(1,-1):
        for i,(a,l) in enumerate(((-1.15,.62),(-1.5,.56),(-1.95,.44))): q=blade(l,.10,c,(.50,-1.30-.09*i,z-.16-.03*i),a,.8,shape='flame',flip=f,h=.08); q['wig']=.03; q['ph']=i
    crown((0,-1.16,z+.0),.34,m,gm('red'),face)
def crown(loc,s,m,g1,g2,n=5,parent=None):
    r=empty(loc,parent); r.scale=(s,)*3
    for i in range(n):
        t=(i-(n-1)/2)/((n-1)/2); hgt=.62-.20*abs(t); x=t*.52
        blade(hgt,.13,m,(x,-.02+.05*t*t,.10-.08*abs(t)),-t*.40,0,shape='leaf',parent=r,h=.10,inlay=g2)
        c,sn=math.cos(-t*.40),math.sin(-t*.40); ball((x-sn*(hgt+.03),-.02+hgt*c+.03,.10-.08*abs(t)),.055,g1,r)
    V=[];F=[]
    for i in range(25):
        t=i/12-1
        for a,b in((-.10,.02),(-.07,.14),(0,.10),(.07,.14),(.10,.02)): V.append((t*.60,a+.06*t*t,b+.12-.10*t*t))
    for i in range(24):
        for j in range(4): F.append((i*5+j,(i+1)*5+j,(i+1)*5+j+1,i*5+j+1))
    obj(V,F,m,False,parent=r)
    for x in(-.36,0,.36): gem((x,.01+.06*x*x,.24-.1*abs(x)),.07,.07,g1,None,parent=r)
    return r
def laurel(m,R,a0,a1,n,L,W,z=0,inlay=None,wig=.03,twin=True):
    for fl in(1,-1):
        for i in range(n):
            t=i/(n-1);a=math.radians(a0+(a1-a0)*t); p=(R*math.cos(a),R*math.sin(a),z+.01*i)
            for k in((-.55,.45) if twin else(-.35,)):
                o=blade(L*(1-.35*t),W*(1-.3*t),m,p,a+k,.25*(1 if k>0 else -1),shape='leaf',flip=fl,inlay=inlay); o['wig']=wig;o['ph']=i*.4
def scroll(m,loc,s,flip=1,rot=0,z=0,turns=1.4):
    a=np.linspace(0,turns*2*math.pi,46); r=s*(1-a/a.max()*.86)
    x=r*np.cos(a)-s;y=r*np.sin(a); c,sn=math.cos(rot),math.sin(rot)
    sp=np.stack([x*c-y*sn,x*sn+y*c,0*a],1); w=s*(.17-.11*a/a.max())
    V,F=blade_mesh(sp,w,w*1.2,'round',flip); return obj(V,F,m,True,(loc[0]*flip,loc[1],z+(loc[2] if len(loc)>2 else 0)))
def rim(m,m2,r1=.085,bm=None,n=48,R=1.06,z=.12):
    ring(R,r1,m,z); ring(R+.15,.055,m2,z-.05); 
    if bm: beads(R+.10,n,.034,bm,z+.05)
def star(m,loc,r,parent=None,k=4):
    for i in range(k): blade(r*(1 if i%2==0 else .8),r*.22,m,loc,i*2*math.pi/k,0,shape='horn',h=r*.2,parent=parent)
def crystals(ms,cent,n,a0,a1,L,W,R,z=0,wig=0):
    for fl in(1,-1):
        for i in range(n):
            a=math.radians(a0+(a1-a0)*i/max(1,n-1)); l=L*(.72+.28*math.sin(i*2.4+1)); o=crystal((cent[0]+R*math.sin(a),cent[1]+R*math.cos(a),z-.02*(i%3)),l,W*(.8+.3*((i*7)%3)/2),ms[i%len(ms)],-a+.12*math.sin(i*5),fl)
            if wig:o['wig']=wig;o['ph']=i*.7
G=lambda:metal('gold');DG=lambda:metal('dgold')
def flames_of(*a): return a
# every design returns the list of 2D effects: (kind, x, y, params)
def vip1():
    b,d=metal('bronze'),metal('dbronze'); rim(b,d,bm=metal('pale'),n=40)
    laurel(b,1.27,-72,28,9,.42,.11,.05,wig=.04); gem((0,1.24,.2),.17,.22,gm('amber'),b,pointed=True)
    for f in(1,-1): scroll(b,(.42,1.30,.1),.13,f,.4); gem((1.27*f,.62,.15),.08,.10,gm('amber'),b,pointed=True)
    shield('VIP1',b,en('black')); return [('glow',(1,.5,.15),.5)]
def vip2():
    s,d=metal('silver'),metal('steel'); rim(s,d,bm=gm('green'),n=36)
    upw(1.10,-62,30,9,.70,.12,s,en('green'),(48,34),.7,-.05,.05)
    laurel(s,1.25,-74,-30,5,.44,.12,.12); gem((0,1.26,.22),.18,.24,gm('green'),s,pointed=True)
    for f in(1,-1): blade(.5,.10,s,(.18,1.2,.12),-.95,-.5,shape='leaf',flip=f); blade(.36,.08,s,(.22,1.12,.1),-1.35,-.5,shape='leaf',flip=f)
    shield('VIP2',s,en('green')); return [('glow',(.5,1,.7),.5)]
def vip3():
    g,d=G(),DG(); rim(g,d,bm=metal('silver'),n=44)
    upw(1.10,-66,46,11,.74,.125,g,en('blue'),(50,34),.75,-.05,.05)
    laurel(g,1.25,-74,-22,6,.40,.11,.14); crown((0,1.22,.25),.62,g,gm('blue'),en('blue'))
    shield('VIP3',g,en('blue')); return [('glow',(.35,.6,1),.6)]
def vip4():
    r,d=metal('rose'),metal('drose'); rim(r,d,bm=metal('silver'),n=44)
    crystals([gm('pink'),gemm('pk2',(1,.35,.65)),gm('pink')],(0,0),11,12,138,.80,.12,1.12,-.05)
    for f in(1,-1): scroll(r,(1.18,-.62,.18),.16,f,-1.2); scroll(r,(1.05,.80,.18),.13,f,.6)
    laurel(r,1.24,-74,-40,4,.38,.11,.16); gem((0,1.26,.30),.2,.27,gm('pink'),r,pointed=True)
    shield('VIP4',r,en('pink')); return [('glow',(1,.35,.7),.7),('spark',(1,.7,.9))]
def vip5():
    g,d=G(),DG(); rim(g,d,bm=gm('green'),n=40)
    upw(1.10,-66,50,11,.92,.145,g,en('green'),(54,36),.75,-.10,.06);upw(1.12,-60,36,8,.52,.10,g,en('teal'),(32,22),.7,.12,.05)
    laurel(g,1.24,-74,-46,4,.40,.11,.18); crown((0,1.20,.25),.66,g,gm('green'),en('green'))
    shield('VIP5',g,en('green')); return [('glow',(.3,1,.55),.8),('spark',(.7,1,.8))]
def vip6():
    s,d=metal('silver'),metal('steel'); rim(s,d,bm=gm('pur'),n=40)
    upw(1.10,-68,52,12,.92,.14,s,en('pur'),(54,36),.75,-.10,.06);upw(1.12,-60,40,8,.52,.10,s,None,(30,22),.7,.12,.05)
    laurel(s,1.24,-74,-40,5,.42,.12,.18)
    lion(s,d,glow('ev',(.55,.12,1),7),(0,1.26,.35),.60,mane2=en('pur'))
    for f in(1,-1): gem((1.22*f,-.30,.25),.10,.13,gm('pur'),s,pointed=True)
    shield('VIP6',s,en('pur')); return [('glow',(.7,.4,1),1),('spark',(.85,.7,1)),('bolt',(.75,.5,1),2)]
def vip7():
    g,d=G(),DG(); rim(g,d,bm=gm('red'),n=40)
    upw(1.08,-70,56,13,.98,.145,g,en('red'),(56,36),.75,-.10,.06);upw(1.12,-62,42,9,.56,.105,g,en('orange'),(32,22),.7,.12,.05)
    laurel(g,1.24,-74,-44,4,.42,.12,.2)
    lion(g,d,glow('eo',(1,.4,.03),7),(0,1.26,.35),.64,mane2=en('red'))
    shield('VIP7',g,en('red')); return [('glow',(1,.5,.1),1.1),('fire',[(-1.35,-1.0,.9),(1.35,-1.0,.9)],0),('spark',(1,.8,.4))]
def vip8():
    g,d=G(),DG(); rim(g,d,bm=gm('cyan'),n=40)
    crystals([gm('cyan'),gm('pur'),gm('blue')],(0,0),9,35,130,.95,.12,1.05,-.22)
    upw(1.08,-70,56,13,.98,.145,g,en('blue'),(56,36),.75,-.10,.06);upw(1.12,-62,42,9,.56,.105,metal('silver'),en('cyan'),(32,22),.7,.12,.05)
    laurel(g,1.24,-74,-44,4,.42,.12,.2)
    lion(g,d,glow('ec',(.05,.7,1),7),(0,1.22,.35),.62,mane2=en('blue'),mane=None); crown((0,1.70,.62),.42,g,gm('cyan'),en('pur'))
    shield('VIP8',g,en('blue')); return [('glow',(.35,.7,1),1.2),('bolt',(.4,.8,1),3),('spark',(.7,.95,1))]
def svip1():
    g,d=G(),DG(); rim(g,d,bm=gm('red'),n=32)
    upw(1.10,-66,44,11,.80,.13,g,en('red'),(52,34),.75,-.06,.05)
    laurel(g,1.25,-74,-34,5,.42,.12,.14); crown((0,1.22,.25),.68,g,gm('red'),en('red'))
    shield('SVIP1',g,en('red'),w=.64); return [('glow',(1,.45,.2),.7),('spark',(1,.85,.6))]
def svip2():
    g,d=G(),DG(); rim(g,d,bm=metal('silver'),n=48)
    upw(1.10,-68,50,12,.92,.14,g,en('blue'),(54,36),.75,-.10,.06);upw(1.12,-60,38,8,.52,.10,metal('silver'),en('cyan'),(30,22),.7,.12,.05)
    for f in(1,-1): scroll(g,(.62,1.18,.2),.17,f,.5)
    laurel(g,1.24,-74,-46,4,.42,.12,.18); crown((0,1.22,.28),.74,g,gm('cyan'),en('blue'))
    shield('SVIP2',g,en('blue'),w=.64); return [('glow',(.3,.6,1),.9),('spark',(.7,.9,1))]
def svip3():
    g,d=G(),DG(); rim(g,d,bm=gm('green'),n=44)
    crystals([gm('green'),gm('teal'),gemm('g2',(.3,.95,.45))],(0,0),10,28,132,.98,.125,1.06,-.22)
    upw(1.10,-68,48,12,.84,.14,g,en('green'),(48,34),.75,-.02,.06);upw(1.12,-60,38,8,.50,.10,metal('pale'),en('teal'),(28,20),.7,.14,.05)
    for f in(1,-1): gem((1.20*f,.0,.24),.10,.14,gm('green'),g,pointed=True)
    laurel(g,1.24,-74,-46,4,.42,.12,.2); crown((0,1.22,.30),.78,g,gm('green'),en('green'))
    shield('SVIP3',g,en('green'),w=.64); return [('glow',(.25,1,.5),1),('spark',(.7,1,.8)),('bolt',(.4,1,.6),1)]
def svip4():
    g,d=G(),DG(); p=metal('pale'); rim(g,d,bm=gm('orange'),n=44)
    upw(1.06,-72,64,15,1.12,.155,p,None,(60,38),.8,-.14,.06);upw(1.08,-68,54,12,.78,.125,g,en('orange'),(42,28),.75,.02,.06);upw(1.12,-60,40,8,.46,.10,p,None,(26,20),.7,.18,.05)
    laurel(g,1.24,-74,-50,3,.44,.13,.2)
    r=empty((0,1.18,.3)); crown((0,.02,0),.80,g,gm('orange'),en('orange'),parent=r)
    for f in(1,-1): blade(.75,.10,g,(.40,1.32,.2),-.75,.9,kind='round',shape='horn',flip=f); scroll(g,(.66,1.05,.22),.15,f,.5)
    shield('SVIP4',g,en('red'),w=.64); return [('glow',(1,.55,.15),1.1),('fire',[(-.75,-1.05,.8),(.75,-1.05,.8),(0,1.55,.7)],0),('spark',(1,.85,.5))]
def svip5():
    g,d=G(),DG(); rim(g,d,bm=gm('red'),n=40)
    upw(1.04,-72,66,15,1.16,.16,g,en('red'),(62,40),.8,-.16,.06);upw(1.08,-66,54,12,.80,.125,metal('pale'),en('orange'),(42,28),.75,.02,.06);upw(1.12,-56,40,8,.46,.10,g,en('red'),(26,20),.7,.18,.05)
    for f in(1,-1): r=dragon(g,d,glow('er',(1,.1,.02),7),(1.30*f,-.98,.50),.44,fin=en('red')); r.rotation_euler[2]=.35*f
    dragon(g,d,glow('er',(1,.1,.02),7),(0,1.24,.42),.72,fin=en('red'))
    shield('SVIP5',g,en('red'),w=.64); return [('glow',(1,.35,.08),1.25),('breath',[(0,.86,-90,.75)],0),('fire',[(-1.55,-1.0,.9),(1.55,-1.0,.9)],0),('spark',(1,.75,.4))]
def svip6():
    g,d=G(),DG(); rim(g,d,bm=gm('pur'),n=40)
    crystals([gm('pur'),gemm('p2',(.65,.25,1)),gm('blue')],(0,0),11,20,140,1.05,.12,1.02,-.30)
    upw(1.04,-72,64,14,1.10,.155,g,en('pur'),(60,38),.8,-.12,.06);upw(1.08,-66,50,11,.76,.12,metal('pale'),en('pink'),(40,28),.75,.04,.06);upw(1.12,-56,40,8,.44,.10,g,en('pur'),(26,20),.7,.2,.05)
    for f in(1,-1): gem((1.30*f,-.02,.32),.15,.20,gm('cyan'),g,pointed=True); gem((1.14*f,-.62,.32),.10,.13,gm('pur'),g,pointed=True)
    laurel(g,1.24,-74,-50,3,.44,.13,.22,inlay=en('pur'))
    dragon(g,d,glow('ep',(.7,.15,1),8),(0,1.24,.42),.72,fin=en('pur'),horn=metal('pale'))
    shield('SVIP6',g,en('pur'),w=.64); return [('glow',(.65,.3,1),1.35),('bolt',(.75,.5,1),4),('spark',(.9,.75,1)),('fire',[(-1.1,-1.35,.8),(1.1,-1.35,.8)],1)]
def svip7():
    g,d=G(),DG(); k=metal('black'); rim(g,d,bm=gm('orange'),n=40)
    upw(1.04,-72,66,15,1.16,.16,metal('pale'),en('black'),(62,40),.8,-.16,.06);upw(1.08,-66,54,12,.82,.125,g,en('orange'),(42,28),.75,.02,.06);upw(1.12,-56,40,8,.46,.10,metal('pale'),None,(26,20),.7,.18,.05)
    eo=glow('eo',(1,.35,.02),8)
    for f in(1,-1): r=lion(g,d,eo,(1.24*f,-1.02,.50),.50,nm=(12,13,0)); r.rotation_euler[2]=.25*f; gem((1.32*f,.22,.32),.13,.13,gm('red'),g)
    lion(g,d,eo,(0,1.24,.45),.78,mane2=metal('pale'))
    shield('SVIP7',g,en('black'),w=.64); return [('glow',(1,.55,.1),1.4),('breath',[(0,.92,-90,.8)],0),('fire',[(-1.6,-.55,1.0),(1.6,-.55,1.0),(-.6,1.75,.7),(.6,1.75,.7)],0),('spark',(1,.85,.45))]
def svip8():
    g,d=G(),DG(); s=metal('silver'); rim(g,s,bm=gm('cyan'),n=44)
    crystals([gm('cyan'),gm('pink'),gm('pur'),gm('blue')],(0,0),13,12,146,1.12,.125,1.0,-.34)
    upw(1.04,-72,66,15,1.14,.155,g,en('blue'),(62,40),.8,-.16,.06);upw(1.08,-66,54,12,.82,.125,metal('silver'),en('cyan'),(42,28),.75,.02,.06);upw(1.12,-56,40,8,.46,.10,metal('pale'),en('pink'),(26,20),.7,.18,.05)
    ec=glow('ec',(.05,.75,1),9)
    for f in(1,-1): r=dragon(g,d,ec,(1.30*f,-1.0,.50),.45,fin=en('cyan')); r.rotation_euler[2]=.35*f; gem((1.34*f,.20,.34),.14,.18,gm('pink'),g,pointed=True)
    dragon(s,metal('steel'),ec,(0,1.22,.45),.74,horn=g,fin=en('pur'))
    gem((0,1.72,.86),.10,.15,gm('cyan'),g,pointed=True)
    shield('SVIP8',g,en('blue'),w=.64); return [('glow',(.5,.55,1),1.5),('breath',[(0,.80,-90,.8)],2),('bolt',(.45,.8,1),3),('fire',[(-1.6,-.6,1.0),(1.6,-.6,1.0)],2),('spark',(.85,.95,1))]

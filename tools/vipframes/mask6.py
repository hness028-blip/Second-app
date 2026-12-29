import sys; sys.path.insert(0,'/tmp/b'); from d3 import *
def build():
    g,d,p=gleaf(); red=E3('mred',(.75,.03,.03),.12); hon=mat('honey',(1,.50,.08),.9,.18,.05,None,1); cy=glow('eye6',(.10,.75,1),3.2); dk=mat('mdk',(.05,.01,.02),.5,.4); s=metal('silver')
    A=lambda specs,rim,face,w=0:arcs(specs,rim,face,wig=w)
    ball((0,.02,-.25),.62,d,sc=(1,.95,.45))
    # crest behind the forehead
    for i,(a,L) in enumerate(((0,1.28),(.30,1.16),(.60,1.04),(.92,.95))):
        for f in((1,) if a==0 else (1,-1)): sb(L,.21,g,red if i%2 else hon,(.10*(i>0)+.06*i,.12-.03*i,-.02-.05*i),-a,-.25 if a else 0,f,shape='flame',wig=.02,ph=i)
    A([(.40,.20,-.12,1.35,.20,-1.25,1.15,'horn')],g,p,.015)                      # horns
    A([(.42,.05,-.10,.98,.24,-1.38,.45,'flame'),(.44,-.12,-.14,.80,.19,-1.72,.35,'flame')],g,red,.03)     # ears
    sb(.80,.24,g,p,(0,.12,.30),0,0,1,shape='leaf',wig=0); blade(.52,.10,red,(0,.30,.44),0,0,shape='leaf',h=.10)
    A([(.05,.10,.34,.80,.19,-1.02,.40,'leaf')],g,hon); A([(.04,.24,.30,.66,.13,-.72,.45,'leaf')],p,None)      # brows
    for f in(1,-1):
        blade(.50,.13,dk,(.10,.02,.28),-1.28,.15,shape='leaf',h=.05,flip=f); e=blade(.38,.070,cy,(.15,.035,.36),-1.24,.15,shape='leaf',h=.05,flip=f)
        b=ball((.115*f,-.40,.52),.045,dk)
    sb(.62,.15,g,hon,(0,.16,.40),math.pi,0,1,shape='leaf',wig=0); 
    for f in(1,-1): sb(.30,.12,g,red,(.02,-.36,.42),-1.85,.5,f,shape='leaf',wig=0)      # nose wings
    A([(.16,-.12,.24,.78,.20,-1.85,.55,'leaf'),(.14,-.28,.28,.70,.18,-2.15,.60,'leaf')],g,red); A([(.20,-.05,.20,.70,.11,-1.68,.4,'leaf')],p,None)     # cheeks
    blade(.36,.24,dk,(0,-.42,.20),math.pi,0,shape='leaf',h=.05)                      # open mouth
    for f in(1,-1): blade(.34,.055,s,(.17,-.46,.40),math.pi+.12,-.35,kind='round',shape='horn',flip=f); blade(.17,.035,s,(.07,-.47,.40),math.pi,0,kind='round',shape='horn',flip=f); blade(.22,.04,s,(.12,-.78,.36),.10,.2,kind='round',shape='horn',flip=f)
    for f in(1,-1): sb(.52,.13,g,red,(.02,-.86,.26),-1.10,.75,f,shape='leaf',wig=0)
    sb(.34,.15,g,hon,(0,-.72,.32),math.pi,0,1,shape='leaf',wig=0)
    gem((0,.62,.56),.10,.13,gm('blue'),g,pointed=True)
reset(420,16); bpy.context.scene.camera.data.ortho_scale=2.75; bpy.context.scene.render.threads_mode='FIXED'; bpy.context.scene.render.threads=1; build()
import os; os.makedirs('/tmp/b/mask6',exist_ok=True)
for i in range(int(sys.argv[1]),int(sys.argv[2])): anim(i/32); render(f'/tmp/b/mask6/{i:03d}.png')

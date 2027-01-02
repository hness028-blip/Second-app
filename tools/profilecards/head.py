import sys,os,math
sys.path.insert(0,'/tmp/w/src')
from d2 import *
def setup(w=1080,h=640,sp=10,th=4):
    reset(w,sp); s=bpy.context.scene; s.render.resolution_x=w; s.render.resolution_y=h
    s.camera.data.ortho_scale=10.8; s.camera.location=(0,.8,10)
    s.render.threads_mode='FIXED'; s.render.threads=th; s.cycles.adaptive_threshold=.08
def M(n,c,r=.18,e=0): return mat('m3'+n,c,1,r,e)
def fan(f,n,root,a0,a1,L0,L1,W,m,inl,bend,z,dx=0,dy=0,wig=.03,shape='feather',ph=0,pw=1):
    for i in range(n):
        t=i/(n-1); L=L0+(L1-L0)*t**pw
        k=inl[i%len(inl)] if inl else None
        o=blade(L,W*(.7+.3*L/max(L0,L1)),m[i%len(m)],(root[0]+dx*t,root[1]+dy*t,z-.014*i),-math.radians(a0+(a1-a0)*t),bend,shape=shape,flip=f,inlay=k,n=20,h=W*.4)
        o['wig']=wig*(1-.35*t); o['ph']=ph+t*1.5
def build():
    g,d,p=metal('gold'),metal('dgold'),metal('pale')
    br=M('bright',(1,.72,.22),.16,.06); hon=mat('honey',(1,.50,.06),.85,.16,.14,(1,.42,.03),1)
    red=ramp_mat('red',((.35,.0,.02),(.95,.05,.02),(1,.45,.10)),emit=.25); blk=mat('blk',(.02,.016,.03),.9,.15,0,None,1)
    pink=ramp_mat('pink',((.5,.0,.18),(1,.10,.35),(1,.6,.5)),emit=.25); ruby=gemm('ruby',(.9,.0,.03)); pur=gemm('pur',(.65,.08,1))
    ring(1.06,.075,br,.50); ring(1.17,.05,d,.40); ring(1.25,.045,g,.34); beads(1.17,40,.032,p,.47)
    for f in(1,-1):
        # big wing: long dark-edged feathers that sweep up and out, then two golden rows over them
        fan(f,10,(1.15,-.05),47,104,4.30,2.75,.33,[br,g],[blk,hon],1.05,-.45,.35,-.60,.035,shape='sharp',pw=.9)
        fan(f,10,(1.05,.05),38,104,3.45,2.05,.30,[p,br],[hon,red],.95,-.18,.28,-.62,.04,ph=.5,shape='sharp')
        fan(f,9,(1.0,.08),32,104,2.35,1.45,.25,[br,p],[hon,pink],.85,.06,.2,-.62,.045,ph=1,shape='sharp')
        fan(f,8,(.98,.08),26,104,1.40,.95,.19,[p,g],[red],.75,.26,.15,-.62,.04,ph=1.4)
        # flame crest over the photo
        for i,(a,L,W,z,m,k) in enumerate(((.10,2.15,.46,-.25,g,hon),(.38,2.25,.44,-.28,br,red),(.68,2.20,.40,-.31,g,hon),(.98,2.05,.36,-.33,br,red),(.22,1.70,.38,.02,br,red),(.52,1.65,.36,.0,p,hon),(.82,1.50,.32,-.03,br,red),(.36,1.15,.27,.22,p,hon),(.66,1.05,.25,.20,br,red))):
            sb(L,W,m,k,(.95*math.sin(a),.95*math.cos(a)-.10,z),-a*.92,.55*(1 if i%2 else .8),f,shape='flame',wig=.022,ph=i*.7)
        # curls of the crown
        sb(1.15,.17,p,g,(.18,1.12,.42),-1.15,1.25,f,shape='horn',wig=.015); sb(.85,.13,br,None,(.45,1.06,.48),-1.45,1.05,f,shape='horn',wig=.02)
        for i in range(6): a=math.radians(62-17*i); sb(.42,.13,p if i%2 else br,red if i%2==0 else hon,(1.16*math.cos(a),1.16*math.sin(a),.36+.01*i),a-math.pi/2-.35,.3,f,shape='leaf',wig=.01,ph=i*.4)
        # band along the card's upper edge
        P=[(.75,-1.02,0),(1.7,-1.05,0),(2.9,-1.0,0),(4.1,-1.0,0),(5.7,-1.12,0)]
        strip([(x,y+.02,z) for x,y,z in P],.30,d,.02,f); strip(P,.245,br,.08,f); strip(P,.165,red,.13,f); strip(P,.03,p,.20,f)
        for i,x in enumerate((1.55,2.25,2.95,3.65)):
            sb(1.0,.17,br if i%2 else p,pink if i%2 else hon,(x,-.98,.24+.01*i),-1.28-.05*i,-.55,f,shape='leaf',wig=.012,ph=i*.6)
            sb(.72,.13,g,red,(x+.10,-1.12,.22),-1.95,.5,f,shape='leaf',wig=.012,ph=i*.6)
        for x in(1.95,3.35): gem((x*f,-1.03,.42),.12,.15,pur if x<3 else ruby,br,pointed=True)
        # corner jewels hanging at the sides
        for i,(r,L,W) in enumerate(((math.pi,1.55,.34),(math.pi-.42,1.25,.26),(math.pi+.42,1.25,.26),(-.05,1.45,.30),(.42,1.15,.24),(-.50,1.1,.24))):
            sb(L,W,br if i%2==0 else p,(blk,hon,red,hon,red,pink)[i],(4.86,-.92,.25+.03*(i%3)),r,.12*(1 if i%2 else -1),f,shape='spear',wig=.014,ph=i*.5)
        gem((4.86*f,-.92,.62),.26,.36,mat('crys',(.55,.62,.75),.7,.05,.10,(.8,.9,1),1),br,pointed=True,h=.8)
        # two curved claws that hold the photo from below
        sb(1.25,.20,br,red,(.22,-1.22,.50),-1.35,1.25,f,shape='horn',wig=.008); sb(.75,.15,p,g,(.16,-1.40,.54),-1.75,.8,f,shape='horn',wig=.01)
    # middle crown plume and ruby
    sb(2.55,.44,br,red,(0,.95,-.10),0,0,1,shape='flame',wig=.006); sb(1.45,.30,p,hon,(0,.95,.30),0,0,1,shape='flame',wig=.0); sb(.85,.24,br,red,(0,.95,.50),0,0,1,shape='spear',wig=0)
    gem((0,1.30,.80),.20,.27,ruby,p,pointed=True,h=.9); gem((0,2.0,.50),.10,.16,ruby,p,pointed=True)
    blade(.75,.20,br,(0,-1.28,.58),math.pi,0,shape='spear',inlay=p); gem((0,-1.34,.80),.13,.18,ruby,p,pointed=True,h=.8)
if __name__=='__main__':
    a,b,N,sp,w=[int(x) for x in sys.argv[1:6]]; out=sys.argv[6]; os.makedirs(out,exist_ok=True); setup(w,w*640//1080,sp,int(os.environ.get('TH','4'))); build()
    for i in range(a,b,int(os.environ.get('ST','1'))): anim(i/N); render(f'{out}/{i:03d}.png')

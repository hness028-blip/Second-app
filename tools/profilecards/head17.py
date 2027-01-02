# low and wide header of the profile card after Affi's video 6098.mp4: broad petals, nothing stands up like a sword.
# Nothing reaches more than 2.7 above the middle of the picture (1 = 100 px of a 1080 wide card); one design per level.
import sys,os; sys.path.insert(0,'/tmp/w/src')
from head import *
def col(n,c,e=.16): return ramp_mat(n,(tuple(q*.3 for q in c),c,tuple(min(1,q*.75+.24) for q in c)),emit=e)
RED,BLU,GRN,PUR,PNK,ORG,WHT,BLK,CYN,HON,YEL,LIM,ROS=(.9,.03,.05),(.03,.22,1),(.0,.65,.22),(.48,.06,1),(1,.08,.38),(1,.30,.03),(.75,.82,.95),(.02,.016,.03),(.05,.65,1),(1,.55,.08),(1,.72,.04),(.45,.95,.1),(1,.45,.5)
# wing = broad wing feathers, crest = petals behind the picture, low = leaves on the edge; n = how full
D={
'x1':dict(m='silver',ws='leaf',cs='leaf',n=.45,wing=(RED,WHT),crest=(WHT,RED),low=RED,gem=RED),
'x2':dict(m='bronze',ws='feather',cs='leaf',n=.5,wing=(ORG,BLK),crest=(RED,ORG),low=RED,gem=ORG),
'x3':dict(m='silver',ws='feather',cs='feather',n=.55,wing=(BLU,CYN),crest=(CYN,WHT),low=BLU,gem=CYN),
'x4':dict(m='gold',ws='leaf',cs='flame',n=.6,wing=(RED,HON),crest=(HON,RED),low=RED,gem=RED),
'x5':dict(m='gold',ws='leaf',cs='leaf',n=.68,wing=(GRN,LIM),crest=(LIM,GRN),low=GRN,gem=GRN),
'x6':dict(m='gold',ws='feather',cs='flame',n=.74,wing=(PUR,PNK),crest=(PNK,PUR),low=PUR,gem=PUR),
'x7':dict(m='gold',ws='flame',cs='flame',n=.8,wing=(ORG,YEL),crest=(YEL,ORG),low=RED,gem=RED),
'x8':dict(m='dgold',ws='flame',cs='leaf',n=.86,wing=(BLK,RED),crest=(RED,ORG),low=RED,gem=RED),
's1':dict(m='silver',ws='feather',cs='feather',n=.86,wing=(WHT,CYN),crest=(WHT,(.45,.7,1)),low=BLU,gem=BLU),
's2':dict(m='gold',ws='feather',cs='leaf',n=.88,wing=(GRN,(.2,.9,.45)),crest=(LIM,GRN),low=GRN,gem=GRN),
's3':dict(m='rose',ws='leaf',cs='flame',n=.9,wing=(PNK,ROS),crest=(ROS,PNK),low=PNK,gem=PNK),
's4':dict(m='gold',ws='feather',cs='feather',n=.93,wing=(HON,WHT),crest=(HON,YEL),low=ORG,gem=HON),
's5':dict(m='gold',ws='flame',cs='flame',n=.95,wing=(RED,ORG),crest=(ORG,RED),low=RED,gem=RED),
's6':dict(m='gold',ws='feather',cs='leaf',n=.97,wing=(PUR,CYN),crest=(CYN,PUR),low=PUR,gem=CYN),
's7':dict(m='gold',ws='feather',cs='flame',n=1,wing=(YEL,HON),crest=(YEL,ROS),low=RED,gem=RED),
's8':dict(m='gold',ws='feather',cs='flame',n=1,wing=(CYN,PUR,PNK,BLU),crest=(PNK,CYN,PUR),low=PUR,gem=CYN),
}
TOPY=2.05
_sb=sb
def sb(*a,**k):
    o=_sb(*a,**k)
    for q in o.children: q.data.shade_smooth()
    return o
def build17(key):
    c=D[key]; lv=int(key[1]); n=c['n']; mm=c['m']; m=metal(mm); hi=metal({'silver':'pale','bronze':'rose','gold':'pale','dgold':'gold','rose':'pale'}[mm]); dk=metal({'silver':'steel','bronze':'dbronze','gold':'dgold','dgold':'dbronze','rose':'drose'}[mm]); edge=metal('black') if key in('s7','x2') else hi
    cm={}
    def K(q):
        if q not in cm: cm[q]=mat('blk',BLK,.9,.15,0,None,1) if q==BLK else col('c%d'%len(cm),q,.30 if q!=WHT else .2)
        return cm[q]
    G1=gemm('ga',c['gem']); Cr=mat('crys',(.55,.62,.75),.7,.05,.10,(.8,.9,1),1)
    def petal(x,y,z,a,L,W,rim,fc,b,f,sh,ph,wig=.03): sb(L,W,rim,K(fc),(x,y,z),-a*f if 0 else -a,b,f,shape=sh,wig=wig,ph=ph)
    for f in(1,-1):
        # far petals at the sides, they close the gap to the edges of the screen
        k=round(4+4*n)
        for i in range(k):
            t=i/(k-1); a=math.radians(38+60*t); petal(3.45+.25*t,-.15-.45*t,-.62+.012*i,a,1.55-.15*t,.40,m if i%2 else hi,c['low'] if i%2 else c['crest'][0],.35,f,'leaf',i*.6)
        # the wing: broad feathers, long ones lie flat, the upper ones are kept short
        k=round(5+2*n)
        for i in range(k):
            t=i/(k-1); a=math.radians(50+50*t); L=min(TOPY/max(.2,math.cos(a-.10)),3.95-.5*t); petal(.95+.15*t,.10-.55*t,-.34+.015*i,a+.18,L,.80-.14*t,edge if i%2==0 else m,c['wing'][i%len(c['wing'])],.85,f,c['ws'],i*.5,.035)
        k=round(4+2*n)
        for i in range(k):
            t=i/(k-1); a=math.radians(48+50*t); L=min(1.85/max(.2,math.cos(a-.1)),2.75-.5*t); petal(.95+.1*t,.15-.55*t,-.12+.015*i,a+.15,L,.66-.12*t,m if i%2==0 else hi,c['wing'][(i+1)%len(c['wing'])],.8,f,c['ws'],1+i*.5)
        # crest behind the picture: wide petals, all about the same height
        k=round(3+2*n)
        for i in range(k):
            t=(i+.4)/k; a=math.radians(6+50*t); L=(2.12+.14*(i%2))/max(.5,math.cos(a*.62)); petal(.55*math.sin(a),.30*math.cos(a),-.46-.02*i,a*.85,L,.95-.1*t,m if i%2 else hi,c['crest'][i%len(c['crest'])],.7,f,c['cs'],i*.7,.022)
        k=round(3+2*n)
        for i in range(k):
            t=(i+.5)/k; a=math.radians(12+58*t); petal(.75*math.sin(a),.72*math.cos(a),.02+.02*i,a*.9,1.12+.08*(i%2),.50-.05*t,hi if i%2 else m,c['crest'][(i+1)%len(c['crest'])],.5,f,c['cs'],2+i*.7,.02)
        petal(1.30,.06,.24,math.radians(62),1.05,.34,hi,c['low'],.75,f,'leaf',.3,.012); petal(1.22,-.35,.25,math.radians(84),1.2,.34,m,c['crest'][1],.7,f,'leaf',.8,.012)
        # collar round the picture
        for i in range(7): a=math.radians(58-20*i); sb(.50,.20,hi if i%2 else m,K(c['low'] if i%2 else c['crest'][0]),(1.08*math.cos(a)*1,1.08*math.sin(a),.30+.01*i),a-math.pi/2-.35,.3,f,shape='leaf',wig=.01,ph=i*.4)
        # leaves along the upper edge of the card
        P=[(.75,-1.06,0),(1.7,-1.09,0),(2.9,-1.06,0),(4.1,-1.06,0),(5.7,-1.12,0)]
        strip(P,.15,dk,.02,f); strip(P,.11,m,.08,f); strip(P,.035,hi,.14,f)
        k=round(5+4*n)
        for i in range(k):
            t=i/(k-1); sb(1.25-.1*(i%2),.34,hi if i%2 else m,K(c['low'] if i%2==0 else c['crest'][(i//2)%len(c['crest'])]),(1.05+2.85*t,-.92+.05*(i%2),.16+.012*i),-1.12-.18*(i%3),-.45,f,shape='leaf',wig=.014,ph=i*.6)
        for i,x in enumerate((1.75,2.75,3.6)[:1+round(2*n)]): gem((x*f,-.86,.52),.11,.14,G1,hi,pointed=True)
        # the jewel at the edge: a crystal in a wreath of short leaves, half of it beyond the screen like in the video
        for i in range(9): r=math.radians(-25+40*i+8); sb(.95 if i%2 else .78,.34,m if i%2 else hi,K(c['wing'][0] if i%2 and c['wing'][0]!=BLK else c['crest'][0]),(4.98+.10*math.sin(-r),-.62,.24+.012*(i%3)),r,.35,f,shape='leaf',wig=.012,ph=i*.5)
        gem((4.98*f,-.62,.70),.30,.42,Cr,hi,pointed=True,h=.8)
        sb(.95,.24,m,K(c['low']),(4.95,-1.15,.2),math.pi+.1,.2,f,shape='leaf',wig=.012); gem((4.92*f,-1.72,.5),.10,.17,G1,hi,pointed=True)
    # middle: a low crown with the level's stone, peak level with the petals
    sb(2.0,.78,m,K(c['crest'][0]),(0,.35,-.04),0,0,1,shape='leaf',wig=.0); sb(1.25,.52,hi,K(c['crest'][1]),(0,.80,.20),0,0,1,shape='leaf',wig=0)
    for f in(1,-1): sb(.95,.34,hi,K(c['crest'][0]),(.16,.92,.34),-.75,.7,f,shape='leaf',wig=.01)
    gem((0,1.30,.80),.24,.30,G1,hi,pointed=True,h=.9)
    ring(1.05,.05,mat('wr',(1,1,1),0,.4,1.1,(1,1,1)),.62); ring(1.14,.05,m,.52)
if __name__=='__main__':
    keys=sys.argv[1].split(','); N=12; fr=[int(x) for x in sys.argv[2].split(',')] if len(sys.argv)>2 else range(N); W=int(os.environ.get('W','1080'))
    for k in keys:
        setup(W,W*640//1080,int(os.environ.get('SP','8')),int(os.environ.get('TH','4'))); build17(k); o=os.environ.get('OUT','/tmp/w/h17'); os.makedirs(f'{o}/{k}',exist_ok=True)
        for i in fr: anim(i/N); render(f'{o}/{k}/{i:02d}.png')

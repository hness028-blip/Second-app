# wings and band of the profile card, one design per VIP / SVIP level; the level's own frame is laid over the middle later
import sys,os; sys.path.insert(0,'/tmp/w/src')
from head import *
def col(n,c,e=.16): return ramp_mat(n,(tuple(q*.3 for q in c),c,tuple(min(1,q*.75+.24) for q in c)),emit=e)
RED,BLU,GRN,PUR,PNK,ORG,WHT,BLK,CYN,HON=(.9,.03,.05),(.03,.22,1),(.0,.65,.22),(.48,.06,1),(1,.08,.38),(1,.30,.03),(.75,.82,.95),(.02,.016,.03),(.05,.65,1),(1,.55,.08)
# rows: (shape, n, a0, a1, L0, L1, width, bend, rim metals, inlay colours)
D={
'x1':dict(m='silver',band=RED,gem=RED,rows=[('leaf',5,62,100,1.9,1.5,.24,.35,('silver',),(RED,)),('leaf',4,55,100,1.25,1.0,.18,.3,('silver',),(WHT,))]),
'x2':dict(m='bronze',band=RED,gem=ORG,rows=[('spear',6,52,104,2.3,1.8,.24,.05,('bronze','dbronze'),(RED,BLK)),('spear',5,46,104,1.5,1.2,.20,.05,('bronze',),(RED,))]),
'x3':dict(m='gold',band=BLU,gem=CYN,rows=[('feather',8,44,104,2.7,1.9,.28,.7,('gold',),(BLU,)),('feather',7,38,104,1.8,1.3,.22,.6,('pale',),(CYN,))]),
'x4':dict(m='gold',band=RED,gem=RED,rows=[('horn',7,34,104,3.0,2.0,.26,1.25,('gold','pale'),None),('leaf',8,34,104,2.0,1.5,.25,.5,('gold',),(RED,))]),
'x5':dict(m='gold',band=GRN,gem=GRN,rows=[('leaf',10,34,106,3.1,2.1,.34,.55,('gold',),(GRN,)),('leaf',9,28,106,2.1,1.5,.27,-.35,('pale',),(GRN,(.3,1,.5))),('leaf',7,24,104,1.35,1.0,.2,.4,('gold',),(GRN,))]),
'x6':dict(m='gold',band=PUR,gem=PUR,cry=(PUR,(.8,.35,1)),rows=[('spear',9,30,106,3.0,2.0,.20,.0,('gold',),(PUR,)),('leaf',8,28,104,1.6,1.2,.22,.4,('pale',),(PUR,PNK))]),
'x7':dict(m='gold',band=RED,gem=WHT,rows=[('flame',10,36,104,3.9,2.4,.42,.85,('gold',),(ORG,RED)),('feather',10,32,104,2.8,1.8,.28,.8,('pale','gold'),(HON,ORG)),('feather',8,26,104,1.7,1.2,.22,.7,('gold',),(RED,))]),
'x8':dict(m='dgold',band=RED,gem=RED,rows=[('horn',6,26,104,4.3,2.8,.22,.95,('dgold',),None),('flame',9,32,104,3.5,2.2,.55,.9,('dbronze','dgold'),(BLK,RED)),('sharp',8,28,104,1.9,1.4,.26,.7,('gold',),(ORG,RED))]),
's1':dict(m='silver',band=BLU,gem=CYN,rows=[('feather',12,40,104,4.0,2.5,.34,.95,('silver',),(WHT,(.45,.7,1))),('feather',11,34,104,2.9,1.9,.29,.85,('silver','pale'),(WHT,CYN)),('feather',9,28,104,1.8,1.3,.23,.7,('gold',),(BLU,))]),
's2':dict(m='gold',band=GRN,gem=GRN,rows=[('sharp',7,38,100,4.2,2.6,.52,.75,('gold',),(GRN,)),('sharp',8,32,104,3.0,2.0,.36,-.5,('silver','gold'),((.2,.9,.45),GRN)),('feather',8,26,104,1.8,1.3,.23,.7,('pale',),(GRN,))]),
's3':dict(m='gold',band=PNK,gem=PNK,rows=[('sharp',8,38,102,4.2,2.6,.46,.55,('gold',),(BLK,PNK)),('flame',8,34,104,3.0,2.0,.36,.9,('rose','gold'),(PNK,(1,.3,.5))),('sharp',8,26,104,1.9,1.3,.24,.7,('pale',),(BLK,PNK))]),
's4':dict(m='gold',band=ORG,gem=HON,rows=[('feather',13,40,106,4.2,2.7,.36,1.05,('gold','pale'),(HON,)),('feather',12,34,106,3.1,2.0,.30,.95,('silver',),(WHT,)),('flame',9,26,104,2.0,1.4,.28,.8,('gold',),(ORG,HON))]),
's5':dict(m='gold',band=RED,gem=RED,rows=[('flame',11,36,104,4.3,2.7,.50,-.7,('gold',),(RED,ORG)),('flame',10,32,104,3.2,2.1,.40,.95,('gold','pale'),(ORG,RED)),('feather',9,26,104,1.9,1.4,.25,.7,('pale',),(RED,))]),
's6':dict(m='gold',band=PUR,gem=CYN,cry=(PUR,CYN),rows=[('feather',11,40,104,4.2,2.7,.36,.75,('gold',),(PUR,(.7,.4,1))),('sharp',10,34,104,3.0,2.0,.32,.95,('pale','gold'),(CYN,PUR)),('feather',9,26,104,1.9,1.3,.24,.7,('gold',),(ORG,PUR))]),
's7':dict(m='gold',band=BLK,gem=PUR,rows=[('sharp',10,42,104,4.35,2.7,.40,1.1,('gold',),(BLK,)),('horn',9,34,104,3.4,2.3,.26,1.3,('pale','silver'),None),('sharp',9,30,104,2.5,1.7,.30,.9,('gold',),(HON,BLK)),('feather',8,26,104,1.5,1.1,.2,.7,('pale',),(HON,))]),
's8':dict(m='gold',band=PUR,gem=CYN,cry=(CYN,PNK,PUR,BLU),rows=[('feather',12,42,104,4.2,2.7,.38,.85,('silver','gold'),(PUR,CYN,PNK,BLU)),('sharp',11,34,104,3.2,2.1,.32,.95,('pale','silver'),(CYN,PNK,PUR)),('spear',9,28,104,2.0,1.5,.22,.0,('gold',),(HON,PUR))]),
}
def build16(key):
    c=D[key]; lv=int(key[1]); sv=key[0]=='s'; big=min(1,(lv+(8 if sv else 0))/10); m=metal(c['m']); hi=metal({'silver':'pale','bronze':'rose','gold':'pale','dgold':'gold'}[c['m']]); dk=metal({'silver':'steel','bronze':'dbronze','gold':'dgold','dgold':'dbronze'}[c['m']])
    cm={}
    def K(q):
        if q not in cm: cm[q]=mat('blk',BLK,.9,.15,0,None,1) if q==BLK else col('c%d'%len(cm),q,.16 if q in(WHT,) else .18)
        return cm[q]
    G1=gemm('ga',c['gem']); cr=[mat('cr%d'%i,tuple(min(1,z*.85+.05) for z in q),.6,.08,.16,q,1) for i,q in enumerate(c.get('cry',()))]
    for f in(1,-1):
        R=len(c['rows'])
        for r,(sh,n,a0,a1,L0,L1,W,b,ms,inl) in enumerate(c['rows']):
            fan(f,n,(1.10-.05*r,0),a0,a1,L0,L1,W,[metal(q) for q in ms],[K(q) for q in inl] if inl else None,b,-.66+.24*r,.3-.05*r,-.60,.038,shape=sh,ph=r*.5,pw=.9)
        rg=np.random.default_rng(lv)
        for i in range(13 if cr else 0):
            t=i/12; a=math.radians(28+76*t); L=(2.5+.5*(i%3))*(1.05-.25*t)*(.85+.25*big); crystal((1.0+.25*t,.1-.6*t,-.5+.03*(i%4)),L,.20+.05*(i%2),cr[i%len(cr)],-a,f,tilt=.02)
        if lv>=4 or sv:   # plumes behind the frame's crown
            for i,(a,L) in enumerate(((.12,2.3),(.40,2.35),(.70,2.2),(1.0,2.0))):
                sb(L*(.72+.28*big),.40,m if i%2 else hi,K(c['band']) if i%2 else K(c['rows'][0][9][0] if c['rows'][0][9] else c['band']),(.95*math.sin(a),.95*math.cos(a)-.1,-.30-.03*i),-a*.95,.6,f,shape='flame' if key not in('x6','s8','s2') else 'sharp',wig=.02,ph=i*.7)
        P=[(.55,-1.04,0),(1.7,-1.05,0),(2.9,-1.0,0),(4.1,-1.0,0),(5.7,-1.12,0)]; w=.75+.25*big
        strip([(x,y+.02,z) for x,y,z in P],.30*w,dk,.02,f); strip(P,.245*w,m,.08,f); strip(P,.165*w,K(c['band']),.13,f); strip(P,.03,hi,.20,f)
        xs={0:(2.6,),1:(1.9,3.3),2:(1.55,2.25,2.95,3.65)}[0 if big<.35 else 1 if big<.8 else 2]
        for i,x in enumerate(xs):
            sb(1.0,.17,hi if i%2 else m,K(c['rows'][-1][9][0]),(x,-.98,.24+.01*i),-1.28-.05*i,-.55,f,shape='leaf',wig=.012,ph=i*.6); sb(.72,.13,m,K(c['band']),(x+.10,-1.12,.22),-1.95,.5,f,shape='leaf',wig=.012,ph=i*.6)
            gem(((x+.38)*f,-1.03,.42),.12,.15,G1,hi,pointed=True)
        arms=((math.pi,1.55,.34),(-.05,1.45,.30),(math.pi-.42,1.25,.26),(math.pi+.42,1.25,.26),(.42,1.15,.24),(-.50,1.1,.24))[:2 if big<.35 else 4 if big<.6 else 6]
        ics=[q for r_ in c['rows'] if r_[9] for q in r_[9]]
        for i,(r_,L,W) in enumerate(arms): sb(L*(.7+.3*big),W,m if i%2==0 else hi,K(ics[i%len(ics)]),(4.86,-.92,.25+.03*(i%3)),r_,.12*(1 if i%2 else -1),f,shape='spear',wig=.014,ph=i*.5)
        gem((4.86*f,-.92,.62),.20+.07*big,.28+.09*big,G1,m,pointed=True,h=.8)
    if lv>=4 or sv:
        sb(2.55*(.72+.28*big),.46,m,K(c['band']),(0,.85,-.12),0,0,1,shape='flame',wig=.006); sb(1.75*(.72+.28*big),.32,hi,K(c['gem'] if c['gem']!=WHT else ORG),(0,.9,.05),0,0,1,shape='flame',wig=0)
if __name__=='__main__':
    keys=sys.argv[1].split(','); N=12; fr=[int(x) for x in sys.argv[2].split(',')] if len(sys.argv)>2 else range(N); W=int(os.environ.get('W','1080'))
    for k in keys:
        setup(W,W*640//1080,int(os.environ.get('SP','8')),int(os.environ.get('TH','4'))); build16(k); os.makedirs(f'/tmp/w/h16/{k}',exist_ok=True)
        for i in fr: anim(i/N); render(f'/tmp/w/h16/{k}/{i:02d}.png')

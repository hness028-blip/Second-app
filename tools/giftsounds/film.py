from own import *
import mus
class Q(mus.M):
    """the score of each film, played by instruments of its own instead of the one harp"""
    A=B=C=None;kv=1.;SH=True
    def __init__(s,T,seed):super().__init__(T,seed);s.g2=G(T)
    def pl(s,t0,n,k=.3,d=2.2,pan=0,br=1.):
        if s.A:s.g2.i(s.A[0],t0,[n if isinstance(n,str) else 69+12*np.log2(n/440)],.25,s.A[1],min(120,60+k*180),int(64+pan*50))
    def ch(s,t0,t1,ns,k=.3,at=.35):
        if s.B:s.g2.i(s.B[0],t0,[ns],1,(t1-t0)*s.B[1],s.B[2])
    def brass(s,t0,d,ns,k=.35):s.g2.i(s.C,t0,[ns],1,d,112)
    def shim(s,*a,**k):
        if s.SH:super().shim(*a,**k)
def film(n,fn,A_,B_,C_=56,sh=False,mk=.55,ex=None,lev=-13.5,sk=1.):
    cls=type('q',(Q,),dict(A=A_,B=B_,C=C_,SH=sh));old=mus.M;mus.M=cls
    try:s=getattr(mus,fn)()
    finally:mus.M=old
    g=s.g2;mx=np.abs(s.o).max();g.o+=s.o/mx*sk if mx>1e-6 else 0
    if ex:ex(g)
    g.save(n,lev,mk=mk,fade=.5,br='80k')
def bk(g):  # kiss film: real lips, saxophone and electric piano
    for a,r in((1.72,.62),(2.78,.55)):g.p(E+'kiss-lips.mp3',a,1.6,0,None,r)
    g.i(33,.3,['F2','C3','D3','A2','A#2','F2','C3','F2'],.8,.7,100)
@reg
def redkiss():film('redkiss','kiss',(4,.7),None,ex=lambda g:(bk(g),g.i(65,3.5,['C5','D5','F5','A5','G5','F5','D5','F5'],.45,.5,95)))
@reg
def loveheart():film('loveheart','dil',(0,1.1),(49,1.,80),ex=lambda g:[g.p(E+'heart-beat.mp3',a,.9,0,.75,1.1,sat=2.5) for a in(3.7,4.75,5.5,6.25,7.)])
@reg
def loveballoon():film('loveballoon','ball',(21,.27),None,ex=lambda g:(g.i(45,0,['C3',['E4','G4'],['E4','G4'],'A2',['C4','E4'],['C4','E4'],'F2',['A3','C4'],['A3','C4'],'G2',['B3','D4'],['B3','D4']]*2,.35,.25,85),g.p(E+'wind-open.mp3',0,.35,0,8.4,1,200,fi=.5,fo=1.5),g.p(E+'gas_stove-ignite.mp3',.4,.6)))
@reg
def lovelock():film('lovelock','lock',(10,1.3),None,ex=lambda g:(g.p(E+'keys-jingle.mp3',1.3,.8),g.p(E+'lock-key.mp3',2.7,1.2,r=.8),g.p(E+'chain-rattle.mp3',4.3,.6)))
@reg
def loveswans():film('loveswans','swan',(46,1.6),None,ex=lambda g:(g.i(40,.4,['E5','D5','C5','G5','F5','E5','A5','G5','E5','C5'],.78,.85,100),g.p(B+'stream.flac',0,.35,2,8.5,1,200,fi=.5,fo=1.5),g.p(E+'wings-flap.mp3',3.3,.5)))
@reg
def diamondring():film('diamondring','ring',(6,.8),(19,.95,72),ex=lambda g:(g.i(14,4.35,['A5','G5','F#5','E5','D5','E5','F#5','D5','A4','D5','F#5','A5'],.29,1.2,115),g.p(E+'shine-glint.mp3',2.3,.9)))
@reg
def treasurechest():film('treasurechest','chest',(12,.4),None,109,ex=lambda g:(g.i(45,2.7,['C3','G3','E3','G3','F3','C4','A3','C4','G3','D4','B3','D4','C3','G3','C4','C4'],.28,.25,105),g.p(E+'chest-open.mp3',2.1,1.2),*[g.p(E+'coins-handful.mp3',a,.9,r=r) for a,r in((2.9,1),(3.5,.9),(4.2,1.1),(5.1,1),(6.,.95))],*[g.p(E+'coins-floor.mp3',a,.7) for a in(3.2,4.6,5.6)]))
@reg
def royalcrown():film('royalcrown','crown',None,(19,1.,50),56,ex=lambda g:(g.p(B+'crowd-cheering.flac',3.6,.45,2,4.3,1,200,fi=.4,fo=1.5),g.i(47,2.7,['D3']*10,.085,.1,100),g.i(47,3.58,['D3','A2','D3'],[0,1.7,1.9],.8,127)))
@reg
def royalship():film('royalship','ship',None,None,60,ex=lambda g:(g.i(110,3.,['D5','E5','F5','G5','A5','F5','D5','C5','D5','A5','G5','F5','E5','D5'],.36,.36,95),g.i(116,.0,['D3',None,'A2']*7,.4,.4,95),g.p(E+'waves-rocks.mp3',0,.55,0,6,1,120,fi=.5,fo=1.5),g.p(B+'ship-bell.flac',.5,.7,0,2),g.p(B+'seagull-cries.flac',.8,.35,10.6,2.4,1,500),g.p(B+'sails-flapping.flac',2.,.3,5,3,1,150)))
@reg
def dreamcastle():film('dreamcastle','castle',(8,1.),(52,1.,95),71,ex=lambda g:(*[g.p(E+f,a,k) for f,a,k in(('explosion-distant.mp3',3.7,.7),('explosion-far.mp3',5.,.7),('explosion-distant.mp3',6.3,.7),('sparkle-burst.mp3',3.95,.5),('crackle-vinyl.mp3',5.2,.4))],g.i(9,3.6,['A#5','D#6','G6','A#6'],.6,.8,70)))
@reg
def firephoenix():film('firephoenix','phx',None,None,61,ex=lambda g:(g.i(116,.3,['A2','A2','D3','A2','A2','D3','D3']*4,.27,.3,115),g.i(48,2.95,[['D3','A3','D4'],['A#2','F3','D4'],['C3','G3','E4'],['D3','A3','F4']],1.25,1.3,85),g.p(B+'fire.flac',0,.5,1,8,1,200,fi=.3,fo=1.),g.p(E+'fire-whoosh.mp3',2.9,1.),*[g.p(B+'wings-flapping.flac',a,.5,.6,.5,.7) for a in(1.3,2.5,3.7,4.9,6.1)]),lev=-13)

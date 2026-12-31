from own import *
SR='/tmp/src/b/'
@reg
def lion():  # circle of light 0.4-2.0, he runs up till 4.4, roars 5.0-7.6
    g=G(8.6);g.p(E+'whoosh-spin.mp3',.25,.8,r=.6);g.p(E+'magic-cast.mp3',.8,.9,r=.8);g.p(E+'boom-deep.mp3',1.95,.6)
    for i in range(6):g.p(E+'land-dirt.mp3',2.3+i*.36,.55+.06*i,r=.8)
    g.p(SR+'L_lion_fs6.mp3',3.1,.95,0,1.4,.8,60,None,fi=.2,fo=.5)     # low growl while he comes near
    g.p(SR+'L_roar1.wav',4.35,1.5,.55,1.75,.62,None,None,fi=.05,fo=.7,sat=2.2)   # the roar, slower = a bigger chest
    g.p(SR+'L_lion_fs7.mp3',6.15,1.1,0,1.5,.85,None,None,fi=.1,fo=.8,sat=1.6)
    g.p(E+'rumble-quake.mp3',4.9,.35,0,2.8,1,None,None,fi=.3,fo=1.2);g.save('lion',-12.5,fade=.8,br='80k')
@reg
def lionrun():  # gallop till 2.3, roar 2.4-3.9
    g=G(4.7)
    for i in range(6):
        for j,q in enumerate((0,.09,.2)):g.p(E+'land-heavy.mp3',.02+i*.37+j*.09,.16+.1*i,r=.9+.1*j)
    for i in range(4):g.p(E+'breath-pant.mp3',.15+i*.55,.14+.09*i,0,.45,.75,None,None)
    g.p(SR+'lion-roaring.mp3',2.2,1.5,14.0,1.35,.72,None,None,fi=.06,fo=.35,sat=2.4)
    g.p(SR+'L_lion_fs10.mp3',2.32,.75,5.6,1.6,.7,None,None,fi=.05,fo=.5,sat=2);g.p(E+'fire-whoosh.mp3',2.3,.6);g.save('lionrun',-12.5,fade=.6,br='80k')
@reg
def king():  # his own video's sound; softer while he walks, all of it when the mouth opens (3.35-6.8)
    g=G(8.3);k=rd(A+'king.mp3') if not os.path.exists('/tmp/g/king0.mp3') else rd('/tmp/g/king0.mp3')
    n=min(g.n,k.shape[1]);e=np.interp(g.t[:n],[0,2.9,3.35,6.6,7.4,8.3],[.42,.42,1.,1.,.7,.25]);g.o[:,:n]+=k[:,:n]*e
    g.p(SR+'L_roar1.wav',2.75,.85,.55,1.75,.5,None,None,fi=.05,fo=.8,sat=2.5);g.p(SR+'L_lion_fs1.mp3',4.9,.6,3.4,1.2,.6,None,None,fi=.1,fo=.7,sat=2)
    g.p(E+'rumble-quake.mp3',3.3,.5,0,3.5,.9,None,None,fi=.2,fo=1.5);g.save('king',-9.5,fade=1.,br='80k')
@reg
def tiger():  # fire all the time, roar 2.3-5
    g=G(8.);g.p(B+'fire.flac',0,.9,1,8,1,150,fi=.3,fo=1.5);g.p(E+'fire-whoosh.mp3',.0,.7);g.p(E+'fire-whoosh.mp3',2.2,.8,r=1.2)
    g.p(B+'bear-growl.mp3',.5,.8,9.8,1.6,1.1,None,None,fi=.3,fo=.4)
    g.p(SR+'tiger-growl.flac',2.0,1.5,.95,1.15,.62,None,None,fi=.04,fo=.4,sat=2.2);g.p(SR+'tiger-growl.flac',3.75,1.3,.95,1.15,.74,None,None,fi=.04,fo=.4,sat=2.2)
    g.p(SR+'tiger-growl.flac',5.7,.5,.95,1.15,.55,None,None,fi=.1,fo=.7);g.save('tiger',-13,fade=.9,br='80k')
@reg
def rocket():  # stands 1.4 s, flies off, bursts at 2.9
    g=G(4.9)
    for i in range(3):g.p(E+'countdown-beep.mp3',.05+i*.4,.35)
    g.p(B+'rocket-launch.flac',1.2,1.1,0,2.3,1.15,60,None,fi=.05,fo=.8,sat=1.5);g.p(E+'whoosh_big-jet.mp3',1.6,.5);g.p(E+'explosion-distant.mp3',2.9,.8);g.p(E+'sparkle-burst.mp3',3.05,.4)
    g.i(56,2.95,[['G4','C5','E5'],['G4','C5','E5'],['C5','E5','G5']],[0,.18,.36],1.,105);g.save('rocket',-13)
@reg
def heartburst():  # the heart grows till 5.4, then it bursts
    g=G(8.6)
    for i,a in enumerate((1.2,2.1,2.95,3.7,4.35,4.9)):g.p(E+'heart-beat.mp3',a,.45+.1*i,0,.7,1+.05*i,sat=2.5)
    g.p(E+'riser-swell.mp3',3.6,.4,0,1.8);g.p(E+'balloon-burst.mp3',5.4,1.);g.p(E+'explosion-small.mp3',5.4,.7);g.p(E+'sparkle-burst.mp3',5.5,.5)
    g.i(0,.4,['F4','A4','C5','A4','D5','C5','A4','F4','G4','A4','C5','E5'],.41,.6,70);g.i(0,5.42,[['F3','C4','F4','A4','C5'],['A#3','D4','F4','A#4'],['F3','C4','F4','A4','F5']],.8,1.3,112);g.i(48,5.4,[['F4','A4','C5']],1,2.6,75);g.save('heartburst',-15)
# ---------- the cars: the engine each one has, and a horn / start of its own
def car(n,T,f):
    g=G(T);x=rd('/tmp/g/old/'+n+'.mp3');m=min(g.n,x.shape[1]);g.o[:,:m]+=x[:,:m]*.8;f(g);g.save(n,-13.5,fade=.6)
@reg
def sedan():car('sedan',5.2,lambda g:(g.p(E+'car_horn-honk.mp3',3.6,.55,0,.3,1.),g.p(E+'car_horn-honk.mp3',4.0,.55,0,.5,1.),g.i(11,1.5,['E5','G#5','B5','E6'],.13,1.2,70)))
@reg
def suv():car('suv',6.8,lambda g:(g.p(E+'car_engine-start.mp3',0,.9,0,3.4,.9,None,None),g.p(E+'truck-reverse.mp3',9,0),g.p(E+'train-horn.mp3',4.4,.5,0,1.6,1.),g.p(E+'fire-whoosh.mp3',2.2,.6)))
@reg
def rolls():car('rolls',6.4,lambda g:(g.p(E+'car_door-slam.mp3',5.3,.8),g.i(6,3.3,['C5','E5','G5','C6'],.12,.5,70),g.i(56,3.6,[['C4','E4','G4'],['C4','E4','G4'],['E4','G4','C5']],[0,.2,.4],.9,95)))
@reg
def redsports():car('redsports',5.2,lambda g:(g.p(E+'tyres-screech.mp3',2.6,.7),g.p(E+'fire-whoosh.mp3',1.,.7),g.p(E+'explosion-small.mp3',4.0,.35,r=1.5),g.p(E+'explosion-small.mp3',4.25,.3,r=1.7)))
@reg
def bluesports():car('bluesports',5.6,lambda g:(g.p(E+'charge-chip.mp3',0,0),g.p(E+'pass-jet.mp3',.3,.45,1,3.,1.4,300),g.p(E+'power_up-synth.mp3',.2,.4)))
@reg
def vintage():
    def f(g):
        for i in range(9):g.p(E+'tractor-idle.mp3',.1+i*.55,.35*(1-.04*i),.3,.6,1.25,100,None,fi=.05,fo=.08)
        g.p(E+'duck-quack.mp3',0,0)
        for a in(1.9,2.3,4.6):g.p(E+'car_horn-honk.mp3',a,.7,0,.28,.45,None,None,sat=3)   # deep old bulb horn
    car('vintage',6.0,f)
@reg
def royaljet():  # three jets: war drums and a radio call over the film's own sound
    g=G(12.);x=rd('/tmp/g/old/royaljet.mp3');m=min(g.n,x.shape[1]);g.o[:,:m]+=x[:,:m]
    for a in(.2,.45):g.p(B+'radio-beeps.flac',a,.12,0,.15,1.)
    dr=[(i*.125,38 ,(95 if i%4==0 else 45)) for i in range(16)]
    for a in(.6,2.6,4.4,8.9):
        for q,n,v in dr[:12]:g.m.append(('dr',a+q,n,.1,v,64))
    g.i(116,.6,['C3','C3','G2'],.5,.5,120);g.i(60,8.9,[['F3','C4','F4'],['G3','D4','G4'],['C4','G4','C5','E5']],[0,.45,.9],1.9,115);g.i(48,8.9,[['C4','G4','C5']],1,2.6,80);g.save('royaljet',-12,mk=.38,fade=.8,br='80k')
def box(k,st):  # the four box rockets: the smaller the higher
    n=f'boxrkt{k}';q=2**(st/12);subprocess.run(['ffmpeg','-v','error','-y','-i','/tmp/g/old/'+n+'.mp3','-af',f'aresample=44100,asetrate={int(44100*q)},aresample=44100,atempo={1/q:.5f}','-b:a','80k',O+n+'.mp3'],check=True)
for _k,_s in((1,7),(2,3),(3,-1),(4,-5)):D[f'boxrkt{_k}']=lambda k=_k,s=_s:box(k,s)

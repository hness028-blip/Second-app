from own import *
# ---------- lucky gifts: one to two seconds, each another instrument and another real noise
@reg
def feather():g=G(1.7);g.p(E+'wings-flap.mp3',0,.5,0,1.0,1.3,300);g.i(75,.15,['E6','D6','B5','A5','E5'],.2,.3,95);g.save('feather',-17)
@reg
def leaf():g=G(1.6);g.p(B+'leaves-rustling.flac',0,.9,2.5,1.4,1,400);g.i(108,.1,['C5','G5','D6','G5'],.22,.6,110);g.save('leaf',-17)
@reg
def jbell():
    g=G(1.7)
    for i in range(7):g.p(B+'bicycle-bell.flac',i*.2,.35+.35*(i%2==0),9.2,.25,1.6,2500)
    g.i(14,0,['G5','E5','C5'],.4,1.2,110);g.i(112,0,['G6','G6','G6','E6','E6','C6'],.2,.4,90);g.save('jbell',-17)
@reg
def crescent():g=G(2.);g.p(B+'owl-hooting.flac',.0,.45,0,1.1,1,300);g.i(104,.1,['D4','F4','G4','A4','D5'],.2,.8,110);g.i(88,0,[['D4','A4']],1,1.6,60);g.save('crescent',-17)
@reg
def butterfly():
    g=G(1.7)
    for i in range(9):g.p(E+'wings-flap.mp3',i*.1,.22*(1-i*.07),.1,.12,2.2,600,None,(-1)**i*.6)
    g.i(8,.1,['E6','G6','F6','A6','G6','C7'],.14,.5,100);g.save('butterfly',-17)
@reg
def smile():g=G(1.8);g.p(E+'laugh-person.mp3',.25,1.1,0,1.4,1.25,250);g.i(78,0,['G5','C6'],.13,.2,85);g.save('smile',-16)
@reg
def fish():g=G(1.6);g.p(E+'splash-plunge.mp3',0,1.);g.p(E+'bubble-rise.mp3',.45,.7);g.p(E+'bubble-rise.mp3',.85,.6,r=1.35);g.i(12,.5,['C5','E5','A5'],.16,.3,70);g.save('fish',-16)
@reg
def horseshoe():
    g=G(1.8)
    for i in range(4):
        for j in(0,.11):g.p(E+'horse-trot.mp3',i*.26+j,.8,.1,.2,.95)
    g.p(E+'anvil-strike.mp3',1.05,.9);g.i(105,0,['G4','B4','D5','G5'],.26,.4,95);g.save('horseshoe',-16)
@reg
def lantern():g=G(1.9);g.p(E+'match-light.mp3',0,.9);g.i(107,.25,['E4','A4','B4','E5','F5'],.24,.7,110);g.save('lantern',-17)
@reg
def coin():g=G(1.3);g.p(E+'coin-flip.mp3',0,.8);g.p(E+'coin-drop.mp3',.45,.9);g.p(E+'coins-floor.mp3',.55,.5);g.save('coin',-17)
@reg
def key():
    g=G(1.7);g.p(E+'keys-jingle.mp3',0,1.);g.p(E+'lock-key.mp3',.6,1.);g.p(E+'lock-latch.mp3',1.1,1.);g.i(6,1.12,[['C5','E5','G5','C6']],1,.5,100);g.save('key',-16)
@reg
def emerald():g=G(1.7);g.p(E+'glass-tap.mp3',0,.7);g.p(E+'shine-glint.mp3',.05,.6);g.i(98,.05,['B5','F#6','B6'],.13,1.2,110);g.i(9,.4,['D#7','B7'],.12,.8,70);g.save('emerald',-17)
@reg
def sack():g=G(1.7);g.p(E+'drop-sack.mp3',0,1.);g.p(E+'coins-handful.mp3',.18,1.);g.p(E+'cash_register-open.mp3',.55,.9,0,1.1,1.,300);g.i(58,.0,['C3','G2'],.2,.3,100);g.save('sack',-16)
@reg
def rosebud():g=G(2.);g.i(46,0,['G4','B4','D5','G5','B5','D6'],.09,1.6,110);g.i(40,.5,['D6','B5'],.5,.6,70);g.save('rosebud',-17)
@reg
def luckyheart():
    g=G(1.7)
    for a in(0,.75):g.p(E+'heartbeat-pulse.mp3',a,1.,0,.7)
    g.i(10,.1,['C6','E6','A6','G6'],.25,.7,105);g.save('luckyheart',-16)
# ---------- small couple gifts
@reg
def loverose():g=G(2.4);g.p(E+'birds.mp3' if os.path.exists(E+'birds.mp3') else E+'chirp-robin.mp3',0,.4,0,2.);g.i(24,0,['E4','G#4','B4','E5','G#5','B5','G#5','E5'],.2,.9,105);g.save('loverose',-16)
@reg
def loveheartpop():g=G(1.8);g.p(E+'pop-bubble.mp3',0,.9);g.p(E+'pop-bubble.mp3',.18,.8,r=1.25);g.p(E+'kiss-lips.mp3',.5,1.2);g.i(11,.6,['F5','A5','C6','F6'],.12,1.,110);g.save('loveheartpop',-16)
@reg
def teddy():g=G(2.3);g.p(B+'baby-giggle.mp3',.55,1.1,0,1.9,1,250);g.p(E+'toy-squeak.mp3',0,.55,0,.5);g.i(13,0,['C5','C5','G5','E5'],.17,.2,80);g.save('teddy',-16)
@reg
def heartwings():
    g=G(2.6)
    for i in range(5):g.p(B+'wings-flapping.flac',i*.3,.7*(1-.12*i),.6,.35,1.1,150)
    g.p(E+'whoosh-airy.mp3',0,.4);g.i(52,.1,[['F4','A4','C5'],['G4','C5','E5']],.9,1.1,95);g.i(46,.2,['F5','A5','C6','E6','G6','C7'],.13,.9,75);g.save('heartwings',-16)
@reg
def beating():
    g=G(3.6)
    for a in np.arange(0,3.3,.78):g.p(E+'heart-beat.mp3',a,1.,0,.75,1.15,None,None,sat=3)
    g.i(4,.1,[['A3','E4','G4','C5'],['F3','C4','E4','A4'],['G3','D4','F4','B4'],['C4','G4','B4','E5']],.78,.9,90);g.i(73,.5,['E5','G5','A5','C6','B5'],.5,.6,60);g.save('beating',-15)
@reg
def loveburst():
    g=G(3.4);g.p(E+'swoosh-in.mp3',0,.5);g.p(E+'party_popper-pop.mp3',.45,1.);g.p(B+'crowd-cheering.flac',.4,.35,2,2.8,1.1,300,fi=.2,fo=1.)
    g.i(114,.5,['C5','E5','G5','C6','G5','E5','A5','G5','C6','E6'],.19,.4,115);g.i(45,.5,[['C4','E4'],['G3','D4'],['F3','C4'],['C4','G4']],.6,.3,80);g.save('loveburst',-15)
# ---------- the 5 popular ones
@reg
def parrot():
    g=G(4.8)
    for a,k,r in((.2,.9,1.),(1.15,1.,.92),(1.75,.7,1.12),(3.1,1.,.95),(3.75,.8,1.05)):g.p(B+'parrot-squawk.flac',a,k,0,.6,r,300)
    for a in(0,.22,.44,2.4,2.62,2.84,4.2,4.4):g.p(E+'wings-flap.mp3',a,.45,0,.3,1.,150)
    g.p(B+'jungle.flac',0,.3,3,4.8,1,200,fi=.4,fo=.8);g.i(116,.0,['C3',None,'G2','C3',None,'C3','G2',None]*2,.28,.3,70);g.save('parrot',-15)
@reg
def goldenrose():
    g=G(5.);g.i(40,.1,['D5','F#5','A5','D6','C#6','A5','B5','A5'],.55,.62,95);g.i(48,0,[['D3','A3','F#4'],['G3','B3','D4'],['A3','C#4','E4'],['D3','A3','D4']],1.15,1.3,65);g.i(9,.4,['A6','D7','F#7'],1.3,1.,55);g.save('goldenrose',-15)
@reg
def airplane():
    g=G(4.6);g.p(E+'flick-paper.mp3',0,.7);g.p(E+'swish-soft.mp3',.15,.6);g.p(E+'wind-open.mp3',0,.55,1,4.4,1,200,fi=.5,fo=1.);g.p(B+'propeller-plane.flac',.3,.85,12,3.9,1.25,120,fi=.6,fo=1.2);g.i(78,.6,['G5','C6','E6','D6','G5','B5','C6'],.36,.4,60);g.save('airplane',-15)
@reg
def rosebloom():
    g=G(5.);g.p(E+'forest-morning.mp3',0,.5,0,5,1,300,fi=.3,fo=1.);g.p(E+'cloth-rustle.mp3',.5,.25);g.i(68,.3,['G4','A4','C5','D5','E5','G5','E5'],.6,.7,95);g.i(15,.0,['C4','G4','C5','E5','G5','E5','C5','G4']*2,.28,.5,85);g.save('rosebloom',-15)
# ---------- yachts
@reg
def yacht():
    g=G(4.6);g.p(E+'ship_horn-blast.mp3',.35,1.,0,2.6,1,90,fo=.6,sat=1.6);g.p(E+'motorboat-run.mp3',0,.5,0,4.6,.8,80,fi=.3,fo=1.);g.p(E+'waves-rocks.mp3',0,.6,0,4.6,1,150,fi=.2,fo=1.);g.save('yacht',-15)
@reg
def roseyacht():
    g=G(4.8);g.p(E+'waves-sand.mp3',0,.75,0,4.8,1,150,fi=.3,fo=1.);g.p(B+'seagull-cries.flac',.2,.7,10.6,3.4,1,500,fo=.8);g.p(B+'ship-bell.flac',.1,.8,0,2.,1);g.p(B+'ship-bell.flac',.55,.7,0,2.,1);g.i(21,.9,[['C4','E4','G4'],['F4','A4','C5'],['G4','B4','D5'],['C4','G4','E5']],.85,.8,75);g.save('roseyacht',-15)

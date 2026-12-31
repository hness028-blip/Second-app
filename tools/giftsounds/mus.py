import sys;sys.path.insert(0,'/tmp/g')
from sl import *
import subprocess
NT={n:i for i,n in enumerate(['C','C#','D','D#','E','F','F#','G','G#','A','A#','B'])}
def f(n):return 440*2**((NT[n[:-1]]+12*(int(n[-1])+1)-69)/12)
class M(S):
    def pl(s,t0,n,k=.3,d=2.2,pan=0,br=1.):  # harp / music box string
        fr=f(n) if isinstance(n,str) else n;h=np.clip(s.t-t0,0,99);on=s.t>=t0;x=sum(np.sin(2*np.pi*fr*m*(1+.0004*m*m)*h)*np.exp(-h*(d+m*1.1/br))/m**1.5 for m in range(1,8) if fr*m<15000)*on*(1-np.exp(-h*700));s.put(x,k,pan)
    def arp(s,t0,ns,dt,k=.25,d=2.):
        for i,n in enumerate(ns):s.pl(t0+i*dt,n,k,d,.5*np.sin(i*1.3))
    def ch(s,t0,t1,ns,k=.3,at=.35):s.pad(t0,t1,[f(n) for n in ns],k,at)
    def beat(s,t0,k=.9):s.boom(t0,k,72,42,11,.12);s.boom(t0+.19,k*.72,62,38,12,.1)
    def shim(s,t0,k=.10,n=14,up=True,seed=1):
        g=np.random.default_rng(seed)
        for i in range(n):q=i/n;s.bell(t0+q*.8+g.random()*.05,[1500*2**((q if up else 1-q)*1.6)*g.uniform(.98,1.02)],k*(1-.4*q),6)
    def noise(s,env,a,b,k):
        for ch in(0,1):s.o[ch]+=k*env*N(flt(s.ns(),'band',[a,b]))
    def coins(s,t0,t1,n,k,seed=5):
        g=np.random.default_rng(seed)
        for a in np.sort(g.uniform(t0,t1,n)):
            b=g.uniform(3200,6400);h=np.clip(s.t-a,0,99);s.put(sum(np.sin(2*np.pi*b*r*h)*np.exp(-h*g.uniform(18,40)) for r in(1,1.47,2.09))*(s.t>a),k*g.uniform(.3,1),g.uniform(-.8,.8))
    def brass(s,t0,d,ns,k=.35):
        e=s.ss(t0,t0+.05)*(1-s.ss(t0+d*.75,t0+d));vb=1+.004*np.sin(2*np.pi*5.5*s.t)
        for n in ns:
            fr=f(n);ph=2*np.pi*fr*np.cumsum(vb)/R;s.put(sum(np.sin(ph*m)*np.exp(-((m-3)/4.)**2)/m**.4 for m in range(1,13))*e/len(ns),k)
    def fire(s,t0,t1,k):e=s.ss(t0,t0+.3)*(1-s.ss(t1-.6,t1));s.roar(e,.5,k,1.1)
def dil():
    s=M(8,1);s.ch(0,2.9,['F3','A3','C4','E4'],.35);s.arp(.3,['F4','A4','C5','E5','F5','A5','C6','E6','G6'],.27,.26);s.whoosh(1.4,1.4,.35,500,4000);s.boom(2.8,1.,90,38,3,.5);s.shim(2.8,.12)
    s.ch(2.8,5.2,['C3','G3','C4','E4','G4'],.45,.08);s.ch(5.1,8,['F3','C4','F4','A4','C5'],.5,.1)
    for c in(3.7,4.75,5.5,6.25,7.):s.beat(c)
    s.whoosh(4.3,.45,.8,1200,8000);s.pl(4.75,'C6',.4,3);s.arp(5.15,['F5','A5','C6','F6'],.12,.35);s.arp(6.,['E5','G5','C6','E6','A5','C6','F6'],.24,.24);return s
def ring():
    s=M(8,2);s.boom(.75,.5,110,55,9,.5);s.ch(.1,2.4,['D3','A3','F#4'],.26);s.arp(1.55,['D5','F#5','A5','D6'],.15,.22);s.whoosh(1.5,1.1,.22,400,2500);s.shim(2.3,.14)
    s.ch(2.3,4.4,['G3','B3','D4','F#4'],.42,.2);s.arp(2.5,['G4','B4','D5','F#5','G5','B5','D6','F#6'],.22,.26);s.ch(4.3,8,['D3','A3','D4','F#4','A4'],.55,.08);s.shim(4.35,.16,18);s.boom(4.35,.5,80,40,3,.3)
    for a,b in((4.4,1760),(4.9,2093),(5.4,2349),(6.,2637),(6.6,2349),(7.,2960)):s.bell(a,[b,b*1.5,b*2.76],.12,3)
    s.arp(5.0,['A5','D6','F#6','A6'],.13,.28);s.arp(6.,['F#5','A5','D6','A5','F#6','D6'],.26,.22);return s
def swan():
    s=M(8.5,3);g=np.interp(s.t,[0,2,4,6,8.5],[.6,1,.7,1,.6]);s.noise(g*(.5+.3*np.sin(s.t*1.7)),200,1400,.16)
    s.ch(0,3.6,['A3','C4','E4','G4'],.33,.8);s.arp(.4,['E5','G5','A5','C6','B5','G5','E5','G5','A5','C6'],.31,.24,1.6);s.ch(3.4,6.,['F3','C4','E4','A4'],.42,.3);s.shim(3.4,.10,16);s.arp(3.6,['A5','C6','E6','A6'],.2,.24)
    s.ch(5.9,8.5,['C3','G3','C4','E4','G4'],.48,.3);s.arp(4.7,['E5','G5','C6','E6','G6'],.14,.3);s.arp(5.9,['C5','E5','G5','C6','E6','D6','C6','G5'],.27,.24);return s
def ball():
    s=M(8.5,4);s.noise(.7+.3*np.sin(s.t*1.3),150,900,.13);s.fire(.5,2.2,.16);s.fire(3.4,4.3,.12)
    for i,c in enumerate((['C4','E4','G4'],['A3','C4','E4'],['F3','A3','C4','F4'],['G3','B3','D4','G4'])):s.ch(i*2.05,i*2.05+2.4,c,.36,.2)
    s.arp(.3,['G5','E5','C5','E5','G5','C6','A5','E5','C5','A5','C6','E6','F5','A5','C6','A5','F6','E6'],.25,.27,2.6);s.arp(4.8,['C6','A5','F5','G5','B5','D6','G6','F6','D6','B5','G5','C6'],.27,.27,2.6);s.shim(4.2,.12)
    for a in(4.3,4.8,5.5,5.9,6.5):s.boom(a,.22,170,60,8)
    return s
def lock():
    s=M(8,5);s.ch(0,3.8,['E3','B3','G4'],.26,.6);s.arp(1.05,['B4','E5','G5','B5','E6','G6'],.26,.2);s.shim(1.2,.06,20)
    def click(a,k,b=2600):h=np.clip(s.t-a,0,9);s.put(N(flt(s.ns(),'band',[900,7000]))*np.exp(-h*90)*(s.t>a),k);s.bell(a,[b,b*1.41,b*2.3],k*.25,16)
    for a in(2.72,2.86,3.0):click(a,.4)
    click(3.32,.5,1900);click(3.62,.6,1700);click(3.92,1.6,1100);s.boom(3.92,1.,130,50,5,.8)
    for i in range(16):click(1.8+i*.115,.16,3300+200*(i%4))
    s.ch(3.9,6.,['C3','G3','C4','E4','G4'],.5,.06);s.ch(5.9,8,['G3','D4','G4','B4','D5'],.5,.1);s.shim(3.95,.13)
    for c in(5.,5.7,6.4,7.1):s.beat(c,.7)
    s.arp(4.55,['G5','C6','E6','G6'],.13,.32);s.arp(5.7,['B5','D6','G6','D6','B5','G6'],.25,.24);return s
def kiss():
    s=M(7.5,6);s.ch(0,2.,['F3','A3','C4'],.28);s.arp(.3,['C5','F5','A5','C6','F6'],.24,.24)
    for a,k in((1.95,1.),(3.,1.35)):  # mwah: suction, pop, breath
        h=np.clip(s.t-a,0,9);u=np.clip((s.t-a+.26)/.26,0,1);sq=(u>0)&(u<1);x=np.sin(2*np.pi*np.cumsum(1500+1500*u**2)/R)*.35+N(flt(s.ns(),'band',[1800,6500]))*.7;s.put(x*u**2.5*sq,.55*k)
        p=np.sin(2*np.pi*np.cumsum(420+1500*np.exp(-h*45)*(s.t>a))/R)*np.exp(-h*26)*(s.t>a);s.put(p,1.2*k);s.put(N(flt(s.ns(),'band',[700,5000]))*np.exp(-h*42)*(s.t>a),.9*k);s.put(N(flt(s.ns(),'band',[500,2200]))*s.ss(a+.03,a+.1)*(1-s.ss(a+.12,a+.42)),.22*k)
    s.ch(3.,5.4,['A#3','D4','F4','A4'],.42,.08);s.ch(5.3,7.5,['F3','C4','F4','A4'],.5,.1);s.shim(3.05,.14);s.arp(3.55,['F5','A5','C6','F6'],.12,.33);s.arp(4.3,['D6','C6','A5','F5','A5','C6','F6','A6','C6'],.27,.24)
    for c in(4.6,5.8):s.beat(c,.7)
    return s
def crown():
    s=M(8,7);s.ch(0,3.5,['D3','A3','D4'],.35,.5);s.whine(60+90*s.ss(0,3.5),s.ss(0,2)*(1-s.ss(3.4,3.7)),.22);s.shim(.4,.07,22);s.shim(1.8,.08,22)
    for a,d,c in((.3,.35,['A4','D4']),(.65,.2,['A4','D4']),(.87,.55,['D5','F#4','A4']),(3.58,.9,['D4','F#4','A4','D5']),(4.5,.4,['E4','A4','C#5','E5']),(4.9,.4,['F#4','A4','D5','F#5']),(5.3,2.3,['D4','A4','D5','F#5','A5'])):s.brass(a,d,c,.75)
    s.boom(3.58,1.5,110,34,2.4);s.coins(3.7,7.4,90,.14)
    for a in(4.0,4.25,4.9,5.4,5.7,6.3,6.6):s.boom(a,.35,170,55,7)
    for a in np.arange(2.7,3.55,.06):s.boom(a,.10+.35*(a-2.7),180,110,18,1.2)
    s.bell(3.6,(1174.7,1760,2349),.16);s.bell(5.3,(1480,2217,2960),.16);return s
def chest():
    s=M(8,8);s.noise(np.ones(s.n),60,420,.22);g=np.random.default_rng(3)
    for i in range(34):a=g.uniform(0,7.6);h=np.clip(s.t-a,0,9);b=g.uniform(380,900);s.put(np.sin(2*np.pi*np.cumsum(b*(1+5*np.minimum(h,.1)))/R)*np.exp(-h*26)*(s.t>a),.12,g.uniform(-.7,.7))
    s.boom(.95,1.4,85,30,3.,.9)
    for a in(1.7,1.8,2.05,2.15):s.boom(a,.4,200,110,16,1.)
    cr=np.clip((s.t-2.2)/.6,0,1);e=((cr>0)&(cr<1));s.put(np.sign(np.sin(2*np.pi*np.cumsum(70+45*np.sin(cr*9))/R))*N(flt(s.ns(),'band',[250,1800]))*e,.4)
    s.ch(2.6,8,['C3','G3','E4','G4','C5'],.5,.1);s.boom(2.7,1.,90,35,3,.4);s.shim(2.7,.16,20);s.coins(2.7,7.3,230,.2);s.arp(2.9,['C5','E5','G5','C6','E6','G6','C7'],.12,.28);s.brass(3.8,1.6,['C4','E4','G4','C5'],.4);s.brass(5.4,1.9,['F4','A4','C5'],.4);return s
def castle():
    s=M(8.5,9);s.boom(.1,.6,50,28,.9,.4);s.whoosh(.2,3.2,.35,150,900);s.ch(0,3.5,['A#3','D4','F4'],.35,.8);s.arp(.6,['F5','A#5','D6','F6','D6','A#5','C6','D6','F6','A#6'],.28,.24)
    s.ch(3.4,5.9,['D#3','A#3','D#4','G4','A#4'],.5,.1);s.ch(5.8,8.5,['A#2','F3','A#3','D4','F4'],.55,.1);s.shim(3.5,.16,20);s.arp(3.6,['G5','A#5','D#6','G6','F6','D#6','A#5','F6','D6','A#6'],.24,.28)
    s.brass(3.5,1.1,['D#4','G4','A#4'],.4);s.brass(5.85,2.0,['D4','F4','A#4','D5'],.45)
    for i,a in enumerate((3.7,4.2,4.6,5.1,5.5,5.9,6.3,6.8)):s.whoosh(a-.45,.45,.12,900,4000);s.boom(a,.5,160,50,6)
    s.coins(3.9,7.6,60,.06);return s
def ship():
    s=M(8.5,10);s.noise(.7+.3*np.sin(s.t*1.1),120,1100,.26);s.ch(0,3.2,['D3','A3','F4'],.4,.8)
    for i,(c,a) in enumerate(((['D3','A3','D4','F4'],3.),(['A#2','F3','A#3','D4'],4.4),(['C3','G3','C4','E4'],5.7),(['D3','A3','D4','F#4'],6.9))):s.ch(a,a+1.6,c,.45,.08)
    for a,d,n in((1.2,.5,['D4']),(1.7,.5,['F4']),(2.2,.75,['A4']),(3.,.8,['D5','A4']),(3.8,.35,['C5','G4']),(4.4,.8,['A#4','F4']),(5.2,.4,['A4','D4']),(5.7,.7,['G4','C5']),(6.4,.45,['A4','E5']),(6.9,1.5,['D4','A4','D5','F#5'])):s.brass(a,d,n,.55)
    for a in(4.2,4.45,4.7,4.95):s.boom(a,1.5,120,30,3.4,1.3)
    for a in(4.55,4.85,5.15,5.5,5.85,6.3,6.7):s.boom(a,.35,170,55,7)
    for a in np.arange(.4,8,.65):s.boom(a,.25,75,48,9,.2)
    return s
def phx():
    s=M(8,11);s.fire(0,8,.55);s.whoosh(.2,1.6,1.,200,3000);s.boom(.5,1.3,80,28,2.4)
    # cry of the bird
    for a,d,k in((1.9,.9,.6),(3.0,1.35,1.)):
        u=np.clip((s.t-a)/d,0,1);fr=1500+900*np.sin(np.pi*u**.6)-700*u**2+40*np.sin(2*np.pi*29*s.t);ph=2*np.pi*np.cumsum(fr)/R;e=np.sin(np.pi*u)**.7*((u>0)&(u<1));s.put((np.sin(ph)+.5*np.sin(2*ph)+.3*np.sin(3*ph))*e*(1+.3*np.sin(2*np.pi*43*s.t)),.28*k)
    for i in range(6):s.whoosh(1.3+i*1.208*.5*2-.0,.55,.55,120,900)
    s.boom(2.95,1.7,100,26,2.2);s.ch(0,3.,['D3','F3','A3'],.35,.7);s.ch(2.95,5.6,['A#2','F3','A#3','D4'],.5,.1);s.ch(5.5,8,['D3','A3','D4','F4','A4'],.5,.1);s.brass(2.95,1.3,['D4','F4','A#4'],.5);s.brass(4.3,1.1,['E4','G4','C5'],.5);s.brass(5.5,1.5,['F4','A4','D5'],.55);s.whoosh(6.9,1.1,1.,300,5000);return s
if __name__=="__main__":
  for n in sys.argv[1:]:
    s=globals()[n]();s.save(f'/tmp/g/{n}.wav',1.15);subprocess.run(['ffmpeg','-v','error','-y','-i',f'/tmp/g/{n}.wav','-b:a','128k',f'/tmp/g/{n}.mp3'],check=True);print(n,'ok')

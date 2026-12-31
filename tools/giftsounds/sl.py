import numpy as np,wave,sys
from scipy.signal import butter,sosfilt,fftconvolve
R=44100
def N(x):return x/np.abs(x).max()
def flt(x,k,a):return sosfilt(butter(2,a,k,fs=R,output='sos'),x)
class S:
    def __init__(s,T,seed):s.T=T;s.n=int(R*T);s.t=np.arange(s.n)/R;s.g=np.random.default_rng(seed);s.o=np.zeros((2,s.n))
    def ss(s,a,b):x=np.clip((s.t-a)/(b-a),0,1);return x*x*(3-2*x)
    def ns(s):return s.g.normal(size=s.n)
    def put(s,x,k=1,pan=0):s.o[0]+=x*k*(1-max(0,pan));s.o[1]+=x*k*(1+min(0,pan))
    def roar(s,env,near,k=1,deep=1.):
        for ch in(0,1):
            br=N(flt(np.cumsum(s.ns())*.0+s.ns(),'low',70));low=N(flt(s.ns(),'band',[28/deep,120/deep]));mid=N(flt(s.ns(),'band',[130,950]));hi=N(flt(s.ns(),'band',[1300,6000]))
            fl=1+.4*N(flt(s.ns(),'low',13));cr=np.zeros(s.n);i=s.g.integers(0,s.n,int(330*s.T));cr[i]=s.g.exponential(1,len(i));cr=N(flt(cr,'band',[300,3600]))
            s.o[ch]+=k*env*(1.1*low*fl+.4*br+.7*mid*fl*(.35+.65*near)+.22*hi*near+.5*cr*near)
    def whine(s,f,env,k):
        ph=2*np.pi*np.cumsum(f)/R;x=sum(np.sin(ph*m+m)*a for m,a in((1,1),(1.503,.5),(2.01,.4),(3.02,.18)))*(1+.15*np.sin(2*np.pi*31*s.t));s.put(x*env,k*.4)
    def boom(s,t0,k,f0=95,f1=28,d=2.6,no=1.):
        h=np.clip(s.t-t0,0,99);on=s.t>=t0;f=f1+(f0-f1)*np.exp(-h*9);b=np.sin(2*np.pi*np.cumsum(f*on)/R)*np.exp(-h*d)*on
        for ch in(0,1):n1=N(flt(s.ns(),'band',[50,700]));n2=N(flt(s.ns(),'band',[900,7000]));s.o[ch]+=k*(1.1*b+no*(1.0*n1*np.exp(-h*d*1.3)+.5*n2*np.exp(-h*11))*on*(1-np.exp(-h*900)))
    def whoosh(s,t0,d,k,a=500,b=3000,pan=0):
        u=(s.t-t0)/d;e=np.where((u>0)&(u<1),np.sin(np.clip(u,0,1)*np.pi)**1.5,0);x=N(flt(s.ns(),'band',[a,b]))*e;s.put(x,k,pan)
    def bell(s,t0,fs,k,d=2.6):
        h=np.clip(s.t-t0,0,99);x=sum(np.sin(2*np.pi*f*h)*np.exp(-h*(d+i*.5))/(i*.35+1) for i,f in enumerate(fs))*(s.t>t0);s.put(x,k)
    def pad(s,t0,t1,fs,k,at=.25):
        e=s.ss(t0,t0+at)*(1-s.ss(t1-.8,t1))
        for ch in(0,1):s.o[ch]+=k*e*sum(sum(np.sin(2*np.pi*f*m*(1+.0016*(ch*2-1))*s.t+m*i)/m**1.35 for m in range(1,9)) for i,f in enumerate(fs))/len(fs)
    def save(s,name,drive=1.4,fade=.45):
        ir=s.g.normal(size=(2,int(R*1.6)))*np.exp(-np.arange(int(R*1.6))/R*3.6);o=s.o/np.abs(s.o).max()
        w=np.stack([fftconvolve(o[c],flt(ir[c],'band',[90,4500]))[:s.n] for c in(0,1)]);w/=np.abs(w).max();o=np.tanh((o+.28*w)*drive*1.3);o*=1-s.ss(s.T-fade,s.T-.02);o/=np.abs(o).max()*1.03
        with wave.open(name,'wb') as f:f.setnchannels(2);f.setsampwidth(2);f.setframerate(R);f.writeframes((o.T*32767).astype('<i2').tobytes())

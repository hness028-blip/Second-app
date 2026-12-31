# the sound of each rocket flight: the golden rocket's own sound, lighter for the small ones, with fireworks at the end. snd4.py <1..4>
import numpy as np,wave,sys,subprocess
from scipy.signal import butter,sosfilt
K=int(sys.argv[1]);LEN=[6.0,6.6,7.3,8.0][K-1];R=44100;T=8.0;n=int(R*LEN);t=np.arange(n)/R*T/LEN;g=np.random.default_rng(3+K);P=[1.9,1.5,1.2,1.][K-1]
def ss(a,b):x=np.clip((t-a)/(b-a),0,1);return x*x*(3-2*x)
def bp(x,a,b):return sosfilt(butter(2,[a,b],'band',fs=R,output='sos'),x)
def N(x):return x/np.abs(x).max()
out=[]
for ch in range(2):
    w=g.normal(size=n);br=N(sosfilt(butter(1,60*P,'low',fs=R,output='sos'),w));low=N(bp(w,28*P,110*P));mid=N(bp(g.normal(size=n),140*P,900*P));hi=N(bp(g.normal(size=n),1200,5200))
    fl=1+.45*N(sosfilt(butter(2,14,'low',fs=R,output='sos'),g.normal(size=n)));cr=np.zeros(n);k=g.integers(0,n,2600);cr[k]=g.exponential(1,2600);cr=N(bp(cr,300,3500))
    e=ss(.35,1.15)*(1-.93*ss(4.9,7.0))*(1-ss(7.2,7.95));near=1-ss(4.6,6.6)
    x=(1.1*low+.35*br)*e*fl+.75*mid*e*fl*(.35+.65*near)+.22*hi*e*near+.5*cr*e*near
    x+=np.exp(-np.clip(t-.42,0,9)*5)*(t>.42)*N(bp(g.normal(size=n),40*P,700*P))*1.2+ss(0,.35)*(1-ss(.4,.8))*hi*.25
    c=sum(np.sin(2*np.pi*f*np.clip(t-6.75,0,9)*LEN/T)*np.exp(-np.clip(t-6.75,0,9)*3.4)/(i+1.4) for i,f in enumerate((1318.5,1975.5,2637,3951)))*(t>6.75)
    x=np.tanh(x*(1.1+.1*K))*(.62+.07*K)+c*.11
    for j,t0 in enumerate([6.75,6.85,6.95,6.8,7.0,6.9,7.02,7.05][:[1,3,5,8][K-1]]):
        q=np.clip(t-t0,0,9);on=t>t0;x+=on*(N(bp(g.normal(size=n),60,500))*np.exp(-q*11)*.5+cr*np.exp(-q*4)*.35)
    out.append(x*(1-ss(7.75,7.98)))
a=np.stack(out,1);a/=np.abs(a).max()*[1.7,1.45,1.2,1.03][K-1]
f=f's{K}.wav'
with wave.open(f,'wb') as o:o.setnchannels(2);o.setsampwidth(2);o.setframerate(R);o.writeframes((a*32767).astype('<i2').tobytes())
subprocess.run(['ffmpeg','-y','-loglevel','error','-i',f,'-b:a','96k',f'/home/user/second-app/assets/snd/boxrkt{K}.mp3'],check=True)

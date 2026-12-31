# one sound of its own for every gift: real recordings (CC0) + real instruments (FluidR3 sound font, MIT)
import sys;sys.path.insert(0,'/tmp/g')
import numpy as np,subprocess,struct,wave,os
from scipy.signal import butter,sosfiltfilt
from multiprocessing import Pool
R=44100;B='/tmp/src/b/';E='/tmp/src/e/package/files/';A='/home/user/second-app/assets/snd/';O='/tmp/g/n/'
NT={n:i for i,n in enumerate(['C','C#','D','D#','E','F','F#','G','G#','A','A#','B'])}
def nn(s):return s if isinstance(s,(int,float)) else NT[s[:-1]]+12*(int(s[-1])+1)
_c={}
def rd(f):
    if f not in _c:
        x=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-t','70','-i',f,'-ac','2','-ar',str(R),'-f','f32le','-'],capture_output=True).stdout,np.float32).reshape(-1,2).T.astype(float);_c[f]=x/np.abs(x).max()
    return _c[f]
def fl(x,lo=None,hi=None):
    if lo:x=sosfiltfilt(butter(2,lo,'high',fs=R,output='sos'),x)
    if hi:x=sosfiltfilt(butter(2,hi,'low',fs=R,output='sos'),x)
    return x
class G:
    def __init__(s,T):s.T=T;s.n=int(T*R);s.o=np.zeros((2,s.n));s.m=[];s.t=np.arange(s.n)/R
    def p(s,f,t=0,k=1,a=0,d=None,r=1.,lo=None,hi=None,pan=0,fi=.01,fo=.08,sat=0,rev=False):
        """a piece of a recording: from second a, d long (of the recording), r = speed and pitch"""
        x=rd(f);x=x[:,int(a*R):None if d is None else int((a+d)*R)]
        if r!=1:
            n=int(x.shape[1]/r);x=np.stack([np.interp(np.arange(n)*r,np.arange(x.shape[1]),fl(c,None,min(20000,20000/r)) if r>1 else c) for c in x])
        x=x/(np.abs(x).max()+1e-9)
        if rev:x=x[:,::-1].copy()
        x=fl(x,lo,hi).copy();x/=np.abs(x).max()+1e-9
        if sat:x=np.tanh(x*sat)/np.tanh(sat)
        n=x.shape[1];i=min(int(fi*R),n//2);j=min(int(fo*R),n//2);x[:,:i]*=np.linspace(0,1,i);x[:,n-j:]*=np.linspace(1,0,j)
        q=int(t*R);z=q
        if q<0:x=x[:,-q:];q=0
        n=min(x.shape[1],s.n-q)
        if n>0:s.o[0,q:q+n]+=k*(1-max(0,pan))*x[0,:n];s.o[1,q:q+n]+=k*(1+min(0,pan))*x[1,:n]
    def i(s,pr,t,ns,dt=.25,d=None,v=100,pan=64,ch=None):
        """an instrument: notes one after the other; a list inside = together; None = rest"""
        for j,x in enumerate(ns):
            tt=t+(j*dt if not isinstance(dt,(list,tuple)) else dt[j])
            for y in (x if isinstance(x,(list,tuple)) else [x]):
                if y is not None:s.m.append((pr,tt,nn(y),d or (dt*1.1 if not isinstance(dt,(list,tuple)) else .4),max(1,min(127,int(v))),pan))
    def env(s,pts):s.o*=np.interp(s.t,[a for a,_ in pts],[b for _,b in pts])
    def midi(s,name):
        prs=[];ev=[]
        for pr,*_ in s.m:
            if pr not in prs:prs.append(pr)
        assert len(prs)<=15
        chan={pr:(9 if pr=='dr' else [c for c in range(16) if c!=9][k]) for k,pr in enumerate(prs)}
        for pr in prs:
            if pr!='dr':ev.append((0,0,bytes([0xC0|chan[pr],pr])))
        for pr,t,n,d,v,pan in s.m:
            c=chan[pr];a=int(max(0,t)*960)
            ev+=[(a,1,bytes([0xB0|c,10,pan])),(a,2,bytes([0x90|c,int(n),v])),(a+int(d*960),0,bytes([0x80|c,int(n),0]))]
        ev.sort(key=lambda e:(e[0],e[1]));b=b'\0\xff\x51\3'+(500000).to_bytes(3,'big');l=0
        def vl(n):
            o=[n&127];n>>=7
            while n:o.append(n&127|128);n>>=7
            return bytes(o[::-1])
        for a,_,m in ev:b+=vl(a-l)+m;l=a
        b+=vl(960*3)+b'\xff\x2f\0'
        open(name+'.mid','wb').write(b'MThd'+struct.pack('>IHHH',6,0,1,480)+b'MTrk'+struct.pack('>I',len(b))+b)
        subprocess.run(['fluidsynth','-ni','-q','-g','.7','-r',str(R),'-F',name+'.mw.wav','/usr/share/sounds/sf2/FluidR3_GM.sf2',name+'.mid'],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        w=wave.open(name+'.mw.wav');x=np.frombuffer(w.readframes(w.getnframes()),'<i2').reshape(-1,2).T/32768.;os.remove(name+'.mw.wav');os.remove(name+'.mid');return x
    def save(s,name,lev=-15,mk=1.,fade=.35,br='64k'):
        o=s.o.copy()
        if s.m:
            x=s.midi(O+name);n=min(s.n,x.shape[1]);o[:,:n]+=mk*x[:,:n]/(np.abs(x).max()+1e-9)
        o=fl(o,35);w=int(.4*R);P=(o**2).mean(0);c=np.concatenate([[0],np.cumsum(P)]);e=(c[w:]-c[:-w])/w if s.n>w else np.array([P.mean()])
        g=10**(lev/20)/np.sqrt(np.sort(e)[int(len(e)*.75):].mean());o=np.tanh(o*g*1.05)*.95;f=int(fade*R);o[:,-f:]*=np.linspace(1,0,f)**1.5
        wv=O+name+'.wav'
        with wave.open(wv,'wb') as q:q.setnchannels(2);q.setsampwidth(2);q.setframerate(R);q.writeframes((o.T*32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg','-v','error','-y','-i',wv,'-b:a',br,O+name+'.mp3'],check=True)
D={}
def reg(f):D[f.__name__]=f;return f
def go(n):D[n]();return n

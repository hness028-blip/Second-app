# CP Love (owner 1 Jan): his neon heart line video with the couple of his other video inside.
# First: ffmpeg -i heart.mp4 /tmp/w/h/%03d.png ; ffmpeg -ss 8 -t 16 -i couple.mp4 -vf crop=520:410:60:100 -q:v 2 /tmp/w/k2/%03d.jpg
# Writes 180 pictures to /tmp/cp/sf; the app's picture is every second one, cut to x 20..510, y 36..272 (of 480x360), 404x195, 67 ms.
import numpy as np,glob,os,sys
from PIL import Image,ImageDraw,ImageFilter
from multiprocessing import Pool
W,H=1080,810; Z=W/480; N=180
K=sorted(glob.glob('/tmp/w/k2/*.jpg')); HF=sorted(glob.glob('/tmp/w/h/*.png'))
# best loop: first and last picture of the couple look the same
if __name__=='__main__':
    th=np.stack([np.asarray(Image.open(f).convert('L').resize((65,51))).astype(float) for f in K])
    c=[(np.abs(th[a]-th[b]).mean()+.0,a,b) for a in range(0,60,2) for b in range(360,len(K),2)];c.sort();print(len(K),c[:3]);S,E=42,472
    open('/tmp/cp/loop.txt','w').write(f'{S} {E}')
S,E=map(int,open('/tmp/cp/loop.txt').read().split())
def bez(p0,p1,p2,p3,n=40):
    t=np.linspace(0,1,n)[:,None];p0,p1,p2,p3=map(np.array,(p0,p1,p2,p3));return (1-t)**3*p0+3*t*(1-t)**2*p1+3*t*t*(1-t)*p2+t**3*p3
pts=np.concatenate([bez((791,330),(745,275),(700,271),(675,271)),bez((675,271),(590,271),(547,330),(547,400)),bez((547,400),(547,520),(625,590),(718,655)),
 bez((718,655),(760,680),(850,680),(890,655)),bez((890,655),(960,590),(1047,500),(1047,400)),bez((1047,400),(1047,320),(985,275),(920,275)),bez((920,275),(875,275),(830,290),(791,330))])*W/1440
m=Image.new('L',(W*2,H*2));ImageDraw.Draw(m).polygon([tuple(p*2) for p in pts],fill=255)
M=np.asarray(m.resize((W,H),Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32)/255
y=np.mgrid[0:H,0:W][0]*1440/W
M=M*np.clip((668-y)/75,0,1)**.7
x0,y0=int(540*W/1440),int(264*W/1440); w=int(516*W/1440); h=round(w*410/520)
def one(i):
    u=i/N
    R=lambda f:np.asarray(Image.open(K[max(0,min(len(K)-1,int(round(f))))]).convert('RGB').resize((w,h),Image.LANCZOS)).astype(np.float32)/255
    f=S+u*(E-S); q=R(f); X=14
    if i>=N-X: k=(i-N+X+1)/(X+1); q=q*(1-k)+R(f-(E-S))*k  # soft seam
    c=np.zeros((H,W,3),np.float32);c[y0:y0+h,x0:x0+w]=q
    g=(u*2%1)*71; a,b=int(g),g-int(g)
    L=lambda j:np.asarray(Image.open(HF[j]).convert('RGB').resize((W,H),Image.BICUBIC)).astype(np.float32)/255
    n=L(a)*(1-b)+L(a+1)*b
    al=np.clip((n.max(-1)-.07)/.80,0,1); col=np.clip(n/np.maximum(n.max(-1),.02)[...,None],0,1)
    pn=col*al[...,None]
    pr=pn+c*M[...,None]*(1-pn); A=al+M*(1-al)
    out=np.concatenate([np.clip(pr/np.maximum(A,.01)[...,None],0,1),A[...,None]],-1)
    Image.fromarray((out*255).astype(np.uint8),'RGBA').save(f'/tmp/cp/sf/{i:03d}.png',compress_level=1)
if __name__=='__main__':
    os.makedirs('/tmp/cp/sf',exist_ok=True)
    idx=map(int,sys.argv[1:]) if len(sys.argv)>1 else range(N)
    with Pool(4) as p:p.map(one,idx)

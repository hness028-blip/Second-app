import sys,os,math,subprocess,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
root=sys.argv[1]; dst=sys.argv[2]; W,H=1080,1440; N=32
F='/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf'; AN='/home/user/second-app/fonts/Anton-Regular.ttf'
C=dict(vip1=(200,110,50),vip2=(120,150,220),vip3=(40,190,100),vip4=(150,80,240),vip5=(240,70,140),vip6=(70,170,250),vip7=(50,110,250),vip8=(240,60,30),svip1=(60,130,250),svip2=(30,190,100),svip3=(235,50,60),svip4=(245,140,40),svip5=(240,50,25),svip6=(150,60,250),svip7=(245,170,40),svip8=(70,150,255))
def avatar(d,c):
    y,x=np.mgrid[0:d,0:d]/d; g=np.zeros((d,d,3)); k=np.array(c)/255
    g[:]=(.16+.30*(1-y))[...,None]*(.35+.9*k); im=Image.fromarray((np.clip(g,0,1)*255).astype(np.uint8)).convert('RGBA')
    q=ImageDraw.Draw(im); s=tuple(int(210+45*a) if 0 else int(150+.35*a) for a in c)
    q.ellipse([d*.34,d*.27,d*.66,d*.61],fill=s); q.ellipse([d*.16,d*.66,d*.84,d*1.4],fill=s)
    m=Image.new('L',(d*2,d*2),0); ImageDraw.Draw(m).ellipse([0,0,d*2-1,d*2-1],fill=255); im.putalpha(m.resize((d,d))); return im
def bg(c):
    y,x=np.mgrid[0:H,0:W].astype(np.float32); k=np.array(c)/255
    r=np.hypot((x-W/2)/620,(y-600)/640); base=np.exp(-r*r*1.6)[...,None]*k*.34+np.array([.045,.03,.07])
    beam=np.clip(1-np.abs(x-W/2)/(120+y*.42),0,1)*np.clip(1-y/1250,0,1)*.10; base+=beam[...,None]*(k*.5+.5)
    im=Image.fromarray((np.clip(base,0,1)*255).astype(np.uint8)).convert('RGBA')
    q=ImageDraw.Draw(im,'RGBA')
    for i,(yy,rx,a) in enumerate(((1168,390,255),(1150,390,255))):
        q.ellipse([W/2-rx,yy-58,W/2+rx,yy+58],fill=(58,40,24,255) if i==0 else (28,20,32,255),outline=(225,175,85,255),width=4)
    gl=Image.new('RGBA',(W,H),(0,0,0,0)); ImageDraw.Draw(gl).ellipse([W/2-330,1110,W/2+330,1190],fill=(*c,150)); im.alpha_composite(gl.filter(ImageFilter.GaussianBlur(28))); return im
def grad(txt,size,ca,cb,font=F):
    f=ImageFont.truetype(font,size); b=f.getbbox(txt); w,h=b[2]-b[0]+8,b[3]-b[1]+8; m=Image.new('L',(w,h),0); ImageDraw.Draw(m).text((4-b[0],4-b[1]),txt,fill=255,font=f)
    t=np.linspace(0,1,w)[None,:,None]; g=np.broadcast_to(np.array(ca)*(1-t)+np.array(cb)*t,(h,w,3)).astype(np.uint8); o=Image.fromarray(g).convert('RGBA'); o.putalpha(m); return o
def load(k,s): return [Image.open(f'{root}/{k}/{i:03d}.png').convert('RGBA').resize((s,s),Image.LANCZOS) for i in range(N)]
def ctr(im,o,y): im.alpha_composite(o,((W-o.width)//2,y))
SET=[sys.argv[3]+str(i) for i in range(1,9)]
P=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r','16','-i','-','-r','32','-c:v','libx264','-crf','18','-preset','medium','-pix_fmt','yuv420p','-movflags','+faststart',dst],stdin=subprocess.PIPE)
def put(im): P.stdin.write(im.convert('RGB').tobytes())
def grid(pre):
    b=bg((150,90,60)); ctr(b,grad(pre.upper()+' 1 - 8',60,(255,236,180),(230,150,50)),40); cs=360; pos=[]
    fr=[load(pre+str(i),cs) for i in range(1,9)]; b2=Image.new('RGBA',(W,H),(20,12,26,255)); b2.alpha_composite(b.crop((0,0,W,140)))
    xs=[(0,0),(1,0),(2,0),(0,1),(1,1),(2,1),(.5,2),(1.5,2)]
    for i,(x,y) in enumerate(xs):
        X,Y=int(x*360),int(170+y*410); a=avatar(int(2.06*cs/4.7),C[pre+str(i+1)]); b2.alpha_composite(a,(X+(cs-a.width)//2,Y+(cs-a.width)//2)); pos.append((X,Y))
    for r in range(2):
        for i in range(N):
            im=b2.copy()
            for f,p in zip(fr,pos): im.alpha_composite(f[i],p)
            put(im)
last=None
for k in SET:
    c=C[k]; b=bg(c); s=920; a=avatar(int(2.06*s/4.7),c); y0=170
    b.alpha_composite(a,((W-a.width)//2,y0+(s-a.width)//2)); t=grad(k.upper(),84,(255,240,190),(235,160,60)); ctr(b,t,64)
    nm=grad('AFFI',92,tuple(min(255,int(v*.6+110)) for v in c),(255,225,130),AN); ctr(b,nm,1235)
    fr=load(k,s)
    for r in range(2):
        for i in range(N): im=b.copy(); im.alpha_composite(fr[i],((W-s)//2,y0)); put(im)
    if k[-1]=='8': grid(k[:-1])
P.stdin.close(); P.wait()

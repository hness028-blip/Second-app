import cv2,numpy as np,subprocess,sys
from scipy import ndimage as ni
from PIL import Image,ImageDraw,ImageFont,ImageFilter
sys.argv=['x','/tmp/c/dummy.mp4','none']; src=open('/tmp/b/vidn.py').read(); exec(src[:src.index("P=subprocess")])
K=dict(f1=(236,225,120,(130,70,220)),f4=(234,225,118,(40,170,90)),f5=(232,222,122,(210,60,50)),f7=(235,222,134,(60,90,220)),f8=(238,214,122,(200,90,40)),f2=(247,236,140,(190,130,40)),f3=(244,221,128,(50,180,90)),f6=(242,238,134,(130,80,230)))
BG=np.array([27,25,33],np.float32)
def load(k):
    A=np.stack([cv2.imread(f'/tmp/c/sr/{k}/{i:03d}.png')[...,::-1] for i in range(0,120,2)]).astype(np.float32); D=np.abs(A-BG).max(-1); h,w=D.shape[1:]
    PB=dict(f1=(145,332,323,375),f4=(138,357,329,409),f5=(131,312,340,358),f7=(146,322,336,364),f8=(154,326,317,373),f2=(126,337,364,398),f3=(112,376,360,416),f6=(134,346,342,402))[k]; q=w/480; x0,y0,x1,y1=[round(v*q) for v in PB]
    def solid(d):
        s=ni.binary_closing(np.pad(d>75,20),iterations=4)[20:-20,20:-20]; s[y0:y1,x0:x1]=True
        l,n=ni.label(~s); sz=ni.sum(~s,l,range(1,n+1)); s|=np.isin(l,1+np.where(sz<900)[0])
        l,n=ni.label(s); sz=ni.sum(s,l,range(1,n+1)); s=np.isin(l,1+np.where(sz>400)[0]); return ni.gaussian_filter(ni.binary_erosion(s,iterations=2).astype(np.float32),1.2)
    edge=np.ones((h,w),np.float32); edge[-12:]=0 if k in('f3','f4') else 1; edge[:9]=0 if k in('f5','f7') else 1; out=[]
    for c,d in zip(A,D):
        a=np.maximum(solid(d),np.clip((d-7)/150,0,1))*edge; f=(c-BG*(1-a[...,None]))/np.maximum(a,.05)[...,None]; im=np.concatenate([np.clip(f,0,255),a[...,None]*255],-1).astype(np.uint8); o=Image.new('RGBA',(640,640),(0,0,0,0)); im=Image.fromarray(im,'RGBA').resize((640,round(640*h/w))); o.paste(im,(0,0)); out.append((o,))
    return [o[0] for o in out],h/w
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor as PE
    KK=sorted(K)
    with PE(4) as ex: R=dict(zip(KK,ex.map(load,KK)))
    dst='/tmp/c/all8.mp4'; P=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r','15','-i','-','-c:v','libx264','-crf','23','-pix_fmt','yuv420p','-r','30','-movflags','+faststart',dst],stdin=subprocess.PIPE)
    def put(b,k,x,y,s):   # avatar under, returns paste job; x,y = centre
        cx,cy,r,c=K[k]; q=s/480; asp=R[k][1]; X,Y=round(x-s/2),round(y-s/2); d=round(2*r*q); a=avatar(d,c); b.alpha_composite(a,(round(X+cx*q-d/2),round(Y+cy*asp*q-d/2))); return (k,X,Y,s)
    def play(b,J):
        C={(k,s):[f.resize((s,s),Image.LANCZOS) for f in R[k][0]] for k,_,_,s in J}
        for i in range(60):
            im=b.copy()
            for k,X,Y,s in J: im.alpha_composite(C[(k,s)][i],(X,Y))
            P.stdin.write(im.convert('RGB').tobytes())
            if i in(8,38): im.convert('RGB').resize((432,768)).save(f'/tmp/c/a_{len(J)}_{J[0][0]}_{i}.png')
    for k in KK:
        b=bg([(540,620,560,K[k][3])]); text(b,f'Aap ki video ka frame {k[1]}',58,80); text(b,'SVIP likhai hata di, baqi wahi frame',34,145); J=[put(b,k,540,620,820)]
        text(b,'App mein DP ka bara size',34,1110); text(b,'Mic par size',34,1660)
        J+=[put(b,k,215+325*j,1400,270) for j in range(3)]; play(b,J)
    b=bg([(540,960,900,(120,90,40))]); text(b,'Aathon frames ek saath',54,40)
    play(b,[put(b,k,285+510*(n%2),330+450*(n//2),440) for n,k in enumerate(KK)])
    P.stdin.close(); P.wait()

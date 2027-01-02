# cuts the emblem of the owner's own picture (28 Dec) into body and wings, each on clear ground
import sys,numpy as np
from PIL import Image,ImageDraw,ImageFilter
from scipy import ndimage as nd
a=np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(np.float32)/255;K=1269/700
H,W=a.shape[:2];m=Image.new('L',(W,H));d=ImageDraw.Draw(m);P=lambda l:[(x*K,y*K) for x,y in l]
d.ellipse([c*K for c in(413,165,641,381)],fill=255)
d.polygon(P([(528,118),(562,162),(528,210),(497,162)]),fill=255)
rib=P([(446,374),(611,374),(611,392),(635,392),(624,420),(634,446),(600,444),(568,436),(560,429),(497,429),(488,436),(456,446),(426,458),(434,425),(421,393),(446,393)]);d.polygon(rib,fill=255)
S=np.asarray(m.filter(ImageFilter.GaussianBlur(1.3))).astype(np.float32)/255
hi,lo=a.max(-1),a.min(-1)
w=(lo>.30)&((hi-lo)/np.maximum(hi,.01)<.42)&(a[...,2]>a[...,0]*.93)
w=nd.binary_closing(w,iterations=5)|w;box=np.zeros_like(w);box[int(150*K):int(400*K),int(370*K):int(690*K)]=1;w&=box;w&=(S<.5)
L,n=nd.label(w);sz=nd.sum(w,L,range(1,n+1));keep=np.isin(L,[i+1 for i,s in enumerate(sz) if s>1500]);keep=nd.binary_fill_holes(keep)
wa=nd.gaussian_filter(nd.binary_erosion(keep,iterations=1).astype(np.float32),1.0)
# no green light left on the white feathers
c=a.copy();c[...,1]=np.minimum(c[...,1],np.maximum(c[...,0],c[...,2])*1.03)
def out(col,al,n,b):
    x0,y0,x1,y1=[int(v*K) for v in b];Image.fromarray((np.dstack([col,al])[y0:y1,x0:x1]*255).clip(0,255).astype('uint8')).save(n)
cx=530;B=(360,105,700,475);yy,xx=np.mgrid[0:H,0:W]
out(c,wa*(xx<cx*K),'wl.png',B);out(c,wa*(xx>=cx*K),'wr.png',B)
# the gold of the frame a little rose, like the recording
g=a.copy();r_,g_,b_=a[...,0],a[...,1],a[...,2];gold=np.clip((r_-b_-.15)/.25,0,1)*np.clip((r_-g_+.10)/.15,0,1)
dist=np.hypot((xx/K-527)/114,(yy/K-273)/108);ring=np.clip((dist-.84)/.05,0,1)*(yy/K<372)
q=(gold*ring)[...,None];g=g*(1-q)+np.clip(np.stack([r_*1.0,g_*.80+.02,b_*.75+.24*r_],-1),0,1)*q
out(g,S,'body.png',B)

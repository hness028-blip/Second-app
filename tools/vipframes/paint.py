import numpy as np
from PIL import Image,ImageDraw,ImageFilter
from scipy import ndimage as ni
A='/home/user/second-app/assets/'
def rmp(l,cols):
    x=np.linspace(0,1,len(cols)); return np.stack([np.interp(l,x,[c[j] for c in cols]) for j in range(3)],-1)
GOLD=[(.07,.02,.0),(.36,.14,.01),(.76,.40,.04),(1,.71,.20),(1,.86,.40),(1,.96,.70)]
def lum(a): return a[...,0]*.35+a[...,1]*.5+a[...,2]*.15
def norm(l,m,lo=3,hi=99): a,b=np.percentile(l[m>.5],[lo,hi]); return np.clip((l-a)/(b-a),0,1)
def toimg(rgb,a): return Image.fromarray((np.clip(np.concatenate([rgb,a[...,None]],-1),0,1)*255).astype(np.uint8),'RGBA')
def up(im,s):
    im=im.resize((round(im.width*s),round(im.height*s)),Image.LANCZOS); a=im.getchannel('A'); o=im.convert('RGB').filter(ImageFilter.UnsharpMask(2,65,2)).convert('RGBA'); o.putalpha(a); return o
def lionhead(size):
    g=Image.open(A+'ga_lionrun.webp'); out=[]
    ix=[round(59-15*np.sin(np.pi*min(1,max(0,(i/32-.12)/.80)))**.7) for i in range(32)]
    fr={}
    for i in set(ix):
        g.seek(i); im=g.convert('RGBA').crop((8,40,360,440)); a=np.asarray(im).astype(np.float32)/255; H,W=a.shape[:2]
        Y,X=np.mgrid[0:H,0:W]; cx,cy=172,178; th=np.arctan2(X-cx,cy-Y); r=np.hypot((X-cx)/1.0,(Y-cy)/1.12)
        edge=158+9*np.sin(th*17)+7*np.sin(th*29+1)-12*np.clip(np.cos(th-np.pi)*-1,0,1)
        m=np.clip((edge-r)/5,0,1)*ni.grey_erosion(a[...,3],3); l=norm(ni.gaussian_filter(lum(a),.6),m); l=np.clip((l-.5)*1.15+.42,0,1)
        red=np.clip((a[...,0]-a[...,1]*1.45)*3,0,1)*np.exp(-((X-cx+20)/60)**2-((Y-200)/70)**2)   # keep the mouth red
        c=rmp(l,GOLD); c=c*(1-red[...,None]*.6)+a[...,:3]*np.array([1.1,.55,.4])*red[...,None]*.6
        c*=(.62+.38*np.clip((edge-r)/38,0,1))[...,None]          # rounder: darker toward the edge
        fr[i]=up(toimg(c,m),size/W)
    return [fr[i] for i in ix]
def poly(im,pts,extra=None,feather=.7,k=4):
    m=Image.new('L',(im.width*k,im.height*k),0); d=ImageDraw.Draw(m); d.polygon([(x*k,y*k) for x,y in pts],fill=255)
    if extra: extra(d,k)
    m=np.asarray(m.filter(ImageFilter.GaussianBlur(feather*k)).resize(im.size,Image.LANCZOS)).astype(np.float32)/255; return np.clip((m-.25)/.6,0,1)
def cornerlion(size):
    im=Image.open(A+'top_family.webp').convert('RGBA').crop((0,55,125,255))
    P=[(34,28),(42,22),(52,19),(62,22),(70,26),(78,35),(85,44),(88,48),(86,55),(84,61),(82,66),(87,74),(88,80),(97,78),(104,80),(107,86),(104,92),(98,95),(92,92),(82,95),(72,100),(74,104),(82,102),(90,101),(88,107),(80,113),(70,121),(70,128),(76,138),(75,148),(70,156),(66,164),(73,173),(64,176),(56,168),(54,158),(57,150),(50,146),(46,150),(40,158),(33,166),(32,176),(35,186),(34,190),(24,190),(22,184),(22,170),(26,158),(24,146),(26,134),(31,122),(38,112),(41,100),(36,92),(30,76),(28,64),(28,50),(28,40)]
    def tail(d,k):
        d.line([(x*k,y*k) for x,y in((24,92),(26,100),(23,109),(16,115),(11,121),(10,128),(14,134),(22,136),(28,132))],fill=255,width=int(3.4*k),joint='curve'); d.polygon([(x*k,y*k) for x,y in((9,76),(15,82),(24,89),(27,97),(20,97),(12,91))],fill=255)
    m=poly(im,P,tail); a=np.asarray(im).astype(np.float32)/255; l=norm(a[...,1]*.8+a[...,0]*.2,m,4,98); l=np.clip((l-.5)*1.05+.56,0,1); return up(toimg(rmp(l,GOLD),m),size/200)
def dragon(size):
    im=Image.open(A+'vipent_14.webp').convert('RGBA').crop((320,0,482,150))
    P=[(16,88),(20,72),(14,60),(12,50),(14,40),(19,45),(19,30),(21,20),(25,30),(29,14),(35,3),(38,0),(40,6),(36,22),(41,22),(48,9),(49,14),(45,26),(54,14),(64,1),(63,10),(72,1),(74,4),(66,18),(80,6),(90,0),(93,0),(92,6),(84,16),(101,9),(90,20),(109,15),(98,24),(118,27),(104,32),(95,30),(84,40),(104,41),(88,50),(101,56),(85,61),(99,67),(84,71),(90,77),(80,78),(87,84),(74,84),(76,90),(66,89),(58,91),(46,99),(38,106),(30,111),(24,108),(18,100),(15,94)]
    m=poly(im,P,None,.5); a=np.asarray(im).astype(np.float32)/255; H,W=m.shape; Y,X=np.mgrid[0:H,0:W]
    l=norm(lum(a),m,2,98.5)**.68; l=np.clip((l-.5)*1.2+.52,0,1)
    snout=np.clip(1-np.hypot(X-28,Y-90)/42,0,1)[...,None]; crest=np.clip((Y*-1+48)/48,0,1)[...,None]; side=np.clip((X-62)/40,0,1)[...,None]
    pink=rmp(l,[(.10,.0,.16),(.42,.05,.50),(.85,.28,.80),(1,.70,.88),(1,.97,1)]); gold=rmp(l,[(.20,.05,.02),(.62,.24,.12),(1,.60,.35),(1,.85,.62),(1,1,.92)]); cy=rmp(l,[(.02,.03,.28),(.05,.25,.80),(.20,.68,1),(.68,.93,1),(1,1,1)]); vi=rmp(l,[(.05,.0,.25),(.26,.08,.80),(.55,.32,1),(.82,.75,1),(1,1,1)])
    c=pink*(1-crest)+vi*crest; band=(.5+.5*np.sin(X*.16+Y*.05))[...,None]; c=c*(1-side*.8)+(cy*band+vi*(1-band))*side*.8; c=c*(1-crest*band*.7)+cy*crest*band*.7; c=c*(1-np.clip(snout*1.5,0,.85))+gold*np.clip(snout*1.5,0,.85)
    eye=np.exp(-((X-53)**2+(Y-64)**2)/18)[...,None]; c=c*(1-eye)+np.array([.55,1,1])*eye
    o=up(toimg(c,m),size/W); return o
if __name__=='__main__':
    W=Image.new('RGBA',(1300,420),(40,20,50,255)); h=lionhead(260); W.alpha_composite(h[0],(0,20)); W.alpha_composite(h[15],(270,20)); W.alpha_composite(cornerlion(250),(560,20)); W.alpha_composite(dragon(400),(800,10)); W.save('/tmp/b/pt.png')

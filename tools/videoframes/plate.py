# the eight frames cut out of the owner's video 6058.mp4 (ex5.py, ex3b.py -> A8..A15.npz) without the VIP number on the plate
# -> assets/frame_pulse_w1..w8 (36 WebPs 448 px in a zip + one 320 px still)     the npz come from compose.py (made sharp by sharp.py); usage: toapp.py <folder with A*.npz> <assets folder> [numbers]
import sys,io,zipfile,numpy as np,cv2
from PIL import Image
SRC,OUT=(sys.argv+["",""])[1:3]
def plate(o,ax,v):
    """takes the letters off: every column of the plate keeps its own plate colour, so the light still runs over it"""
    hw,y0,y1=(125,135,206) if v==1 else (121,137,199); x0,x1=int(ax)-hw,int(ax)+hw+1; R=o[:,y0:y1,x0:x1,:3].astype(np.float32); N,h,w,_=R.shape
    med=np.median(R,0); k=med[6:-6,14:-14].reshape(-1,3); _,l,c=cv2.kmeans(k,2,None,(3,50,.1),5,cv2.KMEANS_PP_CENTERS)
    gold=np.float32([130,190,230]); a=int(np.argmin(np.linalg.norm(c-gold,axis=1))); d=c[a]-c[1-a]; d/=np.linalg.norm(d); print('  plate',c[1-a].round(),'letters',c[a].round())
    m=Image.new('L',(w*4,h*4),0)
    from PIL import ImageDraw
    ImageDraw.Draw(m).rounded_rectangle([12,14,w*4-12,h*4-14],radius=84,fill=255); m=np.asarray(m.resize((w,h),Image.LANCZOS)).astype(np.float32)/255; m=cv2.GaussianBlur(m,(0,0),1.6)[...,None]
    shade=(1.10-.28*np.linspace(0,1,h)**1.3)[:,None,None]; C=[]
    for f in R:
        p=f[8:-8]; t=p@d; s=np.sort(t,0)[int(len(p)*.18)]; wt=(t<=s[None]).astype(np.float32); u=(t.min(0)-np.percentile(t,8)); q=np.exp(-np.clip(u,0,None)/18)   # columns full of a letter count less
        num=cv2.GaussianBlur(((p*wt[...,None]).sum(0)/wt.sum(0)[:,None]*q[:,None])[None],(0,0),34,borderType=cv2.BORDER_REPLICATE)[0]; C.append(num/cv2.GaussianBlur(q[None],(0,0),34,borderType=cv2.BORDER_REPLICATE)[0][:,None])
    C=np.stack(C); C=(np.roll(C,1,0)+2*C+np.roll(C,-1,0))/4;
    if v==5: C=C*.45+np.float32([104,112,30])*.72     # its plate is teal, the dark moments come from the light going by
    out=o.copy()
    for i in range(N): out[i,y0:y1,x0:x1,:3]=np.clip(R[i]*(1-m)+C[i][None]*shade*m,0,255); 
    out[:,y0:y1,x0:x1,3]=np.maximum(out[:,y0:y1,x0:x1,3],(m[None,...,0]*255).astype(np.uint8)); return out
if __name__=='__main__':
    for v in [int(x) for x in sys.argv[3:]] or range(1,9):
        z=np.load(f'{SRC}/A{v+7}.npz'); o=z['o']; ax=float(z['ax'])*2+.5; cy=2*192+.5; o=plate(o,ax,v); S=724
        M=np.float32([[1,0,S/2-ax],[0,1,S/2-cy]]); b=0; F=[]
        for j in range(36):
            q=o[j%len(o)].astype(np.float32); al=q[...,3:]/255; p=np.concatenate([q[...,:3]*al,q[...,3:]],-1); p=cv2.warpAffine(p,M,(S,S),flags=cv2.INTER_LINEAR); p=cv2.resize(p,(448,448),interpolation=cv2.INTER_AREA)
            a=p[...,3:]/255; F.append(Image.fromarray(np.concatenate([p[...,2::-1]/np.maximum(a,1/255),p[...,3:]],-1).clip(0,255).round().astype(np.uint8)))
        A=np.stack([np.asarray(f)[...,3] for f in F]).max(0); ys,xs=np.where(A>40)
        with zipfile.ZipFile(f'{OUT}/frame_pulse_w{v}.zip','w',zipfile.ZIP_STORED) as zf:
            for j,f in enumerate(F): s=io.BytesIO(); f.save(s,'WEBP',quality=88,alpha_quality=92,method=5); b+=s.tell(); zf.writestr(zipfile.ZipInfo(f'{j:03d}.webp',(2027,1,2,0,0,0)),s.getvalue())
        F[0].resize((320,320),Image.LANCZOS).save(f'{OUT}/frame_pulse_w{v}.png',optimize=True); print(v,'box',xs.min(),ys.min(),xs.max(),ys.max(),'hole %.3f'%(2*190/S),round(b/1e6,2),'MB',flush=True)

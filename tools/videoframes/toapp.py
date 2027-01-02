# fin/A8..A15.npz (fine.py) -> assets/frame_pulse_w1..w8: 36 WebPs 512 px in a zip + one 320 px still.   usage: toapp.py <assets folder>
import sys,io,zipfile,numpy as np,cv2
from PIL import Image
for v in range(1,9):
    z=np.load(f'fin/A{v+7}.npz'); o=z['o']; S=362*3; M=np.float32([[1,0,S/2-float(z['ax'])*3-1],[0,1,S/2-192*3-1]]); F=[]; b=0
    for q in o:
        q=q.astype(np.float32); al=q[...,3:]/255; p=cv2.warpAffine(np.concatenate([q[...,:3]*al,q[...,3:]],-1),M,(S,S)); p=cv2.resize(p,(512,512),interpolation=cv2.INTER_AREA); a=p[...,3:]/255
        F.append(Image.fromarray(np.concatenate([p[...,2::-1]/np.maximum(a,1/255),p[...,3:]],-1).clip(0,255).round().astype(np.uint8)))
    A=np.stack([np.asarray(f)[...,3] for f in F]).max(0); ys,xs=np.where(A>40)
    with zipfile.ZipFile(f'{sys.argv[1]}/frame_pulse_w{v}.zip','w',zipfile.ZIP_STORED) as zf:
        for j,f in enumerate(F): s=io.BytesIO(); f.save(s,'WEBP',quality=88,alpha_quality=92,method=5); b+=s.tell(); zf.writestr(zipfile.ZipInfo(f'{j:03d}.webp',(2027,1,2,0,0,0)),s.getvalue())
    F[0].resize((320,320),Image.LANCZOS).save(f'{sys.argv[1]}/frame_pulse_w{v}.png',optimize=True); print(v,len(F),'box',xs.min(),ys.min(),xs.max(),ys.max(),round(b/1e6,2),'MB',flush=True)

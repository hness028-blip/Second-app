import numpy as np,cv2,sys,os
import matte
from up import Up
r=int(sys.argv[1]); os.makedirs('srq',exist_ok=True); u=Up('realesrgan-x4plus'); J=[int(round(j*60/36))%60 for j in range(36)]
# coarse to fine: every frame's first third first, so a half-finished run shows flicker early
W=[(k,j) for j in J for k in range(15,7,-1)][r::4]; C={}
for k,j in W:
    f=f'srq/{k}_{j:02d}.png'
    if os.path.exists(f): continue
    if k not in C: q,ax=matte.proc(k); C[k]=np.clip(q[J],0,255).astype(np.uint8)
    o=u(cv2.resize(C[k][J.index(j)],(174,198),interpolation=cv2.INTER_AREA)[...,::-1])[...,::-1]
    cv2.imwrite(f,cv2.resize(o,(696,790),interpolation=cv2.INTER_AREA))

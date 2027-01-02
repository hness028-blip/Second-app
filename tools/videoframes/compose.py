import numpy as np,cv2,os,sys,matte
J=[int(round(j*60/36))%60 for j in range(36)]
for k in [int(a) for a in sys.argv[1:]] or range(8,16):
    q,ax=matte.proc(k); big=[None]*60
    for j in J:
        f=f'srq/{k}_{j:02d}.png'
        if os.path.exists(f): big[j]=cv2.imread(f)
    o,st,c=matte.rgba(q,ax,last=k>=13,big=big); np.savez(f'srA/A{k}.npz',o=o,ax=ax); print(k,len(o),flush=True)

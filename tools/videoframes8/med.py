import cv2,numpy as np
F=np.load('/tmp/c/F.npy'); B=dict(f1=(12,0,168,150),f2=(192,0,344,148),f3=(366,0,526,150),f4=(548,0,704,150),f5=(14,148,168,304),f6=(188,148,348,304),f8=(366,148,528,304),f7=(548,146,704,304))
T=[]
for k,(a,b,c,d) in B.items():
    G=F[:,b:d,a:c].astype(np.float32); base=G[60:180]; st=[base]; of=[]
    for n in range(1,6):
        best=None
        for o in range(-4,5):
            s=60+120*n+o
            if s+120>len(G): continue
            e=np.abs(G[s:s+120,::4,::4]-base[:,::4,::4]).mean()
            if best is None or e<best[0]: best=(e,s)
        if best: st.append(G[best[1]:best[1]+120]); of.append(best[1]-60-120*n)
    L=np.median(np.stack(st),0); np.save(f'/tmp/c/{k}.npy',L); print(k,of); T.append(cv2.resize(np.median(L,0).astype(np.uint8),(480,480),interpolation=cv2.INTER_LANCZOS4))
cv2.imwrite('/tmp/c/med.png',np.vstack([np.hstack(T[:4]),np.hstack(T[4:])]))

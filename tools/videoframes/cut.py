import cv2,numpy as np,sys
import ex3
B={13:(20,1740),12:(716,1346),11:(366,1346),10:(20,1346),9:(716,949),8:(366,949)}
T=np.load('ex/T.npy'); n=np.searchsorted(T,10300); P=3022.; K=60
c=cv2.VideoCapture('/mnt/user-data/uploads/8227dfc5-6058.mp4'); S={k:[] for k in B}
for _ in range(n):
    f=c.read()[1]
    for k,(x,y) in B.items(): S[k].append(f[y:y+395,x:x+348].copy())
for k in B:
    G=np.stack(S.pop(k)).astype(np.float32); sm=np.stack([cv2.GaussianBlur(g,(0,0),2)[::3,::3] for g in G]); R=[];cnt=[]
    for b in range(K):
        i=int(np.argmin(abs(T[:n]-3000-b*P/K))); got=[G[i]]; w=[1.]
        for q in(-1,1,2):
            js=np.where(abs(T[:n]-T[i]-q*P)<75)[0]
            if len(js)==0: continue
            e=[abs(sm[j]-sm[i]).mean() for j in js]
            if min(e)<9: got.append(G[js[int(np.argmin(e))]]); w.append(1/(1+min(e)/4))
        cnt.append(len(got)); R.append(np.average(got,0,weights=w))
    np.save(f'ex/R{k}.npy',np.stack(R)); print(k,np.bincount(cnt),flush=True)

import cv2,numpy as np
# in 480-px view units: text x0,x1 ; y0,y1 ; clean margins left (a,b) and right (a,b)
P=dict(f2=(148,332,350,410,(137,146),(334,343)),f3=(166,314,396,442,(146,162),(318,336)),f6=(142,338,356,414,(138,142),(338,342)))
SZ=dict(f2=(152,148),f3=(160,150),f6=(160,156))
def clean(k,L):
    w,h=SZ[k]; x0,x1,y0,y1,l,r=P[k]; X=lambda v:int(round(v*w/480)); Y=lambda v:int(round(v*h/480)); L=L.copy()
    a,b=X(x0),X(x1); u=np.linspace(0,1,b-a)[None,None,:,None]
    le=np.median(L[:,Y(y0):Y(y1),X(l[0]):max(X(l[1]),X(l[0])+2)],2); ri=np.median(L[:,Y(y0):Y(y1),X(r[0]):max(X(r[1]),X(r[0])+2)],2)
    f=le[:,:,None]*(1-u)+ri[:,:,None]*u; f=np.stack([cv2.GaussianBlur(q.astype(np.float32),(0,0),1.1) for q in f]); reg=L[:,Y(y0):Y(y1),a:b]
    m=(np.abs(reg-f).max(-1)>22).any(0) if 0 else (np.median(np.abs(reg-f).max(-1),0)>14); m=cv2.dilate(m.astype(np.float32),np.ones((3,5))); e=np.minimum(np.arange(b-a),np.arange(b-a)[::-1]); m=(cv2.GaussianBlur(m,(0,0),.7)*np.clip((e+1)/4,0,1))[None,...,None]
    L[:,Y(y0):Y(y1),a:b]=reg*(1-m)+f*m; return L
if __name__=='__main__':
    import ncnn,time,sys
    out=[]
    for k in P:
        L=clean(k,np.load(f'{k}.npy')); np.save(f'{k}c.npy',L); im=np.clip(L[30],0,255).astype(np.uint8); row=[cv2.resize(im,(640,640),interpolation=cv2.INTER_LANCZOS4)]
        for m in('realesrgan-x4plus-anime','realesrgan-x4plus'):
            net=ncnn.Net(); net.opt.num_threads=4; net.load_param(f'dl/x/models/{m}.param'); net.load_model(f'dl/x/models/{m}.bin'); t=time.time(); ex=net.create_extractor(); pad=cv2.copyMakeBorder(im,8,8,8,8,cv2.BORDER_REPLICATE); ex.input('data',ncnn.Mat(np.ascontiguousarray((pad[...,::-1]/255).astype(np.float32).transpose(2,0,1))).clone()); _,o=ex.extract('output'); o=np.clip(np.array(o).transpose(1,2,0)[32:-32,32:-32,::-1]*255,0,255).astype(np.uint8); print(k,m,o.shape,round(time.time()-t,1),flush=True); row.append(cv2.resize(o,(640,640),interpolation=cv2.INTER_AREA))
        out.append(np.hstack(row))
    cv2.imwrite('sr.png',np.vstack(out))

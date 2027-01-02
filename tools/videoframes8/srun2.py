import cv2,numpy as np,ncnn,sys,os
from clean2 import *
k,r=sys.argv[1],int(sys.argv[2]); L=clean(k,np.load(f'{k}.npy')); d=f'sr/{k}'; os.makedirs(d,exist_ok=True)
net=ncnn.Net(); net.opt.num_threads=1; net.opt.use_fp16_packed=net.opt.use_fp16_storage=net.opt.use_fp16_arithmetic=False; net.opt.use_bf16_storage=False; m='dl/x/models/realesrgan-x4plus-anime'; net.load_param(m+'.param'); net.load_model(m+'.bin')
for i in range(r*2,120,8):
    if os.path.exists(f'{d}/{i:03d}.png'): continue
    im=np.clip(L[i],0,255).astype(np.uint8); ex=net.create_extractor(); p=cv2.copyMakeBorder(im,8,8,8,8,cv2.BORDER_REPLICATE); arr_=np.ascontiguousarray((p[...,::-1]/255).astype(np.float32).transpose(2,0,1)); mt=ncnn.Mat(arr_); mc=mt.clone(); ex.input('data',mc); _,om=ex.extract('output'); o=np.clip(np.array(om,copy=True).transpose(1,2,0)[32:-32,32:-32,::-1]*255,0,255).astype(np.uint8); cv2.imwrite(f'{d}/{i:03d}.png',o)

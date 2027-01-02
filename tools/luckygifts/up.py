import ncnn,numpy as np,sys
from PIL import Image,ImageFilter
class Up:
    def __init__(s,n):
        s.n=ncnn.Net(); s.n.opt.num_threads=4; s.n.opt.use_vulkan_compute=False
        s.n.opt.use_fp16_packed=s.n.opt.use_fp16_storage=s.n.opt.use_fp16_arithmetic=False
        s.n.load_param(f'm/{n}.param'); s.n.load_model(f'm/{n}.bin')
    def __call__(s,im):
        p=8; x=np.ascontiguousarray(np.pad(im,((p,p),(p,p),(0,0)),'edge').astype(np.float32).transpose(2,0,1)/255); e=s.n.create_extractor(); M0=ncnn.Mat(x); M1=M0.clone(); e.input('data',M1); _,r=e.extract('output'); r=r.clone(); o=np.array(r,copy=True).transpose(1,2,0).copy(); k=o.shape[0]//x.shape[1]; return (np.clip(o,0,1)*255).round().astype(np.uint8)[p*k:-p*k,p*k:-p*k]

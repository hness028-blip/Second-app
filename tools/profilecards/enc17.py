import sys,io,numpy as np
K=sys.argv[1:]; sys.argv=['x','none']; src=open('/tmp/w/src/comp17.py').read(); exec(src[:src.index("if sys.argv[1]=='still'")])
cv2.setNumThreads(1); O='/tmp/w/out/'; n=30
def sv(fr,f,q): fr[0].save(O+f,'WEBP',save_all=True,append_images=fr[1:],duration=100,loop=0,quality=q,method=4,allow_mixed=False)
for k in K:
    start(k)
    fr=[Image.fromarray(np.clip(head(i/n),0,255).astype(np.uint8),'RGBA').resize((500,296),Image.LANCZOS) for i in range(n)]
    sv(fr,f'vcard_wing_{k}.webp',62); fr[0].resize((340,201),Image.LANCZOS).save(O+f'still_vcard_{k}.webp','WEBP',quality=72,method=6)
    sv([Image.fromarray(np.clip(body(i/n),0,255).astype(np.uint8)).resize((300,int(300*h2/540)),Image.LANCZOS) for i in range(n)],f'vcard_body_{k}.webp',60)
    if True:
        fr=[]
        for i in range(n):
            c=np.clip(flames(i/n),0,255); a=c.max(-1); fr.append(Image.fromarray(np.dstack([c/np.maximum(a,1)[...,None]*255,a]).astype(np.uint8),'RGBA').resize((240,133),Image.LANCZOS))
        sv(fr,f'vcard_fire_{k}.webp',42)

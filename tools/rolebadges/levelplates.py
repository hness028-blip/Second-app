from PIL import Image,ImageFilter
import numpy as np,colorsys
A='/home/user/second-app/assets/'
# tier: top colour, bottom colour of the glass inside the dark plate
C=[('#1FC97E','#04603A'),('#2F9BFF','#0A2F9E'),('#FF7A3C','#A81E08'),('#A35CFF','#4310A8'),('#FF4157','#8A0620'),('#6C78FF','#251C9C'),
   ('#17C6C0','#04576B'),('#FF5A2E','#8E0A12'),('#3FAE8C','#0E4A4E'),('#2C86F0','#101F86'),('#9A3CF0','#3A0A86')]
h=lambda s:np.array([int(s[i:i+2],16) for i in(1,3,5)],float)
def do(t):
    im=Image.open(A+f'lvsend_{t}.png').convert('RGBA');a=np.array(im).astype(float);H,W=a.shape[:2]
    mx=a[...,:3].max(2);al=a[...,3]
    dark=((mx<62)&(al>200))
    # the inside of the plate: dark, connected to the middle where the number stands
    d=Image.fromarray((dark*255).astype('uint8')).filter(ImageFilter.MedianFilter(5));d=np.array(d)>0
    from collections import deque
    seen=np.zeros_like(d);q=deque();
    for x in range(int(W*.5),int(W*.85)):
        for y in range(int(H*.36),int(H*.64)):
            if d[y,x] and not seen[y,x]: seen[y,x]=1;q.append((y,x))
    while q:
        y,x=q.popleft()
        for v,u in((y+1,x),(y-1,x),(y,x+1),(y,x-1)):
            if 0<=v<H and int(W*.30)<=u<W and d[v,u] and not seen[v,u]: seen[v,u]=1;q.append((v,u))
    # one clean window: top and bottom edge of the inside, evened out (light spots on the old plate leave no holes)
    xs=np.where(seen.any(0))[0];x0,x1=xs.min(),xs.max();T=np.full(W,H);B=np.full(W,-1)
    for x in range(x0,x1+1):
        r=np.where(seen[:,x])[0]
        if len(r): T[x],B[x]=r.min(),r.max()
    f=lambda v,x,n,p:np.percentile(v[max(x0,x-min(n,x1-x)):x+min(n,x1-x)+1],p)
    win=np.zeros((H,W),float)
    for x in range(x0,x1+1):
        t0,b0=f(T,x,48,28),f(B,x,48,72)
        win[int(t0)+1:int(b0),x]=1
    m=np.array(Image.fromarray((win*255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.6)))/255.*(al/255)
    m*=np.clip((175-mx+np.minimum(a[...,:3].min(2),90))/60,0,1)*0+np.clip((215-(mx-a[...,:3].min(2)))/60,0,1)   # glowing rim lines stay
    ys=np.where(win.any(1))[0];y0,y1=ys.min(),ys.max();yy=np.clip((np.arange(H)-y0)/(y1-y0),0,1)[:,None,None]
    base=h(C[t][0])*(1-yy)+h(C[t][1])*yy
    gl=np.exp(-((yy-.17)/.10)**2)*.34   # glass light near the top
    base=base+(255-base)*gl
    base=base*(.9)+a[...,:3]*.75          # keeps his own light on the plate
    fade=np.clip((np.arange(W)/W-.30)/.14,0,1)[None,:]   # soft where the emblem stands
    k=(m*fade)[...,None]
    a[...,:3]=np.clip(a[...,:3]*(1-k)+base*k,0,255)
    return im,Image.fromarray(a.astype('uint8'))
if __name__=='__main__':
    import os;os.makedirs('/tmp/w/lv',exist_ok=True)
    S=Image.new('RGB',(1500,1000),(62,38,95))
    for t in range(11):
        o,n=do(t);n.save(f'/tmp/w/lv/lvsend_{t}.png')
        x=(t%3)*500;y=(t//3)*245
        for i,p in enumerate((o,n)):
            p=p.resize((240,round(240*p.height/p.width)));S.paste(p,(x+i*248,y+5),p)
            s=p.resize((round(p.width*50/p.height),50),1);S.paste(s,(x+i*248+40,y+140),s)
    S.save('/tmp/w/s.png')

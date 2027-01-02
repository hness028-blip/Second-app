# second round: letters off the plate, second sharpening pass, structure kept under the light, richer gold, clean edge -> fin/A<k>.npz (36 RGBA, 3x)
import numpy as np,cv2,os,sys,importlib.util,matte
from up import Up
import plate
J=[int(round(j*60/36))%60 for j in range(36)]; S=3; B=lambda a,s:cv2.GaussianBlur(a,(0,0),s)
def gems(w=300,h=72):
    from PIL import Image,ImageDraw
    z=4; im=Image.new('RGBA',(w*z,h*z)); d=ImageDraw.Draw(im); cy=h*z/2; cx=w*z/2
    def gem(x,r,ry):
        P=[(x,cy-ry),(x+r,cy),(x,cy+ry),(x-r,cy)]; C=[(255,246,205),(226,160,62),(150,88,22),(246,205,120)]   # upper right, lower right, lower left, upper left
        for a,b,c in ((0,1,(250,218,140)),(1,2,(176,108,30)),(2,3,(214,148,54)),(3,0,(255,246,212))): d.polygon([P[a],P[b],(x,cy)],fill=c+(255,))
        q=.45; d.polygon([(x+(a-x)*q,cy+(b-cy)*q) for a,b in P],fill=(255,232,166,255))
    gem(cx,19*z,25*z); gem(cx-52*z,11*z,15*z); gem(cx+52*z,11*z,15*z)
    for g in(-1,1): d.polygon([(cx+g*76*z,cy-3*z),(cx+g*124*z,cy),(cx+g*76*z,cy+3*z)],fill=(236,188,96,255))
    return np.asarray(im.resize((w,h),Image.LANCZOS)).astype(np.float32)[...,[2,1,0,3]]
def run(k,only=None):
    js=J if only is None else only; v=k-7; ax=float(np.load(f'srA/A{k}.npz')['ax']); V=Up('realesr-animevideov3-x4')
    im=np.stack([cv2.imread(f'srq/{k}_{j:02d}.png') for j in J]); im=np.concatenate([im,np.full(im.shape[:3]+(1,),255,np.uint8)],-1); im=plate.plate(im,ax*2+.5,v)[...,:3]
    H,W=395*S,348*S; F=np.empty((36,H,W,3),np.uint8)
    for i,f in enumerate(im): F[i]=cv2.resize(V(cv2.resize(f,(348,395),interpolation=cv2.INTER_AREA)[...,::-1])[...,::-1],(W,H),interpolation=cv2.INTER_AREA)
    # lines that stand still in every picture stay visible where the light washes them out
    hf=np.empty((36,H,W),np.int16)
    for i,f in enumerate(F): g=f.astype(np.float32).mean(-1); hf[i]=(g-B(g,8))*16
    md=np.median(hf,0).astype(np.float32)/16; dev=np.median(abs(hf-(md*16).astype(np.int16)),0)/16; wt=B((abs(md)/(abs(md)+1.2*dev+1.5)).astype(np.float32),1.2); still=md*wt*1.35
    L=np.median(F.max(-1),0).astype(np.float32); Ls=B(L,1.5)
    # silhouette
    yy,xx=np.mgrid[0:H,0:W].astype(np.float32)/S; out_=(yy>(368 if k>=13 else 385)); low=(yy>330)&(Ls<34)
    core=((Ls>30)&~out_&~low).astype(np.uint8); core=cv2.morphologyEx(core,cv2.MORPH_OPEN,np.ones((3,3),np.uint8)); n,l,st,_=cv2.connectedComponentsWithStats(core); core=(l==1+np.argmax(st[1:,4])).astype(np.uint8)
    p=np.pad(1-core,1,constant_values=1); n,l,st,c=cv2.connectedComponentsWithStats(p,connectivity=4); bg=l[0,0]; l=l[1:-1,1:-1]; ids=[a for a in range(1,n) if a!=bg]; hole=l[int(183*S),int(ax*S)]
    fl=((l==bg)|(l==hole)|(Ls<np.where(yy>300,72,58))).astype(np.uint8); n,l2=cv2.connectedComponents(fl,connectivity=4); solid=(l2!=l2[0,0])&(l2!=l2[int(183*S),int(ax*S)])
    solid=cv2.morphologyEx(solid.astype(np.uint8),cv2.MORPH_OPEN,np.ones((5,5),np.uint8))>0; solid=(l!=bg)&(l!=hole)&solid; dist=cv2.distanceTransform(solid.astype(np.uint8),cv2.DIST_L2,5); inhole=np.hypot(xx-ax,yy-190)<100
    sol=np.clip((dist-4)/3,0,1).astype(np.float32); sol=np.where(inhole,sol*np.clip((Ls-55)/40,0,1),sol); sol=B(sol.astype(np.float32),.8)
    near=cv2.distanceTransform((~solid).astype(np.uint8),cv2.DIST_L2,5); reach=np.where(inhole,1,np.clip(1-(near-10)/26,0,1)).astype(np.float32)*(~out_)*(~low|solid); reach=B(reach.astype(np.float32),2)
    O=[]
    for i,j in enumerate(J):
        if j not in js: continue
        f=F[i].astype(np.float32); own=hf[i].astype(np.float32)/16
        miss=np.where(abs(own)<abs(still),still-own,0)*(own*still>-4); f=f+B(miss,.5)[...,None]*.35
        lum=f.max(-1); a=np.maximum(sol,np.clip((B(lum,.5)-16)/62,0,1)*reach)
        # light and colour: local contrast, fuller colour, brighter shine; soft light outside the metal keeps its softness
        full=np.clip(a,.16,1)[...,None]; f=f/full; q=sol[...,None]
        g=f@np.float32([.114,.587,.299]); f=f+((g-B(g,1.3))*.45+(g-B(g,5))*.24+(g-B(g,26))*.16)[...,None]*q
        x=np.clip(f/255,0,1); y=x@np.float32([.114,.587,.299]); t=y**.93+.045*np.sin(2*np.pi*(y-.5)); r=(np.clip(t,0,1)/np.maximum(y,.02))[...,None]; x=x*(1+(np.clip(r,.6,1.4)-1)*q)
        y=x@np.float32([.114,.587,.299]); sat=x.max(-1)-x.min(-1); x=y[...,None]+(x-y[...,None])*(1.34-.28*np.clip(sat,0,1))[...,None]
        hi=np.clip((y-.66)/.34,0,1)[...,None]*np.clip(x,0,1)*q; x=x+cv2.GaussianBlur(hi,(0,0),3)*.20+cv2.GaussianBlur(hi,(0,0),14)*.16; x=np.clip(x,0,None); m=x.max(-1,keepdims=True); x=np.where(m>1,x/np.maximum(m,1)+(1-x/np.maximum(m,1))*np.clip((m-1)*.5,0,.5),x)
        col=x; O.append(np.concatenate([np.clip(col,0,1)*255,a[...,None]*255],-1).round().astype(np.uint8))
    G=gems(); e=G[...,3:]/255; py=int((170.5 if v==1 else 168)*S/2)-36; px=int(ax*S)-150
    for o in O:
        q=o[py:py+72,px:px+300,:3].astype(np.float32); sh=cv2.GaussianBlur(e[...,0],(0,0),2.2); sh=np.roll(sh,2,0)[...,None]*.55; lit=(q.mean(-1)/max(1,q.mean()))[...,None]; q=q*(1-sh); o[py:py+72,px:px+300,:3]=np.clip(q*(1-e)+G[...,:3]*np.clip(.8+.2*lit,.8,1.15)*e,0,255)
    return np.stack(O),ax
if __name__=='__main__':
    os.makedirs('fin',exist_ok=True)
    for k in map(int,sys.argv[1:]): o,ax=run(k); np.savez(f'fin/A{k}.npz',o=o,ax=ax); print(k,o.shape,flush=True)

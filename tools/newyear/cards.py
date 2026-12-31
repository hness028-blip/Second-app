def shift(im,hue):
    h=np.asarray(im.convert('RGB').convert('HSV'),float).copy(); H=h[...,0]*360/255
    H=np.where(H>200,H-360,H); w=np.clip((30-H)/14,0,1); nh=np.where(w>0,hue,H)%360
    a=np.asarray(Image.fromarray(np.dstack([nh*255/360,h[...,1],h[...,2]]).astype('uint8'),'HSV').convert('RGB'),float); b=np.asarray(im.convert('RGB'),float)
    return Image.fromarray((a*w[...,None]+b*(1-w[...,None])).astype('uint8')).convert('RGBA')
for n,f,hue in [('charm','top_wealth',276),('cp','top_cp',None),('family','top_family',214)]:
    s=Image.open(A+f+'.webp').convert('RGBA'); a=shift(s,hue) if hue else s.copy(); a.putalpha(s.getchannel('A'))
    fr=Image.open(f'/tmp/bl/o/{n}.png'); a=a.resize((632,556),Image.LANCZOS); o=Image.new('RGBA',fr.size); o.alpha_composite(a,(56,56)); o.alpha_composite(fr); o.save(f'/tmp/w/a/card_{n}.png')

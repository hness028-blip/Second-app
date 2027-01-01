# finished pictures -> assets/.  python3 tools/newyear/toapp.py; needs the output of jewels3d.py + gold3d.py (/tmp/bl/o) and art3.py (/tmp/w/a)
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
w='/tmp/w/a/'; g='/tmp/bl/o/'; A='assets/'
def op(f): return Image.open(f).convert('RGBA')
def shadow(im,dy,blur,al):
    a=im.getchannel('A').filter(ImageFilter.GaussianBlur(blur)).point(lambda v:int(v*al)); s=Image.new('RGBA',im.size); s.paste(Image.new('RGBA',im.size,(20,8,30,255)),(0,dy),a); s.alpha_composite(im); return s
def lay(size,im,x,y,wd):
    m=im.resize((round(wd),round(im.height*wd/im.width)),Image.LANCZOS); t=Image.new('RGBA',size); t.paste(m,(round(x),round(y))); return t
def save(im,dst,q=86): im.save(A+dst,quality=q,method=6,alpha_quality=90)
# top of every page: fades out below
h=op(w+'header_moti.png'); a=Image.new('L',h.size,255); d=ImageDraw.Draw(a)
for y in range(518,720): d.line([(0,y),(1080,y)],fill=int(255*(1-(y-518)/202)))
h.putalpha(a); save(h,'ny_header.webp',80)
# 2027 banner with its words: 390 x 100 units
K=1080/390; b=Image.open(w+'ban2027.png').convert('RGBA').resize((1080,277),Image.LANCZOS); e=op(w+'hello3.png'); e=lay(b.size,e,1080-10*K-184*K,2*K,184*K); b.alpha_composite(e); save(b.convert('RGB'),'ny_ban2027.webp',82)
# Charm / CP / Family: card 129 x 94 units in a picture of 138 x 124, the jewel stands out at the top right (homelook.dart knows these numbers)
K=4.2; S=(round(138*K),round(124*K))
for n,j,x,y in (('charm','star',70,7),('cp','heart',69,6),('family','crown',70,3)):
    c=lay(S,op(w+f'bgc_{n}.png'),0,30*K,129*K); c.alpha_composite(shadow(lay(S,op(g+f'j_{j}.png'),x*K,y*K,66*K),8,7,.6)); save(c,f'home_card_{n}.webp',84)
for n in ('charm','cp','family'): save(op(g+f'ph_{n}.png').resize((230,230),Image.LANCZOS),f'home_ph_{n}.webp',88)
for i in (1,2,3): save(op(g+f'crest{i}.png').resize((170,170),Image.LANCZOS),f'home_crest{i}.webp',88)
# bottom bar, 406 x 90 units: gold rim over a silver inside
K=1080/406; S=(1080,240); q=Image.new('L',S); ImageDraw.Draw(q).rounded_rectangle([10*K,21*K,396*K,81*K],30*K,fill=255)
f=Image.new('RGB',S); d=ImageDraw.Draw(f)
for y in range(240):
    t=min(1,max(0,(y/K-21)/60)); c0,c1,c2=(255,255,255),(236,241,248),(196,207,224); c=[(c0[i]+(c1[i]-c0[i])*t/.55 if t<.55 else c1[i]+(c2[i]-c1[i])*(t-.55)/.45) for i in range(3)]; d.line([(0,y),(1080,y)],fill=tuple(int(v) for v in c))
bar=Image.new('RGBA',S); bar.paste(f,(0,0),q); bar.alpha_composite(op(g+'nbar.png').resize(S,Image.LANCZOS)); save(shadow(bar,5,6,.45),'home_bar.webp',88)
for n in ('home','live','games','msg','me'): save(op(g+f'ic_{n}.png').resize((132,132),Image.LANCZOS),f'home_ic_{n}.webp',90)
for i in (1,2,3): save(op(w+f'fws{i}.png').resize((110,110),Image.LANCZOS),f'ny_fw{i}.webp',80)
for n in ('gold','amethyst','emerald','rose','crystal'):
    m=op(g+f'rf_{n}.png').resize((320,320),Image.LANCZOS).quantize(255,method=Image.Quantize.FASTOCTREE); m.save(A+f'home_rf_{n}.png',optimize=True)
c=op(g+'crown.png'); c=c.crop(c.getbbox()); c.thumbnail((110,110),Image.LANCZOS); al=c.getchannel('A'); c=ImageEnhance.Brightness(c).enhance(1.25); c.putalpha(al); c.save(A+'home_crown.png',optimize=True)

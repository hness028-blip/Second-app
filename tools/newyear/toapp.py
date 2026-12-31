# finished pictures -> assets/.  python toapp.py LOOK (neela, gulabi or sunset); needs the output of gold3d.py and themes.py
import sys
from PIL import Image, ImageDraw
w='/tmp/w/a/'; g='/tmp/bl/o/'; A='assets/'
h=Image.open(w+f'header_{sys.argv[1]}.png').convert('RGBA'); a=Image.new('L',h.size,255); d=ImageDraw.Draw(a)
for y in range(518,720): d.line([(0,y),(1080,y)],fill=int(255*(1-(y-518)/202)))
h.putalpha(a); h.save(A+'ny_header.webp',quality=88,method=6)
def put(src,dst,size,q=90): Image.open(src).convert('RGBA').resize(size,Image.LANCZOS).save(A+dst,**(dict(quality=q,method=6) if dst.endswith('webp') else dict(optimize=True)))
for n in ('charm','cp','family'): put(w+f'card_{n}.png',f'home_card_{n}.webp',(558,501),88)
for n in ('gold','amethyst','emerald','rose','crystal'):
    m=Image.open(g+f'rf_{n}.png').resize((320,320),Image.LANCZOS).quantize(255,method=Image.Quantize.FASTOCTREE); m.save(A+f'home_rf_{n}.png',optimize=True)
put(g+'banner.png','home_banner_frame.webp',(1080,270))
c=Image.open(g+'crown.png'); c=c.crop(c.getbbox()); c.thumbnail((110,110),Image.LANCZOS)
c=c.point(lambda v:v) ; from PIL import ImageEnhance; al=c.getchannel('A'); c=ImageEnhance.Brightness(c).enhance(1.25); c.putalpha(al); c.save(A+'home_crown.png',optimize=True)
for n in ('home','live','games','msg','me','cam'): Image.open(w+f'cnav_{n}.png').save(A+f'ny_nav_{n}.png',optimize=True)
for n in ('blue','rose','green'): put(w+f'fw_{n}.png',f'ny_fw_{n}.webp',(300,300),78)

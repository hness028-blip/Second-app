# the ten icons of the bottom bar: ruby (off) and pearl (on), from the pictures of bar3d.py.  python yaqoot.py RENDERS ASSETS
import sys
from PIL import Image, ImageFilter
for k,t in (('R','off'),('W','on')):
    for n in ('home','live','games','msg','me'):
        a=Image.open(f'{sys.argv[1]}/{k}_{n}.png').convert('RGBA'); m=20 if n=='games' else 0; a=a.crop((m,m,300-m,300-m)).resize((132,132),Image.LANCZOS)
        c=Image.new('RGBA',(144,144)); s=Image.new('RGBA',(144,144),(38,48,78,0)); s.paste((38,48,78,255),(6,12),a.split()[3].point(lambda v:int(v*.34)))
        s=s.filter(ImageFilter.GaussianBlur(4)); c.alpha_composite(s); c.alpha_composite(a,(6,4)); c.save(f'{sys.argv[2]}/home_ic_{n}_{t}.webp',quality=90,method=6)

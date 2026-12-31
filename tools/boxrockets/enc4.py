import sys,glob,os
from PIL import Image
k=sys.argv[1];f=[Image.open(x).convert('RGBA') for x in sorted(glob.glob(f'/tmp/rk/f{k}/*.png'))]
for i in f:i.putalpha(i.getchannel('A').point(lambda v:255 if v>=230 else int(v*255/230))) # space is solid: a third smaller, same picture
o=f'/home/user/second-app/assets/boxrkt{k}.webp'
f[0].save(o,save_all=True,append_images=f[1:],duration=50,loop=0,quality=62,alpha_quality=85,method=4,minimize_size=False,allow_mixed=False);print(o,len(f),os.path.getsize(o))

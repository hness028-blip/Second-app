# frames -> assets/rf_<name>.webp, one moving WebP of 32 pictures, 288 px. usage: toapp.py <frames dir>
import sys, os
from PIL import Image
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets'); t = 0
for k in 'a1 a2 a3 b1 b2 b3 c1 c2 c3 rose emerald star'.split():
    L = [Image.open(f'{sys.argv[1]}/{k}/{i:03d}.png').convert('RGBA').resize((288, 288), Image.LANCZOS) for i in range(32)]
    f = f'{A}/rf_{k}.webp'; L[0].save(f, 'WEBP', save_all=True, append_images=L[1:], duration=80, loop=0, quality=86, alpha_quality=92, method=4); n = os.path.getsize(f); t += n; print(k, n // 1000, 'KB')
print('all', t // 1000, 'KB')

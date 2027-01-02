# the frames cut out of the owner's video (cut.py) -> assets/rf_<name>.webp, 288 x 288, portrait ones with empty sides.
# The video has 30 pictures a second and cut.py takes every second one, so 15 a second = the same speed. usage: toapp.py <frames dir> [names]
import sys, os, glob
from PIL import Image
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets'); S = 288; t = 0
def sq(p):
    m = Image.open(p).convert('RGBA'); r = S / max(m.size); m = m.resize((round(m.width * r), round(m.height * r)), Image.LANCZOS)
    o = Image.new('RGBA', (S, S)); o.paste(m, ((S - m.width) // 2, (S - m.height) // 2)); return o
for k in sys.argv[2:] or 'a1 a2 a3 b1 b2 b3 c1 c2 c3 rose emerald star'.split():
    L = [sq(p) for p in sorted(glob.glob(f'{sys.argv[1]}/{k}/*.png'))]
    f = f'{A}/rf_{k}.webp'; L[0].save(f, 'WEBP', save_all=True, append_images=L[1:], duration=[round((i + 1) * 200 / 3) - round(i * 200 / 3) for i in range(len(L))], loop=0, quality=80, alpha_quality=85, method=4)
    n = os.path.getsize(f); t += n; print(k, len(L), n // 1000, 'KB', flush=True)
print('all', t // 1000, 'KB')

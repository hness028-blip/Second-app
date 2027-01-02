"""assets/cp_extras.webp: the small things that join a CP with its level (lib/cplevel.dart): butterfly, rose. Both are cut
out of stills the app already has, so nothing new has to be downloaded. Run in the repository: python3 tools/make_cp_extras.py"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 96
out = Image.new('RGBA', (S * 2, S))


def put(name, box, k, mask=None):
    im = Image.open(f'assets/{name}.webp').convert('RGBA').crop(box)
    if mask:
        m = Image.new('L', im.size, 0)
        ImageDraw.Draw(m).polygon([(x - box[0], y - box[1]) for x, y in mask], fill=255)
        m = m.filter(ImageFilter.GaussianBlur(1.6))
        im.putalpha(Image.fromarray((np.asarray(im.split()[3]).astype(int) * np.asarray(m) // 255).astype('uint8')))
    im.thumbnail((S, S), Image.LANCZOS)
    out.alpha_composite(im, (k * S + (S - im.width) // 2, (S - im.height) // 2))


put('still_g_lk_butterfly', (8, 24, 192, 176), 0)
put('still_g_ga_rosebloom', (36, 30, 130, 112), 1, [(44, 62), (50, 46), (62, 38), (80, 34), (100, 38), (114, 46), (124, 58), (126, 72), (118, 88), (106, 100), (90, 107), (72, 106), (58, 96), (48, 82)])
out.save('assets/cp_extras.webp', quality=88, method=6)

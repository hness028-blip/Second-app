# Love CP from the owner's own GIF (28 Dec): python3 tools/make_cp_post.py his.gif
#   assets/cp_post_move.webp       the whole design, moving, without the dots of the GIF, its edges fading softly
#   assets/cp_post_love.webp  the wide still background of the CP post card, the same design in the same place
import sys
import numpy as np
from PIL import Image, ImageFilter

im = Image.open(sys.argv[1])
F, ms = [], im.info.get('duration', 180)
for i in range(im.n_frames):
    im.seek(i)
    F.append(np.asarray(im.convert('RGB').crop((1, 1, 438, 389)), float))
F = np.stack(F)
soft = np.stack([np.asarray(Image.fromarray(x.astype('uint8')).filter(ImageFilter.GaussianBlur(1.2)), float) for x in F])


def clean(i, w, h):
    # where nothing moves the pictures are laid over each other: the dots go away
    ok = np.abs(soft - soft[i]).max(-1, keepdims=True) < 16
    a = Image.fromarray(((F * ok).sum(0) / ok.sum(0)).clip(0, 255).astype('uint8'))
    return a.resize((w, h), Image.LANCZOS).filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.UnsharpMask(2, 60, 2))


W, H = 568, 504
y, x = np.mgrid[0:H, 0:W]
edge = np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y)) / (W * .03)
alpha = Image.fromarray((np.clip(edge, 0, 1) * 255).astype('uint8'))
out = []
for i in range(len(F)):
    p = clean(i, W, H).convert('RGBA')
    p.putalpha(alpha)
    out.append(p)
out[0].save('assets/cp_post_move.webp', save_all=True, append_images=out[1:], duration=ms, loop=0, quality=76, method=6)

H = 600
W = round(437 * H / 388)
L, B = round(.312 * H), round(.22 * H)
b = np.pad(np.asarray(clean(0, W, H), float), ((0, 0), (L, L), (0, 0)), mode='reflect')
row = np.asarray(Image.fromarray(b.astype('uint8')).filter(ImageFilter.GaussianBlur(14)), float)[H - 4]
t = np.linspace(0, 1, B)[:, None, None]
b = np.concatenate([b, row[None] * (1 - t) + np.array([38, 6, 92.]) * t])
pic = Image.fromarray(b.clip(0, 255).astype('uint8'))
h, w = b.shape[:2]
y, x = np.mgrid[0:h, 0:w]
dx = np.maximum(np.maximum(L - x, x - (L + W - 1)), 0) / L
near, far = np.clip(dx * 3, 0, 1)[..., None], np.clip(dx * 1.9 - .55, 0, 1)[..., None]
b1, b2 = [np.asarray(pic.filter(ImageFilter.GaussianBlur(r)), float) for r in (2.5, 22)]
b = b * (1 - near) + near * (b1 * (1 - far) + b2 * far)
b *= 1 - .25 * np.clip(dx, 0, 1)[..., None]
seam = np.clip(1 - np.abs(y - H) / 26, 0, 1)[..., None]
b = b * (1 - seam) + seam * np.asarray(Image.fromarray(b.clip(0, 255).astype('uint8')).filter(ImageFilter.GaussianBlur(9)), float)
Image.fromarray(b.clip(0, 255).astype('uint8')).save('assets/cp_post_love.webp', quality=86, method=6)
print((w, h), 'design at', L / w, 0, W / w, H / h)

# Takes the turning letters "DK" (another agency's mark) off the Co-Owner frame: the clean crown of pictures 5-8 is laid
# over the same place in all the others, with a soft edge. usage: no_dk.py  (in the repository, changes the .zip and .png)
import io, zipfile
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
F = 'assets/frame_pulse_post_coowner'
z = zipfile.ZipFile(F + '.zip'); names = sorted(z.namelist())
P = []
for n in names:
    a = np.asarray(Image.open(io.BytesIO(z.read(n))).convert('RGBA')).astype(float)
    a[..., :3] *= a[..., 3:] / 255; P.append(a)
m = Image.new('L', P[0].shape[1::-1], 0)
ImageDraw.Draw(m).rounded_rectangle((184, 46, 268, 118), 14, fill=255)
m = np.asarray(m.filter(ImageFilter.GaussianBlur(4))).astype(float)[..., None] / 255
ring = np.zeros(m.shape[:2], bool); ring[40:124, 178:274] = True; ring[48:116, 186:266] = False
out = io.BytesIO(); first = None
with zipfile.ZipFile(out, 'w', zipfile.ZIP_STORED) as w:
    for i, (n, a) in enumerate(zip(names, P)):
        if i not in (5, 6, 7, 8):
            # the clean picture whose surroundings are nearest, moved by up to 3 dots if that fits better
            best = min(((np.abs(np.roll(P[k], (dy, dx), (0, 1)) - a)[ring].mean(), k, dy, dx)
                        for k in (5, 6, 7, 8) for dy in range(-3, 4) for dx in range(-3, 4)))
            s = np.roll(P[best[1]], best[2:], (0, 1)); a = a * (1 - m) + s * m
        al = a[..., 3:]; c = np.where(al > 0, a[..., :3] * 255 / np.maximum(al, 1e-6), 0)
        im = Image.fromarray(np.clip(np.concatenate([c, al], 2), 0, 255).round().astype('uint8'), 'RGBA')
        b = io.BytesIO(); im.save(b, 'WEBP', quality=88, alpha_quality=95, method=6); w.writestr(n, b.getvalue())
        if i == 6: first = im
open(F + '.zip', 'wb').write(out.getvalue())
first.save(F + '.png')

# The Couple Heart (assets/cpseat_couple.webp), owner 2 Jan: heartbeat lines long enough to run over both pictures, and the small
# golden heart with the crystal and arrow circling above it, as on the crystal Love heart.
# in: the first version (404 x 195, 90 pictures, `git show b8ca7d4:assets/cpseat_couple.webp`), pink0-7.png of tools/cp_crystal/gem.py
# python3 make.py old.webp /tmp/gem out.webp
import math, sys
import numpy as np
from PIL import Image, ImageFilter, ImageEnhance
src, gem, out = sys.argv[1:4]
L, R, K, T = 134, 272, 1.6, 72            # the heart lies from L to R; lines are K times longer; T = new room on top
im = Image.open(src); N = im.n_frames; W0, H0 = im.size
lw, rw = round(L * K), round((W0 - R) * K); W, H = lw + R - L + rw, H0 + T
cx = lw + (R - L) / 2
pm = lambda a: np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3:]])   # premultiplied
G = []
for i in range(8):
    g = Image.open(f'{gem}/pink{i}.png').convert('RGBA'); g = ImageEnhance.Contrast(ImageEnhance.Color(g).enhance(1.3)).enhance(1.12)
    G.append(pm(np.asarray(g.resize((150, 150), Image.LANCZOS), float)))
ys = np.arange(H0)[:, None, None]
low = np.clip((ys - 96) / 14, 0, 1)                                     # the lines' part of the height
def put(c, a, x, y):                                                    # over, at a broken place too
    x0, y0 = math.floor(x), math.floor(y); b = np.zeros((a.shape[0] + 1, a.shape[1] + 1, 4)); fx, fy = x - x0, y - y0
    for dy, wy in ((0, 1 - fy), (1, fy)):
        for dx, wx in ((0, 1 - fx), (1, fx)): b[dy:dy + a.shape[0], dx:dx + a.shape[1]] += a * wy * wx
    s = c[y0:y0 + b.shape[0], x0:x0 + b.shape[1]]; b = b[:s.shape[0], :s.shape[1]]; s[:] = b + s * (1 - b[..., 3:] / 255)
# where the two round pictures of a room lie (lib/cpfx.dart: seat = 138 / .44 px): the HEART is not drawn on them, softly let out here
# (the app cuts the rest); the lines are
Y, X = np.mgrid[0:H, 0:W].astype(float); S = 138 / .44; step = lambda v, a, b: np.clip((v - a) / (b - a), 0, 1)
face = np.maximum(*[step(S * .42 - np.hypot(X - cx - q * S / .84 / 2, Y - 193), -1, 1) for q in (-1, 1)])
part = np.maximum((1 - step(Y, 166, 182)) * (Y > T + 30), (1 - step(Y, 186, 216)) * step(X, lw - 18, lw + 12) * (1 - step(X, lw + R - L - 12, lw + R - L + 8)))
keep = (1 - face * part)[..., None]
fr = []
for n in range(N):
    im.seek(n); a = pm(np.asarray(im.convert('RGBA'), float)); c = np.zeros((H, W, 4)); v = c[T:]
    wide = lambda p, w: np.dstack([np.asarray(Image.fromarray(p[..., k].astype('float32')).resize((w, H0), Image.BICUBIC)) for k in range(4)]).clip(0, 255)
    up = 1 + .25 * np.clip(np.arange(max(lw, rw)) / 40, 0, 1)[None, :, None]  # a little brighter, but not at the seam
    v[:, :lw] = np.minimum(wide(a[:, :L], lw) * low * up[:, :lw][:, ::-1], 255); v[:, lw + R - L:] = np.minimum(wide(a[:, R:], rw) * low * up[:, :rw], 255)
    v[:, lw:lw + R - L] = a[:, L:R]
    g = 26; ramp = np.linspace(0, 1, g)[None, :, None] ** 1.3           # the heart's own glow beside it
    v[:, lw - g:lw] += a[:, L - g:L] * (1 - low) * ramp; v[:, lw + R - L:lw + R - L + g] += a[:, R:R + g] * (1 - low) * ramp[:, ::-1]
    c *= keep
    w = 2 * math.pi * 4 * n / N                                          # four rounds in one loop of 6 seconds
    k = (16 * n / N) % 8; i = int(k); f = k - i; gm = G[i] * (1 - f) + G[(i + 1) % 8] * f
    gl = np.asarray(Image.fromarray(gm[..., 3].astype('uint8')).filter(ImageFilter.GaussianBlur(7)), float)[..., None] * .55
    x, y = cx - 75 + 13 * math.cos(w), T - 11 - 75 + 9 * math.sin(w)
    for lay in (np.dstack([gl * 1.0, gl * .55, gl * .75, gl]), gm):
        yy = max(0, -y); cut = math.ceil(yy); put(c, lay[cut:], x, y + cut)
    al = c[..., 3:].clip(0, 255); rgb = np.where(al > 0, c[..., :3] * 255 / np.maximum(al, 1e-6), 0).clip(0, 255)
    fr.append(Image.fromarray(np.dstack([rgb, al]).round().astype('uint8'), 'RGBA'))
fr[0].save(out, save_all=True, append_images=fr[1:], duration=67, loop=0, quality=64, method=4)
print(W, H, 'heart', lw, lw + R - L, 'line y', T + 152)

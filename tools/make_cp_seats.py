# The owner's CP designs between two mics (28 Dec): green screen / black out, light, all of them moving.
# usage: make_cp_seats.py <folder with the frames> <assets>
#   folder: love/ heart/ hand/ (png frames of his green-screen GIF and his two videos), still.png (pink heart | green hands)
import glob, sys
from math import pi, sin, cos
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC, OUT = sys.argv[1], sys.argv[2]
W = 264  # shown at about 80 points on a phone


def load(f):
    return np.asarray(Image.open(f).convert('RGB')).astype(np.float32) / 255


def blur(m, r):
    return np.asarray(Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255


def unmix(a, bg):
    """alpha + clean colour of a picture without green in it, shot in front of the green bg"""
    spill = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    full = bg[1] - max(bg[0], bg[2])
    al = 1 - np.clip(spill / full, 0, 1)
    al = np.clip((al - .06) / .90, 0, 1)
    c = (a - (1 - al[..., None]) * bg) / np.maximum(al[..., None], .05)
    c[..., 1] = np.minimum(c[..., 1], np.maximum(c[..., 0], c[..., 2]))  # nothing greener than its own colour
    # see-through light had the green behind it and came out yellow: back to orange and pink
    warm = np.minimum(c[..., 1], .60 * c[..., 0] + .25 * c[..., 2])
    k = np.clip((1 - al) * 2.2, 0, 1)
    c[..., 1] = c[..., 1] * (1 - k) + warm * k
    return np.clip(c, 0, 1), al


def outside(a, bg):
    """True = green screen that hangs together with the edge of the picture"""
    near = (np.abs(a - bg).sum(-1) < .42).astype(np.uint8) * 255
    im = Image.fromarray(near).convert('L')
    h, w = near.shape
    for p in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if im.getpixel(p) == 255:
            ImageDraw.floodfill(im, p, 128)
    return np.asarray(im) == 128


def feather(h, w, px):
    y, x = np.mgrid[0:h, 0:w]
    return np.clip(np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) / px, 0, 1)


def warp(p, beat, flap, cx, cy, r):
    """beat = the whole sign grows a little; flap = what is left and right of r (the wings) opens and closes"""
    h, w = p.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = (x - cx) / beat, (y - cy) / beat
    o = np.maximum(np.abs(dx) - r, 0)
    dx = np.sign(dx) * (np.minimum(np.abs(dx), r) + o / flap)
    dy = dy + o * (1 - flap) * .9
    sx, sy = np.clip(cx + dx, 0, w - 1.001), np.clip(cy + dy, 0, h - 1.001)
    x0, y0 = sx.astype(int), sy.astype(int)
    fx, fy = (sx - x0)[..., None], (sy - y0)[..., None]
    q = (p[y0, x0] * (1 - fx) + p[y0, x0 + 1] * fx) * (1 - fy) + (p[y0 + 1, x0] * (1 - fx) + p[y0 + 1, x0 + 1] * fx) * fy
    return q * ((cx + dx >= 0) & (cx + dx < w) & (cy + dy >= 0) & (cy + dy < h))[..., None]


def pulse(t):  # two quick beats, then rest - like a heart
    return max(0, sin(t * 2 * pi)) ** 2 * .7 + max(0, sin((t - .22) * 2 * pi)) ** 4 * .5


def save(name, frames, ms):
    """frames: premultiplied RGBA 0..1"""
    out = []
    for f in frames:
        h = round(W * f.shape[0] / f.shape[1])
        im = np.stack([np.asarray(Image.fromarray(f[..., k].astype(np.float32), 'F').resize((W, h), Image.LANCZOS)) for k in range(4)], -1)
        a = np.clip(im[..., 3:], 0, 1)
        a[a < .03] = 0
        out.append(Image.fromarray((np.concatenate([np.clip(im[..., :3] / np.maximum(a, .02), 0, 1) * (a > 0), a], -1) * 255).astype(np.uint8), 'RGBA'))
    out[0].save(f'{OUT}/{name}.webp', save_all=True, append_images=out[1:], duration=ms, loop=0, quality=62, alpha_quality=70, method=5, disposal=2, background=(0, 0, 0, 0))
    return out


def pre(c, a):
    return np.concatenate([c * a[..., None], a[..., None]], -1)


def love():
    fs = []
    for f in sorted(glob.glob(f'{SRC}/love/*.png')):
        a = load(f)
        c, al = unmix(a, a[3, 3])
        h, w = al.shape
        # the soft grey-green shadow left inside the arrow heart
        dirt = (c.max(-1) < .62) & (c.max(-1) - c.min(-1) < .30)
        al = al * (1 - blur(dirt.astype(np.float32), 1.2)) * feather(h, w, 34) ** .8
        fs.append(pre(c, al))
    n = len(fs)
    h, w = fs[0].shape[:2]
    out = []
    for i in range(n * 2):  # his 9 pictures as they are, the whole of it with a soft heartbeat
        out.append(warp(fs[i // 2], 1 + .045 * pulse(i / n / 2), 1, w * .5, h * .55, w))
    return save('cpseat_love', out, 90)


def video(name, dst, box, wings):
    fr = sorted(glob.glob(f'{SRC}/{name}/*.png'))[::4]
    med = np.median(np.stack([load(f) for f in fr[::3]]), 0)
    bg = np.median(med[:40, :40].reshape(-1, 3), 0)
    x0, y0, x1, y1 = box
    solid = None
    if wings:  # the badge is green itself: only the green that hangs together with the edge goes
        out = outside(med, bg)
        solid = blur((~out).astype(np.float32), 1.6)
        solid = np.clip((solid - .5) / .4, 0, 1)
    out = []
    for i, f in enumerate(fr):
        a = load(f)
        c, al = unmix(a, bg)
        if solid is not None:
            rim = blur((solid > .5).astype(np.float32), 5) < .93  # thin line where green light sits on the white wings
            c2 = np.where((rim & (a[..., 1] > a[..., 0] * 1.05) & (a.max(-1) > .55))[..., None], np.minimum(a, np.maximum(a[..., 0], a[..., 2])[..., None]), a)
            c = c * (1 - solid[..., None]) + c2 * solid[..., None]
            al = np.maximum(np.where(al > .12, al, 0) * (1 - solid), solid)
        p = pre(c, al)[y0:y1, x0:x1]
        h, w = p.shape[:2]
        t = i / len(fr)
        p = p * feather(h, w, 12)[..., None]
        out.append(warp(p, 1 + .05 * pulse(t * 2 % 1), 1 - .13 * (.5 - .5 * cos(t * 4 * pi)) if wings else 1, w * .5, h * .5, w * .27 if wings else w))
    return save(dst, out, 133)


def still(dst, box, solid, cx, cy, r, tint):
    k = 1269 / 700
    a = load(f'{SRC}/still.png')
    H, Wd = a.shape[:2]
    m = Image.new('L', (Wd, H))
    solid(ImageDraw.Draw(m), k)
    m = blur(np.asarray(m).astype(np.float32) / 255, 1.5)
    hi, lo = a.max(-1), a.min(-1)
    grey = (hi - lo) / np.maximum(hi, .01) < .38  # the white wings are solid, the coloured light is see-through
    light = np.where(grey, np.clip(hi * 2.2 - .25, 0, 1), np.clip(hi * 1.05 - .10, 0, 1))
    al = np.maximum(light, m)
    c = np.clip(a / np.maximum(np.where(m > .5, 1, al), .05)[..., None], 0, 1)
    x0, y0, x1, y1 = [round(v * k) for v in box]
    c, al, m = c[y0:y1, x0:x1], al[y0:y1, x0:x1], m[y0:y1, x0:x1]
    h, w = al.shape
    fe = feather(h, w, 44)
    y, x = np.mgrid[0:h, 0:w] / float(w)
    # the light around it stays close to the sign, no coloured box
    far = np.hypot((x - .5) / .5, (y - h / w / 2) / (h / w / 2))
    glow = np.clip((1.02 - far) / .35, 0, 1) * .6
    out, n = [], 20
    for i in range(n):
        t = i / n
        g = .72 + .28 * sin(t * 2 * pi)
        q = np.where(m > .5, al, al * np.where(grey[y0:y1, x0:x1], 1, g * glow)) * np.maximum(fe, m)
        band = np.exp(-(((x + y * .6) - (-.3 + 2.2 * t)) / .07) ** 2) * m * .55  # a light runs over it
        col = np.clip(c + band[..., None] * np.array(tint), 0, 1)
        out.append(warp(pre(col, q), 1 + .05 * pulse(t), 1 - .15 * (.5 - .5 * cos(t * 2 * pi)), (cx * k - x0), (cy * k - y0), r * k))
    return save(dst, out, 85)


def hands(d, k):
    P = lambda l: [(x * k, y * k) for x, y in l]
    d.ellipse([412 * k, 165 * k, 648 * k, 385 * k], fill=255)
    d.polygon(P([(528, 118), (562, 162), (528, 210), (497, 162)]), fill=255)
    d.polygon(P([(446, 374), (611, 374), (611, 392), (635, 392), (624, 420), (634, 446), (600, 444), (456, 444), (426, 458), (434, 425), (421, 393), (446, 393)]), fill=255)


def heart(d, k):
    P = lambda l: [(x * k, y * k) for x, y in l]
    d.polygon(P([(185, 226), (152, 211), (115, 208), (80, 222), (61, 250), (59, 290), (70, 325), (95, 360), (130, 391), (185, 428),
                 (240, 391), (275, 360), (300, 325), (311, 290), (309, 250), (290, 222), (255, 208), (218, 211)]), fill=255)
    d.polygon(P([(185, 173), (203, 194), (250, 184), (230, 214), (185, 232), (140, 214), (120, 184), (167, 194)]), fill=255)


if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(5) as ex:
        js = [ex.submit(love), ex.submit(video, 'heart', 'cpseat_ruby', (120, 60, 950, 920), False),
              ex.submit(video, 'hand', 'cpseat_friend', (0, 70, 1024, 990), True),
              ex.submit(still, 'cpseat_brother', (356, 105, 698, 478), hands, 529, 280, 112, (1, 1, .8)),
              ex.submit(still, 'cpseat_wings', (2, 160, 350, 446), heart, 185, 315, 112, (1, .9, 1))]
        for j in js:
            j.result()

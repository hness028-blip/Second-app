"""Draws the golden Home look (28 Dec 2026): room frames, banner frame, Charm / CP / Family cards, bar icons, party bits.
Everything is drawn here by numbers or cut from the app's own art. Run from the repository: python3 tools/make_home_look.py
Needs: pillow numpy scipy"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

OUT = 'assets'
SS = 2  # drawn twice as big, then made small = smooth edges

GOLD = [(0, (74, 30, 2)), (.18, (134, 66, 6)), (.38, (206, 122, 18)), (.56, (246, 178, 44)), (.74, (255, 218, 104)), (.9, (255, 244, 190)), (1, (255, 255, 246))]
ICE = [(0, (6, 30, 92)), (.18, (18, 72, 170)), (.38, (44, 128, 226)), (.56, (96, 182, 250)), (.74, (166, 220, 255)), (.9, (226, 246, 255)), (1, (255, 255, 255))]
SHINE = [(0, (150, 70, 4)), (.18, (214, 122, 14)), (.38, (250, 178, 48)), (.56, (255, 212, 92)), (.74, (255, 236, 156)), (.9, (255, 250, 216)), (1, (255, 255, 250))]
SILVER = [(0, (58, 50, 48)), (.18, (104, 94, 92)), (.38, (156, 148, 146)), (.56, (198, 192, 190)), (.74, (228, 224, 222)), (.9, (248, 247, 246)), (1, (255, 255, 255))]


def ramp(t, stops):
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][c] for s in stops]) for c in range(3)], -1)


class Art:
    def __init__(s, w, h):
        s.w, s.h = w * SS, h * SS
        s.img = Image.new('RGBA', (s.w, s.h), (0, 0, 0, 0))

    def mask(s):
        m = Image.new('L', (s.w, s.h), 0)
        return m, ImageDraw.Draw(m)

    def metal(s, m, r=7, stops=GOLD, edge=1.6, dark=(70, 26, 2), shadow=3):
        a = np.asarray(m, np.float32) / 255
        d = nd.distance_transform_edt(a > .5)
        x = np.clip(d / (r * SS), 0, 1)
        z = nd.gaussian_filter(np.sqrt(1 - (1 - x) ** 2) * r * SS, .8 * SS)
        gy, gx = np.gradient(z)
        n = 1 / np.sqrt(gx * gx + gy * gy + 1)
        nx, ny = -gx * n, -gy * n
        lit = nx * -.45 + ny * -.72 + n * .53
        # polished metal: the sky, a dark horizon and light coming back from below
        t = .3 + .52 * lit + .15 * np.sin(ny * 6 + nx * 2.5)
        rgb = ramp(np.clip(t, 0, 1), stops)
        spec = np.clip(lit, 0, 1) ** 18
        rgb = rgb + (255 - rgb) * spec[..., None] * .8
        if shadow:
            sh = m.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(shadow * SS))
            s.flat(sh.point(lambda v: int(v * .5)), dark, (0, 2))
        if edge:
            s.flat(Image.fromarray((np.clip(edge * SS + .5 - nd.distance_transform_edt(a <= .5), 0, 1) * 255).astype('uint8')), dark)
        s.img.alpha_composite(Image.merge('RGBA', [Image.fromarray(np.clip(rgb[..., i], 0, 255).astype('uint8')) for i in range(3)] + [m]))

    def flat(s, m, col, off=(0, 0)):
        l = Image.new('RGBA', (s.w, s.h), (0, 0, 0, 0))
        l.paste(Image.new('RGBA', (s.w, s.h), (*col, 255)), (off[0] * SS, off[1] * SS), m)
        s.img.alpha_composite(l)

    def gem(s, cx, cy, rx, ry, col):
        """a cut stone with eight sides"""
        L = Image.new('RGBA', (s.w, s.h), (0, 0, 0, 0))
        d = ImageDraw.Draw(L)
        P = lambda k, f: ((cx + rx * f * math.sin(k * math.pi / 4)) * SS, (cy - ry * f * math.cos(k * math.pi / 4)) * SS)
        mix = lambda c, t, g: tuple(int(a + (b - a) * t) for a, b in zip(c, g)) + (255,)
        for k in range(8):
            up = math.cos((k + .5) * math.pi / 4 + .6)
            d.polygon([P(k, 1), P(k + 1, 1), P(k + 1, .55), P(k, .55)], fill=mix(col, .55 * up, (255,) * 3) if up > 0 else mix(col, -.6 * up, (0, 0, 0)))
        d.polygon([P(k, .55) for k in range(8)], fill=mix(col, .28, (255,) * 3))
        d.polygon([P(7, .5), P(0, .5), P(1, .5), P(6, .3)], fill=(255, 255, 255, 190))
        s.img.alpha_composite(L)

    def save(s, name, colours=0, w=None):
        i = s.img.resize((s.w // SS, s.h // SS), Image.LANCZOS)
        if colours:
            i = i.quantize(colours, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG)
        i.save(f'{OUT}/{name}', **({'optimize': True} if name.endswith('png') else {'quality': 86, 'alpha_quality': 92, 'method': 6}))
        print(name, i.size, os.path.getsize(f'{OUT}/{name}') // 1024, 'KB')


def sweep(d, pts, rad):
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        r = rad(i / (n - 1)) * SS
        if r > 0:
            d.ellipse([x * SS - r, y * SS - r, x * SS + r, y * SS + r], fill=255)


def bez(p, n=140):
    p = np.array(p, float)
    t = np.linspace(0, 1, n)[:, None]
    k = len(p) - 1
    return sum(math.comb(k, i) * (1 - t) ** (k - i) * t ** i * p[i] for i in range(k + 1))


def leaf(d, p, w):
    sweep(d, bez(p), lambda t: w * math.sin(math.pi * min(1, .18 + .82 * t)) ** .9)


def curl(d, cx, cy, r, a0, turns, w, flip=1):
    """a scroll that rolls in, thick outside, a round bead at its heart"""
    n = 220
    pts = []
    for i in range(n):
        t = i / (n - 1)
        a = a0 + flip * turns * 2 * math.pi * t
        rr = r * (1 - .82 * t)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    sweep(d, pts, lambda t: w * (1 - .55 * t) * min(1, .35 + t * 4))
    b = w * .95 * SS
    d.ellipse([cx * SS - b, cy * SS - b, cx * SS + b, cy * SS + b], fill=255)


def mir(m, x=True, y=False):
    a = np.asarray(m)
    if x: a = np.maximum(a, a[:, ::-1])
    if y: a = np.maximum(a, a[::-1])
    return Image.fromarray(a)


def rr(d, box, r, fill=255):
    d.rounded_rectangle([v * SS for v in box], r * SS, fill=fill)


def corner(d, x, y, s):
    """top-left corner bunch: two scrolls and three leaves"""
    curl(d, x + 30 * s, y + 7 * s, 13 * s, math.pi, .95, 4.2 * s, 1)
    curl(d, x + 7 * s, y + 30 * s, 13 * s, -math.pi / 2, .95, 4.2 * s, -1)
    leaf(d, [(x + 16 * s, y + 16 * s), (x + 4 * s, y + 8 * s), (x - 9 * s, y - 9 * s)], 7 * s)
    leaf(d, [(x + 18 * s, y + 10 * s), (x + 16 * s, y - 2 * s), (x + 4 * s, y - 11 * s)], 4.6 * s)
    leaf(d, [(x + 10 * s, y + 18 * s), (x - 2 * s, y + 16 * s), (x - 11 * s, y + 4 * s)], 4.6 * s)
    leaf(d, [(x + 38 * s, y + 6 * s), (x + 52 * s, y - 5 * s), (x + 66 * s, y + 5 * s)], 4.4 * s)
    leaf(d, [(x + 6 * s, y + 38 * s), (x - 5 * s, y + 52 * s), (x + 5 * s, y + 66 * s)], 4.4 * s)


def crest(d, cx, y, s, up=1):
    """left half of the middle ornament (mirrored later)"""
    curl(d, cx - 25 * s, y - up * 3 * s, 12 * s, 0, .95, 4 * s, -up)
    leaf(d, [(cx - 6 * s, y - up * 2 * s), (cx - 16 * s, y - up * 22 * s), (cx - 34 * s, y - up * 19 * s)], 5.2 * s)
    leaf(d, [(cx - 5 * s, y), (cx - 7 * s, y - up * 20 * s), (cx - 13 * s, y - up * 30 * s)], 4.6 * s)
    leaf(d, [(cx - 34 * s, y), (cx - 50 * s, y - up * 9 * s), (cx - 66 * s, y + up * 2 * s)], 4.2 * s)


def rail(a, box, r, t, stops=GOLD):
    m, d = a.mask()
    x0, y0, x1, y1 = box
    rr(d, box, r)
    rr(d, (x0 + t, y0 + t, x1 - t, y1 - t), max(2, r - t), 0)
    a.metal(m, t * .5, stops)
    m, d = a.mask()  # a fine bright line inside the rail
    rr(d, (x0 + t * .42, y0 + t * .42, x1 - t * .42, y1 - t * .42), r - t * .42)
    rr(d, (x0 + t * .62, y0 + t * .62, x1 - t * .62, y1 - t * .62), r - t * .62, 0)
    a.flat(m.point(lambda v: int(v * .55)), (96, 40, 4) if stops is GOLD else (10, 40, 110))


def room_frame(name, gem, stops=GOLD):
    N = 320
    a = Art(N, N)
    rail(a, (19, 19, N - 19, N - 19), 46, 17, stops)
    m, d = a.mask()
    corner(d, 27, 27, 1.0)
    a.metal(mir(m, True, True), 5, stops)
    m, d = a.mask()
    crest(d, N / 2, 33, .95)
    a.metal(mir(m), 5, stops)
    m, d = a.mask()
    crest(d, N / 2, N - 27, .8, -1)
    a.metal(mir(m), 5, stops)
    for y, s in ((25, 1), (N - 25, .72)):
        m, d = a.mask()
        d.ellipse([(N / 2 - 17 * s) * SS, (y - 20 * s) * SS, (N / 2 + 17 * s) * SS, (y + 20 * s) * SS], fill=255)
        a.metal(m, 5, stops)
        a.gem(N / 2, y, 12 * s, 15 * s, gem)
    for x, y in ((30, 30), (N - 30, 30), (30, N - 30), (N - 30, N - 30)):
        a.gem(x, y, 7, 7, gem)
    a.save(f'home_rf_{name}.png', 256)


def banner_frame():
    W, H = 1080, 270
    a = Art(W, H)
    rail(a, (14, 16, W - 14, H - 14), 40, 17)
    m, d = a.mask()
    corner(d, 24, 26, 1.25)
    a.metal(mir(m, True, False), 6)
    m, d = a.mask()
    corner(d, 24, 24, 1.05)
    a.metal(mir(m).transpose(Image.Transpose.FLIP_TOP_BOTTOM), 6)
    for y, up, s in ((33, 1, 1.0), (H - 23, -1, .8)):
        m, d = a.mask()
        crest(d, W / 2, y, s, up)
        a.metal(mir(m), 5)
        a.gem(W / 2, y - 6 * max(up, 0), 14 * s, 13 * s, (232, 30, 44) if up > 0 else (28, 178, 92))
    a.save('home_banner_frame.webp')


def card(name, art, red, gem):
    """the app's own TOP art inside a new golden frame, with room for the title above"""
    W, H = 372, 334
    a = Art(W, H)
    top, bot = red
    g = np.linspace(0, 1, a.h)[:, None, None] * np.ones((1, a.w, 1))
    base = Image.fromarray((np.array(top) * (1 - g) + np.array(bot) * g).astype('uint8')).convert('RGBA')
    src = Image.open(f'assets/{art}.webp').convert('RGBA')
    src = src.crop((10, 10, src.width - 10, src.height - 8))  # without its own round edge
    k = 300 / src.width
    sw, sh = int(300 * SS), int(src.height * k * SS)
    src = src.resize((sw, sh), Image.LANCZOS)
    px, py = (a.w - sw) // 2, int(58 * SS)
    arr = np.asarray(src).astype(np.float32)
    side = np.minimum(np.arange(sw), np.arange(sw)[::-1])
    fade = np.clip(np.arange(sh) / (30 * SS), 0, 1)[:, None] * np.clip(side / (16 * SS), 0, 1)[None]
    hole = arr[..., 3] < 128
    if art == 'top_wealth':  # the white rest inside the ring belongs to the hole too
        yy, xx = np.mgrid[0:sh, 0:sw]
        hole |= (xx / sw - .502) ** 2 + ((yy / sh - .565) * sh / sw) ** 2 < .213 ** 2
    if art == 'top_cp':
        hole = nd.binary_dilation(hole, iterations=5 * SS)
        hole[:12] = hole[-12:] = False
    lab, n = nd.label(hole)
    keep = np.zeros_like(hole)
    holes = []
    for i in range(1, n + 1):
        ys, xs = np.where(lab == i)
        if len(ys) > 900 * SS * SS and ys.min() > 10 and ys.max() < sh - 10 and xs.min() > 10 and xs.max() < sw - 10:
            keep |= lab == i
            holes.append(((px + (xs.min() + xs.max()) / 2) / a.w, (py + (ys.min() + ys.max()) / 2) / a.h, (xs.max() - xs.min()) / a.w))
    al = np.where(keep, 255, arr[..., 3] * fade)
    lay = Image.fromarray(np.dstack([arr[..., :3], al]).clip(0, 255).astype('uint8'))
    base.alpha_composite(lay, (px, py))
    cut = Image.new('L', (a.w, a.h), 255)
    cut.paste(0, (px, py), Image.fromarray((nd.gaussian_filter(keep.astype(np.float32), 1) * 255).astype('uint8')))
    m, d = a.mask()
    rr(d, (18, 24, W - 18, H - 20), 34)
    base.putalpha(Image.fromarray(np.minimum(np.asarray(m), np.asarray(cut))))
    a.img = base
    rail(a, (10, 16, W - 10, H - 12), 40, 15)
    m, d = a.mask()
    corner(d, 20, 26, .95)
    a.metal(mir(m), 5)
    m, d = a.mask()
    corner(d, 20, 22, .85)
    a.metal(mir(m).transpose(Image.Transpose.FLIP_TOP_BOTTOM), 5)
    m, d = a.mask()
    crest(d, W / 2, 31, .85)
    a.metal(mir(m), 5)
    m, d = a.mask()
    crest(d, W / 2, H - 20, .7, -1)
    a.metal(mir(m), 5)
    a.gem(W / 2, 25, 13, 14, gem)
    a.gem(W / 2, H - 20, 9, 9, gem)
    print(name, 'holes', [tuple(round(v, 3) for v in h) for h in holes])
    a.save(f'home_card_{name}.webp')


def icons():
    N = 132
    c = N / 2

    def one(name, parts):
        a = Art(N, N)
        for p in parts: p(a)
        a.save(f'home_nav_{name}.png', 256)

    def M(f, r=9, **k):
        k = {'stops': SHINE, 'dark': (128, 44, 4), 'edge': 1.3, **k}
        def go(a):
            m, d = a.mask(); f(d); a.metal(m, r, **k)
        return go
    E = lambda d, x0, y0, x1, y1, fill=255: d.ellipse([v * SS for v in (x0, y0, x1, y1)], fill=fill)
    R = lambda d, x0, y0, x1, y1, r, fill=255: d.rounded_rectangle([v * SS for v in (x0, y0, x1, y1)], r * SS, fill=fill)
    Pg = lambda d, pts, fill=255: d.polygon([(x * SS, y * SS) for x, y in pts], fill=fill)

    def dome(d, x, y, r):
        sweep(d, bez([(x - r, y), (x - r * 1.35, y - r * 1.05), (x - r * .1, y - r * 1.15), (x, y - r * 1.75)]), lambda t: 1)
        pts = [tuple(p) for p in bez([(x - r, y), (x - r * 1.45, y - r * 1.1), (x - r * .1, y - r * 1.1), (x, y - r * 1.8)])]
        Pg(d, pts + [(2 * x - p[0], p[1]) for p in reversed(pts)])
        R(d, x - 1.6, y - r * 2.15, x + 1.6, y - r * 1.5, 1)

    def palace(d):
        dome(d, c, 62, 22)
        for x in (24, N - 24):
            dome(d, x, 58, 9)
            R(d, x - 8, 57, x + 8, 108, 3)
        R(d, 38, 60, N - 38, 108, 4)
        R(d, 12, 104, N - 12, 116, 4)

    def doors(a):
        m, d = a.mask()
        for x, w, y in ((c, 11, 76), (46, 5, 80), (N - 46, 5, 80), (24, 3.6, 74), (N - 24, 3.6, 74)):
            E(d, x - w, y - w, x + w, y + w); d.rectangle([(x - w) * SS, y * SS, (x + w) * SS, 103 * SS], fill=255)
        a.flat(m, (150, 28, 8))
    one('home', [M(palace, 7), doors])

    def pad(d):
        pts = [(30, 40), (52, 40), (58, 47), (74, 47), (80, 40), (102, 40)]
        R(d, 24, 36, N - 24, 84, 24)
        sweep(d, bez([(34, 56), (20, 74), (22, 100)]), lambda t: 17 - 4 * t)
        sweep(d, bez([(N - 34, 56), (N - 20, 74), (N - 22, 100)]), lambda t: 17 - 4 * t)

    def keys(a):
        m, d = a.mask()
        R(d, 33, 55, 57, 62, 3); R(d, 41.5, 46.5, 48.5, 70.5, 3)
        a.metal(m, 3, SILVER, shadow=1)
        for x, y, q in ((88, 48, (226, 48, 40)), (88, 68, (38, 150, 226)), (78, 58, (52, 176, 84)), (98, 58, (246, 150, 30))):
            a.gem(x, y, 5.6, 5.6, q)
    one('games', [M(pad, 13), keys])

    def ring(front):
        def f(d):
            th = -.38
            for i in range(700):
                t = i / 700 * 2 * math.pi
                if (math.sin(t) > 0) != front: continue
                x, y = 58 * math.cos(t), 17 * math.sin(t)
                r = (3.6 + 2.6 * abs(math.cos(t))) * SS
                X, Y = (c + x * math.cos(th) - y * math.sin(th)) * SS, (c + x * math.sin(th) + y * math.cos(th)) * SS
                d.ellipse([X - r, Y - r, X + r, Y + r], fill=255)
        return f
    one('live', [M(ring(False), 4), M(lambda d: E(d, c - 34, c - 34, c + 34, c + 34), 32), M(ring(True), 4)])

    def flap(a):
        m, d = a.mask()
        sweep(d, bez([(18, 36), (c, 88), (N - 18, 36)]), lambda t: 2.2)
        for s in (0, 1):
            q = [(20, 98), (52, 66)] if not s else [(N - 20, 98), (N - 52, 66)]
            sweep(d, bez(q), lambda t: 1.7)
        a.flat(m, (150, 74, 8))
        a.gem(c, 66, 10, 10, (226, 36, 44))
    one('msg', [M(lambda d: R(d, 12, 28, N - 12, 106, 13), 9), flap])
    one('me', [M(lambda d: (E(d, 22, 66, N - 22, 146), d.rectangle([0, 112 * SS, N * SS, N * SS], fill=0)), 16), M(lambda d: E(d, c - 24, 14, c + 24, 64), 22)])


def party():
    # popper
    a = Art(120, 120)
    m, d = a.mask()
    d.polygon([(v[0] * SS, v[1] * SS) for v in ((8, 112), (44, 38), (82, 76))], fill=255)
    d.ellipse([37 * SS, 31 * SS, 89 * SS, 83 * SS], fill=0)
    d.polygon([(v[0] * SS, v[1] * SS) for v in ((8, 112), (44, 38), (82, 76))], fill=255)
    a.metal(m, 14, shadow=2)
    st, d = a.mask()
    for k in (.3, .56, .82):
        p0, p1 = (8 + 36 * k, 112 - 74 * k), (8 + 74 * k, 112 - 36 * k)
        d.line([p0[0] * SS, p0[1] * SS, p1[0] * SS, p1[1] * SS], fill=255, width=int(9 * SS * k + 4))
    a.flat(Image.fromarray(np.minimum(np.asarray(st), np.asarray(m))), (226, 44, 26))
    m, d = a.mask()
    for i in range(300):
        t = i / 300 * 2 * math.pi
        x, y = 27 * math.cos(t), 9 * math.sin(t)
        X, Y = (63 + (x + y) * .707) * SS, (57 + (x - y) * .707) * SS
        d.ellipse([X - 3 * SS, Y - 3 * SS, X + 3 * SS, Y + 3 * SS], fill=255)
    a.metal(m, 3, shadow=0)
    rnd = np.random.RandomState(5)
    d = ImageDraw.Draw(a.img)
    cols = [(255, 196, 40), (240, 60, 50), (255, 140, 30), (60, 170, 240), (255, 236, 150), (240, 90, 150)]
    for i in range(26):
        q = -math.pi / 4 + rnd.uniform(-.75, .75); r = rnd.uniform(16, 58)
        x, y, s, b = 66 + r * math.cos(q), 54 + r * math.sin(q), rnd.uniform(2, 4.2), rnd.uniform(0, 3)
        d.polygon([((x + s * math.cos(b + k * math.pi / 2) * (1.5 if k % 2 else .8)) * SS, (y + s * math.sin(b + k * math.pi / 2) * (1.5 if k % 2 else .8)) * SS) for k in range(4)], fill=(*cols[i % 6], 255))
    a.save('home_popper.png', 128)
    # balloons
    a = Art(110, 130)
    red = [(0, (90, 4, 0)), (.3, (190, 24, 10)), (.6, (246, 74, 34)), (.85, (255, 150, 96)), (1, (255, 240, 226))]
    d = ImageDraw.Draw(a.img)
    d.line([tuple(v * SS) for v in bez([(74, 60), (58, 84), (76, 104), (62, 128)])], fill=(214, 150, 50, 255), width=3)
    d.line([tuple(v * SS) for v in bez([(38, 74), (56, 90), (54, 106), (62, 128)])], fill=(214, 150, 50, 255), width=3)
    for x, y, r, st in ((76, 30, 22, red), (38, 40, 29, GOLD)):
        m, d = a.mask()
        d.ellipse([(x - r) * SS, (y - r * 1.1) * SS, (x + r) * SS, (y + r * 1.14) * SS], fill=255)
        d.polygon([(x * SS, (y + r) * SS), ((x - 5) * SS, (y + r * 1.32) * SS), ((x + 5) * SS, (y + r * 1.32) * SS)], fill=255)
        a.metal(m, r, st, edge=.6, shadow=0)
    a.save('home_balloons.png', 128)
    # crown for the back of a room card (used very pale)
    a = Art(200, 150)
    m, d = a.mask()
    d.polygon([(x * SS, y * SS) for x, y in ((20, 38), (62, 82), (100, 14), (138, 82), (180, 38), (162, 124), (38, 124))], fill=255)
    for x, y, r in ((20, 34, 9), (100, 12, 11), (180, 34, 9)):
        d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=255)
    a.metal(m, 9, shadow=0)
    for x in (66, 100, 134): a.gem(x, 106, 9, 10, (226, 60, 60))
    a.save('home_crown.png', 128)


def bar():
    """the bottom bar: a golden wave with a polished rim like the frames, our palace line, small stars"""
    W, H = 1080, 236
    a = Art(W, H)
    x = np.arange(a.w) / a.w
    top = (40 + 15 * np.sin(x * 2 * math.pi * 1.0 + .5) + 5 * np.sin(x * 4 * math.pi + 1.2)) * SS
    low = top + (34 + 13 * np.sin(x * 2 * math.pi * 1.0 + 2.6)) * SS
    yy = np.arange(a.h)[:, None]
    body = np.clip(yy - top[None], 0, 1)
    k = np.clip(x[None] * .75 + yy / a.h * .35 - .1, 0, 1)
    rgb = ramp(k, [(0, (255, 206, 74)), (.35, (255, 164, 40)), (.7, (246, 118, 22)), (1, (222, 78, 12))])
    band = np.clip(yy - top[None], 0, 1) * np.clip(low[None] - yy, 0, 1)
    rib = ramp(np.clip(x[None] + 0 * yy, 0, 1), [(0, (255, 178, 44)), (.4, (244, 116, 22)), (1, (206, 52, 10))])
    rgb = rgb * (1 - band[..., None] * .8) + rib * band[..., None] * .8
    a.img = Image.fromarray(np.dstack([rgb, body * 255]).clip(0, 255).astype('uint8'))
    # palace line, dark on the right and light on the left
    m, d = a.mask()
    base = H - 6

    def dome(cx, r, y):
        p = [tuple(q * SS for q in v) for v in bez([(cx - r, y), (cx - r * 1.45, y - r * 1.1), (cx - r * .1, y - r * 1.1), (cx, y - r * 1.8)])]
        d.polygon(p + [(2 * cx * SS - q[0], q[1]) for q in reversed(p)], fill=255)
        d.rectangle([(cx - 1.2) * SS, (y - r * 2.2) * SS, (cx + 1.2) * SS, (y - r * 1.5) * SS], fill=255)
        d.rectangle([(cx - r) * SS, y * SS, (cx + r) * SS, H * SS], fill=255)

    for c, f in ((150, .8), (540, 1.05), (930, .8)):
        dome(c, 34 * f, base - 34 * f)
        for q in (-1, 1):
            dome(c + q * 62 * f, 17 * f, base - 26 * f)
            dome(c + q * 104 * f, 8 * f, base - 62 * f)
            d.rectangle([(c + q * 104 * f - 12 * f) * SS, (base - 40 * f) * SS, (c + q * 104 * f + 12 * f) * SS, (base - 36 * f) * SS], fill=255)
            dome(c + q * 140 * f, 12 * f, base - 14 * f)
        d.rectangle([(c - 165 * f) * SS, (base - 14 * f) * SS, (c + 165 * f) * SS, H * SS], fill=255)
    sky = np.asarray(m, np.float32) / 255
    lay = ramp(np.clip(x[None] + 0 * yy, 0, 1), [(0, (255, 226, 120)), (.3, (255, 190, 80)), (.5, (206, 74, 10)), (1, (170, 44, 6))])
    a.img.alpha_composite(Image.fromarray(np.dstack([lay, sky * 120]).clip(0, 255).astype('uint8')))
    # stars
    st = Image.new('RGBA', (a.w, a.h), (0, 0, 0, 0))
    d = ImageDraw.Draw(st)
    rnd = np.random.RandomState(11)
    for i in range(34):
        X = rnd.uniform(10, W - 10); Y = rnd.uniform(low[int(X * SS)] / SS + 4, H - 12); r = rnd.choice([1.6, 2.2, 3, 8], p=[.4, .3, .15, .15])
        if r < 5: d.ellipse([(X - r) * SS, (Y - r) * SS, (X + r) * SS, (Y + r) * SS], fill=(255, 240, 170, 170))
        else: d.polygon([((X + (r if q % 2 == 0 else r * .2) * math.cos(q * math.pi / 4)) * SS, (Y + (r if q % 2 == 0 else r * .2) * math.sin(q * math.pi / 4)) * SS) for q in range(8)], fill=(255, 250, 210, 235))
    a.img.alpha_composite(st.filter(ImageFilter.GaussianBlur(3)))
    a.img.alpha_composite(st)
    line = lambda y, w0: [d.ellipse([X - w0 * SS, y[X] - w0 * SS, X + w0 * SS, y[X] + w0 * SS], fill=255) for X in range(0, a.w, 2)]
    m, d = a.mask(); line(low, 1.7)
    a.flat(m, (255, 226, 130))
    m, d = a.mask(); line(top, 6.5)
    a.metal(m, 6, shadow=3)
    m, d = a.mask(); line(top - 1.5 * SS, 1.1)
    a.flat(m, (255, 247, 205))
    # the frames' ornament in the middle of the rim
    mid = float(top[a.w // 2]) / SS
    m, d = a.mask(); crest(d, W / 2, mid, .8)
    a.metal(mir(m), 5)
    a.gem(W / 2, mid - 1, 11, 11, (232, 30, 44))
    a.save('home_bar_day.webp')


def header():
    """his palace picture, but in bright golden day light"""
    i = Image.open('assets/home_header_bg.jpg').convert('RGB')
    v = np.asarray(i).astype(np.float32) / 255
    l = (v * (.3, .59, .11)).sum(-1)
    g = ramp(np.clip(l ** .8 * 1.1, 0, 1), [(0, (222, 92, 12)), (.3, (248, 134, 24)), (.55, (255, 176, 54)), (.78, (255, 214, 112)), (1, (255, 250, 226))])
    o = np.clip(g * .8 + (v ** .6) * 255 * .2, 0, 255)
    Image.fromarray(o.astype('uint8')).save(f'{OUT}/home_header_day.jpg', quality=84, optimize=True)
    print('home_header_day.jpg', os.path.getsize(f'{OUT}/home_header_day.jpg') // 1024, 'KB')


if __name__ == '__main__':
    todo = sys.argv[1:] or ['frames', 'banner', 'cards', 'icons', 'party', 'header', 'bar']
    if 'frames' in todo:
        room_frame('gold', (236, 40, 60))
        room_frame('crystal', (40, 130, 255), ICE)
        room_frame('rose', (255, 70, 150))
        room_frame('amethyst', (160, 50, 240))
        room_frame('emerald', (30, 190, 100))
    if 'banner' in todo: banner_frame()
    if 'cards' in todo:
        card('charm', 'top_wealth', ((190, 22, 14), (104, 4, 4)), (30, 190, 100))
        card('cp', 'top_cp', ((255, 128, 188), (214, 40, 122)), (170, 60, 240))
        card('family', 'top_family', ((190, 22, 14), (104, 4, 4)), (240, 40, 50))
    if 'icons' in todo: icons()
    if 'party' in todo: party()
    if 'header' in todo: header()
    if 'bar' in todo: bar()

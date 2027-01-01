# The 12 moving room frames (owner 2 Jan 2027): our own art, modelled here in code and rendered with Blender (pip install bpy).
# usage: art.py <out folder> <from> <to> <name ...>   names: a1 a2 a3 b1 b2 b3 c1 c2 c3 rose emerald star
# then fx.py adds the light, sparks and aura and writes the app files.
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'vipframes'))
import lib
from lib import *
HB = 1.84   # middle of the frame bar; the picture is +-2.42
METAL.update(cream=(.95, .78, .50), lilac=(.60, .46, .95), plum=(.30, .06, .72), copper=(.86, .36, .22), dcopper=(.60, .15, .07),
             blush=(.95, .62, .52), ice=(.42, .72, 1), dice=(.03, .20, .80), fire=(1, .50, .03), white=(.96, .94, 1), leafg=(.0, .40, .14))
F2 = '/home/user/second-app/fonts/'
both = lambda f: [f(s) for s in (1, -1)]
FLAT = lambda n, c: mat('fl' + n, c, 0, .7, .25, c)
SHINY = lambda n, c, e=.10: mat('sh' + n, c, .7, .16, e, c, 1)


def rrect(h, r, n=8, side=10):
    """closed path round a square: (x, y, nx, ny)"""
    P = []
    for cx, cy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            P.append((cx * (h - r) + r * math.cos(a), cy * (h - r) + r * math.sin(a), math.cos(a), math.sin(a)))
    return P


def bar(h, r, prof, m, z=0, smooth=True):
    P = rrect(h, r); K = len(prof); V = []; F = []
    for x, y, nx, ny in P:
        # a mitred corner: the offset goes along the normal
        for o, q in prof: V.append((x + nx * o, y + ny * o, z + q))
    n = len(P)
    for i in range(n):
        i2 = (i + 1) % n
        for j in range(K - 1): F.append((i * K + j, i2 * K + j, i2 * K + j + 1, i * K + j + 1))
    me = obj(V, F, m, smooth, name='bar'); return me


RND = lambda r, sq=.8: [(math.cos(a) * r, math.sin(a) * r * sq) for a in np.linspace(math.pi, 0, 11)]
BEV = lambda w, h=.10: [(-w, -.05), (-w * .86, h), (-w * .55, h * .55), (w * .55, h * .55), (w * .86, h), (w, -.05)]


def number(t, loc, size, m=None, back=None):
    f = F2 + 'Anton-Regular.ttf'
    for cand in ('AlfaSlabOne-Regular.ttf', 'BowlbyOneSC-Regular.ttf'):
        q = '/mnt/project-files/football-badges/source/fonts/' + cand
        if os.path.exists(q): f = q; break
    if back: text(t, back, (loc[0], loc[1] - .012, loc[2] - .03), size * 1.12, font=f, ext=.02, sx=1)
    return text(t, m or mat('num', (1, .80, .42), .35, .35, .55, (1, .82, .48), .4), loc, size, font=f, ext=.03, sx=1)


def poly(k, r, rot=0, sy=1): return [(r * math.sin(2 * math.pi * i / k + rot), r * sy * math.cos(2 * math.pi * i / k + rot)) for i in range(k)]


def starpts(n, r, q=.45, rot=0): return [(r * (q if i % 2 else 1) * math.sin(math.pi * i / n + rot), r * (q if i % 2 else 1) * math.cos(math.pi * i / n + rot)) for i in range(2 * n)]


def hexbadge(x, y, z, r, rim, rim2, face, t, size, tall=1.12, back=None):
    plate(poly(6, r * 1.30, sy=tall), rim2, z - .06, .05, .05, loc=(x, y)); plate(poly(6, r * 1.10, sy=tall), rim, z, .05, .05, loc=(x, y))
    plate(poly(6, r * .90, sy=tall), face, z + .08, .03, .03, loc=(x, y)); number(t, (x, y, z + .24), size, back=back)


def medal(x, y, z, r, rim, rim2, face, t, size, n=10, back=None):
    plate(starpts(n, r * 1.42, .80), rim2, z - .05, .04, .04, loc=(x, y)); o = ring(r * 1.02, r * .16, rim, z + .07); o.location = (x, y, 0)
    plate(poly(40, r * .92), face, z + .02, .03, .02, loc=(x, y)); number(t, (x, y, z + .16), size, back=back)


def shieldb(x, y, z, r, rim, rim2, face, t, size, back=None):
    S = [(0, 1.02), (.30, .86), (.86, .80), (.84, .05), (.58, -.55), (0, -1.08), (-.58, -.55), (-.84, .05), (-.86, .80), (-.30, .86)]
    plate([(a * r * 1.22, b * r * 1.20) for a, b in S][::-1], rim, z, .05, .05, loc=(x, y)); plate([(a * r * .96, b * r * .96) for a, b in S][::-1], rim2, z + .06, .04, .02, loc=(x, y))
    plate([(a * r * .84, b * r * .84) for a, b in S][::-1], face, z + .10, .03, .02, loc=(x, y)); number(t, (x, y + .02, z + .22), size, back=back)


def crown(x, y, z, w, m, velvet, g, pts=5):
    """front of a crown, w = half width"""
    sp = lambda a, b: np.array([(x + w * math.sin(q), y + b * w - .13 * w * math.cos(q) * 1.0, z + a + .25 * w * math.cos(q)) for q in np.linspace(-1.35, 1.35, 15)])
    for b, r in ((0, .13), (.24, .07)):
        q = sp(0, b); obj(*blade_mesh(q, np.full(15, r * w), np.full(15, r * w), 'round'), m, True)
    ball((x, y + .42 * w, z + .02), w * .74, velvet, sc=(1.12, .82, .45))
    for i in range(pts):
        q = -1.15 + 2.3 * i / (pts - 1); xx = x + w * math.sin(q); L = w * (1.0 if i == pts // 2 else .80)
        o = blade(L, .17 * w, m, (xx, y + .08 * w, z + .30 * w * math.cos(q) + .05), -q * .42, .30 * (1 if q > 0 else -1) if q else 0, kind='round', shape='spear')
        tx = xx + math.sin(q * .30) * L * .98; ball((tx, y + .08 * w + L * .97, z + .30 * w * math.cos(q) + .05), .105 * w, m)
    for q in (-.75, 0, .75): gem((x + w * .95 * math.sin(q), y - .02 * w, z + .30 * w * math.cos(q) + .10), (.13 if q else .17) * w, (.13 if q else .17) * w, g, m)


def heart(x, y, z, r, m, rim=None, rim2=None):
    P = []
    for i in range(44):
        t = 2 * math.pi * i / 44; P.append((r * math.sin(t) ** 3 * 1.0, r * (.8125 * math.cos(t) - .3125 * math.cos(2 * t) - .125 * math.cos(3 * t) - .0625 * math.cos(4 * t) + .10)))
    if rim2: plate([(a * 1.42, b * 1.42) for a, b in P], rim2, z - .05, .05, .008, loc=(x, y))
    if rim: plate([(a * 1.22, b * 1.22) for a, b in P], rim, z, .06, .008, loc=(x, y))
    V = []; F = []; K = len(P)
    for s, h in ((1, .0), (.90, .55), (.70, .85), (.40, 1.0)): V += [(a * s, b * s, h * r * .42) for a, b in P]
    for j in range(3):
        for i in range(K): i2 = (i + 1) % K; F.append((j * K + i, j * K + K + i, j * K + K + i2, j * K + i2))
    F.append(tuple(range(3 * K, 4 * K))[::-1]); return obj(V, F, m, False, (x, y, z + .08))


def wings(x, y, z, n, L0, L1, W, a0, a1, rim, face, bend=.5, dx=0., dy=0., wig=.05, shape='feather', flips=(1, -1), cx=0.):
    for f in flips:
        for i in range(n):
            t = i / max(1, n - 1)
            o = blade(L0 + (L1 - L0) * t, W * (1 - .25 * t), rim, (x + dx * t, y + dy * t, z - .016 * i), a0 + (a1 - a0) * t, bend, shape=shape, flip=f, inlay=face)
            if cx: o.location.x += cx
            o['wig'] = wig * (1 - .4 * t); o['ph'] = t * 1.4


def swept(x, y, z, specs, rim, face, up=1, wig=.05, flips=(1, -1)):
    """long feathers that lie along the bar and open to a few sharp points. specs: dx, dy, length, width, angle from the bar, coloured"""
    for f in flips:
        for i, (dx, dy, L, W, a, c) in enumerate(specs):
            m = face if c else rim
            o = blade(L, W, m, (x + dx, y + dy * up, z + .018 * i), -math.pi / 2 + a * up, .30 * up, shape='sharp', flip=f, h=W * .62); o['wig'] = wig * (1 - .1 * i); o['ph'] = i * .55
            if c: q = blade(L * 1.04, W * 1.34, rim, (x + dx - .01, y + dy * up, z + .018 * i - .05), -math.pi / 2 + a * up, .30 * up, shape='sharp', flip=f, h=W * .30); q['wig'] = wig * (1 - .1 * i); q['ph'] = i * .55


TOP = [(.00, -.05, 1.35, .17, -.02, 1), (.02, .03, 1.22, .15, .10, 0), (.00, .08, .98, .16, .24, 1), (.02, .10, .74, .13, .42, 0), (.72, .00, .86, .13, .05, 0), (.78, .05, .66, .11, .24, 1), (.80, .08, .46, .09, .48, 0), (-.02, .10, .50, .11, .66, 1)]
LOW = [(.00, -.10, 1.20, .14, -.10, 0), (.04, -.14, .92, .12, -.26, 1), (.04, -.14, .62, .10, -.46, 0)]


def leafrow(x, y0, y1, n, L, W, m, m2, rot=-.55, bend=.75, z=-.05, wig=.03, shape='leaf'):
    for f in (1, -1):
        for i in range(n):
            t = i / (n - 1); o = blade(L * (1 - .15 * abs(2 * t - 1)), W, m, (x, y0 + (y1 - y0) * t, z + .01 * i), rot, bend, shape=shape, flip=f, inlay=m2); o['wig'] = wig; o['ph'] = t * 5


def corner(c, m, m2, g, sy=(1, -1), out=.40, z=.10):
    """slender corner point with two small leaves and a stone"""
    for fx in (1, -1):
        for fy in sy:
            r0 = -math.pi / 4 if fy > 0 else -3 * math.pi / 4
            x, y = c - .16, (c - .16) * fy
            blade(out * 1.25, .17, m, (x, y, z), r0, 0, shape='spear', flip=fx); blade(out * .95, .095, m2, (x, y, z + .05), r0, 0, shape='spear', flip=fx)
            for s in (1, -1):
                blade(out * 1.15, .12, m, (x + .03, y + .03 * fy, z + .02), r0 + 1.05 * s, .55 * s * -1, shape='sharp', flip=fx)
                blade(out * .85, .09, m, (x, y, z + .01), r0 + .50 * s, .9 * s, shape='sharp', flip=fx)
            if g: gem((x * fx, y, z + .14), .085, .085, g, m, k=6)


# ------------------------------------------------------------------ set A: leaf sides, crown on top, number stone below
def setA(t):
    g, d, p = metal('gold'), metal('dgold'), metal('pale')
    b1, b2, lf, lf2, cf, st, vel, face = {
        1: (metal('cream'), g, g, p, SHINY('r', (.85, .03, .03)), gm('red'), SHINY('rv', (.80, .01, .02), .3), FLAT('fr', (.55, .0, .02))),
        2: (metal('lilac'), metal('white'), g, metal('cream'), SHINY('v', (.38, .10, .95)), gm('pur'), SHINY('vv', (.34, .04, .95), .3), FLAT('fv', (.16, .02, .62))),
        3: (metal('blush'), metal('copper'), metal('copper'), metal('blush'), SHINY('c', (.75, .06, .03)), gm('red'), SHINY('cv', (.62, .02, .02), .3), FLAT('fc', (.40, .015, .01)))}[t]
    rimm = g if t < 3 else metal('copper')
    bar(HB, .10, BEV(.12, .12), b1); bar(HB - .15, .55, RND(.055), b2, .10); bar(HB + .12, .08, RND(.03), b2, .0)
    leafrow(HB + .07, -1.50, 1.12, 9, .56, .105, lf, None, rot=-.80, bend=.85, z=.04, wig=.08, shape='sharp'); leafrow(HB + .05, -1.36, 1.26, 9, .36, .08, lf2, None, rot=-.55, bend=.7, z=.10, wig=.06, shape='sharp')
    corner(HB, b1, cf, st)
    # inner corner curls
    c = HB - .10
    for fx in (1, -1):
        for fy in (1, -1):
            P = [(c, c)] + [(c - .55 + .55 * math.sin(q), c - .55 + .55 * math.cos(q)) for q in np.linspace(0, math.pi / 2, 12)]
            P = [(a * fx, b * fy) for a, b in P]; plate(P if fx * fy < 0 else P[::-1], b1, .05, .05, .02)
    # top: wings that leave the crown
    swept(.22, HB + .02, .20, TOP, rimm, cf); swept(.24, HB + .02, .16, LOW, lf2, rimm)
    crown(0, HB - .06, .46, .38, rimm, vel, st)
    gem((0, HB - .30, .40), .08, .13, st, rimm, k=4)
    # bottom: two braided ribbons, number stone in the middle
    for f in (1, -1):
        for L, W, x, y, r, be, m in ((1.42, .12, .30, -HB - .16, -1.42, -.34, rimm), (1.42, .12, .30, -HB + .18, -1.75, .42, lf2), (.90, .11, .42, -HB + .02, -1.15, .5, b2)):
            o = blade(L, W, m, (x, y, .18), r, be, shape='sharp', flip=f); o['wig'] = .015
    swept(.22, -HB + .05, .26, [(.0, .05, .95, .14, .16, 0), (.0, .10, .72, .13, .36, 1), (.0, .10, .50, .11, .62, 0), (.95, .0, .62, .11, .22, 1), (1.0, .0, .44, .09, .5, 0)], rimm, cf)
    hexbadge(0, -HB + .03, .46, .35, rimm, b2 if t != 2 else d, face, str(t), .68, back=d)
    if t < 3:
        for f in (1, -1):
            gem(((HB - .15) * f, .05, .22), .13, .15, mat('dia%d' % t, (1, .86, .45) if t == 1 else (.80, .68, 1), .6, .07, .35, (1, .8, .3) if t == 1 else (.7, .5, 1), 1), rimm if t == 1 else metal('white'), k=4)
            for s in (1, -1): blade(.42, .07, rimm if t == 1 else metal('white'), ((HB - .16), .05 + .16 * s, .20), 0 if s > 0 else math.pi, 0, shape='sharp', flip=f)


# ------------------------------------------------------------------ set B: slim bar, number shield in the corner
def setB(t):
    g, d, p = metal('gold'), metal('dgold'), metal('pale')
    b1, lt, face, st, crys = {
        1: (g, p, FLAT('o', (.85, .20, .01)), gm('red'), [gemm('k1', (1, .16, .10)), gemm('k1b', (1, .45, .30))]),
        2: (SHINY('bv', (.42, .16, .95)), metal('white'), FLAT('v3', (.20, .02, .66)), gm('pur'), [gemm('k2', (.50, .16, 1)), gemm('k2b', (.80, .60, 1))]),
        3: (metal('copper'), metal('blush'), FLAT('c2', (.45, .02, .015)), gemm('k3', (.85, .12, .03)), [metal('dcopper'), metal('copper')])}[t]
    bar(HB + .08, .05, BEV(.08, .10), b1); bar(HB - .015, .05, RND(.02), lt, .06); bar(HB + .175, .05, RND(.02), lt, .06)
    # top feathers
    v2 = SHINY('v2', (.30, .03, .85), .2)
    swept(.16, HB + .08, .20, [(a_ * .92, b_, L * .95, W * .82, q, c) for a_, b_, L, W, q, c in TOP], lt if t == 2 else b1, v2 if t == 2 else lt); swept(.18, HB + .06, .16, LOW[:2], b1, lt)
    if t == 1: crown(0, HB + .04, .44, .27, g, SHINY('rv', (.80, .01, .02), .3), gm('red'))
    else: gem((0, HB + .12, .40), .22, .25, st, b1 if t == 3 else lt, k=4)
    # bottom corners: leaves that open from a stone flower
    for f in (1, -1):
        for i, (L, r, be) in enumerate(((1.15, .02, .05), (.90, .18, .1), (.70, .42, .1), (.72, 1.12, -.1), (.92, 1.36, -.1), (1.18, 1.53, -.05))):
            o = blade(L, .14, b1 if i % 2 == 0 else lt, (HB + .04, -HB - .04, .16 + .01 * (i % 3)), r, be, shape='flame', flip=f, inlay=lt if i % 2 == 0 else None); o['wig'] = .035; o['ph'] = i * .7
        for j in range(2):
            for i in range(6 - j): crystal(((HB + .02), -HB - .02, .26 + .08 * j), .36 - .10 * j, .10, crys[j], i * 2 * math.pi / (6 - j) + j * .5, f)
        ball(((HB + .02) * f, -HB - .02, .46), .07, lt)
        # top corners
        blade(.50, .10, b1, (HB + .10, HB + .10, .12), math.pi, -.3, shape='sharp', flip=f); blade(.50, .10, b1, (HB + .10, HB + .10, .12), math.pi / 2, .3, shape='sharp', flip=f)
        gem(((HB + .09) * f, HB + .09, .18), .12, .12, st, lt, k=4)
    x, y = -HB + .30, HB - .30
    for f in (1, -1):
        for i in range(5):
            o = blade(.56 - .05 * i, .085, lt if i % 2 == 0 else b1, (.18, y + .06 - .10 * i, .38 + .01 * i), -.50 - .30 * i, .5, shape='sharp', flip=f); o.location.x += x; o['wig'] = .07; o['ph'] = i * .5
    shieldb(x, y, .54, .37, b1, lt, face, str(t), .56, back=d)


# ------------------------------------------------------------------ set C: wide bright frames, number medal on top
def setC(t):
    g, d, p = metal('gold'), metal('dgold'), metal('pale')
    if t < 3:
        b1, b2, lt, en_, st = ((metal('fire'), g, p, SHINY('cr', (.90, .02, .01), .28), gm('red')) if t == 1 else
                               (metal('ice'), SHINY('ib', (.10, .38, 1), .16), metal('white'), SHINY('db', (.01, .10, .75), .25), gm('blue')))
        bar(HB, .06, BEV(.17, .13), b1); bar(HB - .18, .05, RND(.035), lt, .03); bar(HB + .17, .05, RND(.035), b2, .03); bar(HB, .06, RND(.05), b2, .05)
        corner(HB + .02, b2 if t == 1 else lt, en_, None, out=.40, z=.14)
        for f in (1, -1):
            if t == 1:      # a chain of little flames down both sides, a ruby bud above
                for i in range(7):
                    y = .55 - .30 * i
                    blade(.40, .10, lt, (HB, y, .16 + .01 * i), .35, -.5, shape='leaf', flip=f); blade(.40, .10, b1, (HB, y, .16 + .01 * i), -.35, .5, shape='leaf', flip=f); gem((HB * f, y + .05, .26), .06, .10, st, g, k=4)
                for a in (-.6, 0, .6): blade(.50, .14, g if a else p, (HB, .82, .24), a, -a * .8, shape='leaf', flip=f, inlay=en_)
                gem((HB * f, 1.02, .36), .17, .24, st, g, pointed=True)
            else:           # ice: dark slanted stones and frost leaves
                for y in (.95, .68): plate([(-.20 * f, -.02), (.26 * f, .10), (.20 * f, -.16), (-.26 * f, -.28)][::-f], lt, .14, .04, .03, loc=(HB * f, y)); plate([(-.13 * f, -.05), (.18 * f, .04), (.13 * f, -.13), (-.18 * f, -.22)][::-f], en_, .20, .03, .015, loc=(HB * f, y))
                for i in range(5): o = blade(.46, .09, lt if i % 2 else b1, (HB + .10, -1.15 + .30 * i, .12), .15, -.25, shape='flame', flip=f); o['wig'] = .04; o['ph'] = i
        rr, ff = (g, en_) if t == 1 else (lt, b2)
        for s in (1, -1): swept(.24, s * (HB + .01), .22, TOP, rr, ff, s if s > 0 else 1); swept(.26, s * HB, .18, LOW, b1 if t == 1 else b2, lt, 1)
        medal(0, HB + .04, .46, .33, lt if t == 2 else g, b2 if t == 2 else p, en_, str(t), .60, 8, back=d if t == 1 else SHINY('db', (.01, .10, .75), .25))
        if t == 1: crown(0, -HB - .16, .44, .34, g, SHINY('rv', (.80, .01, .02), .3), gm('red'))
        else:
            gem((0, -HB + .02, .42), .22, .27, gm('blue'), lt, k=6)
            for a in (-.7, 0, .7): blade(.45, .09, lt, (0, -HB + .18, .34), a, 0, shape='spear')
    else:
        b1, lt, dk = metal('copper'), metal('blush'), metal('dcopper')
        bar(HB, .22, BEV(.13, .12), b1); bar(HB - .10, .20, RND(.03), lt, .06)
        P = np.array(rrect(HB, .30, 10)); P = np.concatenate([P, P[:1]]); D = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P[:, :2], axis=0).T))]); u = np.linspace(0, D[-1], 420)
        Q = np.stack([np.interp(u, D, P[:, j]) for j in range(4)], 1); kk = 2 * math.pi * 8 / D[-1]
        for ph, m in ((.4, lt), (.4 + math.pi, b1)):        # two silk ribbons wound round the whole frame
            o = np.sin(u * kk + ph); q = np.stack([Q[:, 0] + Q[:, 2] * .13 * o, Q[:, 1] + Q[:, 3] * .13 * o, .17 + .07 * np.cos(u * kk + ph)], 1)
            w = .065 * (1 + .35 * o); obj(*blade_mesh(q, w, w * .6, 'round'), m, True)
        swept(.26, HB + .02, .30, [(a_, b_, L * 1.1, W * 1.25, q * .8, c) for a_, b_, L, W, q, c in TOP], lt, b1); swept(.28, HB, .26, LOW, b1, lt)
        corner(HB + .02, b1, lt, None, out=.38, z=.24)
        both(lambda f: [blade(.46, .10, lt, (.34, HB + .12 - .12 * i, .40), -.5 - .5 * i, .4, shape='leaf', flip=f) for i in range(3)])
        hexbadge(0, HB - .0, .48, .36, lt, dk, mat('cface', (.85, .32, .10), .6, .2, .2, None, 1), '3', .70, 1.05, back=dk)


# ------------------------------------------------------------------ the three without numbers
def rosebud(x, y, z, R, cols, rim, rot=0.):
    for j, (r, n) in enumerate(((1, 7), (.84, 6), (.68, 6), (.52, 5), (.37, 4), (.22, 3))):
        for i in range(n):
            a = 2 * math.pi * i / n + rot + j * .55; hw = math.pi / n * 1.30; V = []; F = []; V2 = []
            nu, nv = 12, 8
            for v in range(nv + 1):
                q = v / nv
                for u in range(nu + 1):
                    s = 2 * u / nu - 1; rr = R * r * (.15 + .85 * q) * (1 - .20 * abs(s) ** 3 * q + .05 * q * math.cos(7 * s + i * 2 + j)); an = a + s * hw * (.55 + .45 * q)
                    zz = R * (.16 * j + .42 * q - .55 * max(0, q - .72) * 1.9 * (1 if j < 3 else .4)) + .05 * R * s + .012 * i
                    V.append((rr * math.cos(an), rr * math.sin(an), zz))
            for v in range(nv):
                for u in range(nu): k = v * (nu + 1) + u; F.append((k, k + nu + 1, k + nu + 2, k + 1))
            obj(V, F, cols[j % len(cols)], True, (x, y, z), name='petal')
            e = np.array(V[nv * (nu + 1):]) ; obj(*blade_mesh(e, np.full(nu + 1, .022 * R), np.full(nu + 1, .022 * R), 'round'), rim, True, (x, y, z))


def swan(f, x, y, z, s, body, wing_, crownm):
    sp = np.array([(.10, -.30), (-.22, -.20), (-.42, .02), (-.44, .28), (-.28, .50), (-.10, .68), (-.10, .86), (-.24, .98), (-.40, .94)]); k = np.arange(len(sp)); from scipy.interpolate import CubicSpline
    q = np.linspace(0, len(sp) - 1, 40); c = CubicSpline(k, sp)(q); w = np.interp(q, [0, 1.5, 4, 6.5, 7.5, 8], [.18, .15, .085, .066, .088, .055]) * s
    P = np.stack([(x + c[:, 0] * s), (y + c[:, 1] * s), np.full(40, z)], 1); V, F = blade_mesh(P, w, w * .9, 'round'); V = np.array(V); V[:, 0] *= f
    obj(V, F if f > 0 else [a[::-1] for a in F], body, True)
    ball((f * (x + .16 * s), y - .34 * s, z - .05), .40 * s, body, sc=(1.25, .62, .5))
    blade(.22 * s, .05 * s, metal('gold'), (x - .38 * s, y + .93 * s, z), math.pi * .62, .2, kind='round', shape='horn', flip=f)
    ball((f * (x - .29 * s), y + .99 * s, z + .09 * s), .022 * s, metal('black'))
    for i in range(3): blade(.20 * s, .035 * s, crownm, (x - .22 * s + .05 * s * (i - 1), y + 1.06 * s, z + .03), .35 * (1 - i), 0, kind='round', shape='spear', flip=f)
    for i in range(9):
        t = i / 8; o = blade((1.15 - .45 * t) * s, .11 * s, wing_[i % 3], (x - .02 * s + .22 * t * s, y - .42 * s + .10 * t * s, z + .10 + .02 * i), -.02 - 1.0 * t, .45, shape='sharp', flip=f); o['wig'] = .05; o['ph'] = t * 1.2


def rose():
    g, p, w = metal('gold'), metal('pale'), metal('white'); li = metal('lilac')
    pu = [mat('pt%d' % i, c, .15, .32, .16, c, .6) for i, c in enumerate(((.17, .03, .78), (.11, .015, .60), (.20, .04, .85), (.08, .01, .45), (.14, .02, .62)))]
    rim = mat('prim', (.52, .30, 1), .2, .3, .25, (.5, .3, 1), .5); fe = mat('fe', (.95, .92, 1), .25, .3, .12, None, .5); fl = mat('fl', (.36, .17, 1), .4, .25, .15, None, .6)
    bar(HB, .10, BEV(.15, .10), g); bar(HB, .10, RND(.07), fl, .03); bar(HB - .17, .10, RND(.03), p, .03)
    # silk that hangs from the roses, and side feathers
    for f in (1, -1):
        for i in range(5): o = blade(1.20 - .10 * abs(i - 1), .10, (fe, fl)[i % 2], (HB - .05 + .05 * i, .38, .16 - .01 * i), math.pi - .22 + .15 * i, .30, shape='leaf', flip=f); o['wig'] = .05; o['ph'] = i * .6
        rosebud(f * (HB - .04), HB - .08, .24, .60, pu, rim, .3 * f); rosebud(f * (HB + .06), .92, .30, .50, pu, rim, 1.1 * f); rosebud(f * (HB - .84), HB + .22, .20, .33, pu, rim, .7 * f); rosebud(f * (HB + .16), .26, .26, .30, pu, rim, 2. * f)
        for a, x, y in ((-.9, HB + .1, 1.35), (2.3, HB - .32, 1.35), (1.9, HB - .18, .72), (1.2, HB - .9, HB - .02)): blade(.34, .11, li, (x, y, .14), a, .3, shape='leaf', flip=f, inlay=fl)
        swan(f, HB - .02, -HB + .30, .34, .98, pu[0], (fe, fl, li), g)
        for i, r in enumerate((.07, .055, .045)): ball((f * (.62 + .17 * i), HB - .16 - .02 * i, .26), r, mat('pearl', (.9, .8, 1), .3, .12, .2, None, 1))
    swept(.16, HB, .30, [(.0, .10, .62, .11, .55, 0), (.0, .06, .74, .12, .30, 1), (.0, .0, .80, .12, .05, 0), (.0, -.08, .70, .11, -.22, 1), (.0, -.12, .52, .10, -.50, 0)], fe, li, wig=.09)
    heart(0, HB - .02, .40, .24, gm('pur'), g, p)
    swept(.18, -HB - .02, .34, [(.0, -.10, 1.45, .17, .02, 0), (.0, -.04, 1.38, .16, .16, 1), (.0, .04, 1.20, .15, .32, 0), (.0, .10, .96, .14, .50, 1), (.0, .14, .70, .12, .72, 0)], fe, fl, wig=.09)
    heart(0, -HB + .0, .52, .29, gm('pur'), g, p); crown(0, -HB + .36, .56, .13, g, fl, gm('pur'), 3)


def emerald():
    g, d, p = metal('gold'), metal('dgold'), metal('pale'); gr = SHINY('eg', (.0, .20, .06), .08); gr2 = SHINY('eg2', (.0, .36, .11), .10); eg = gemm('ee', (.0, .30, .07))
    bar(HB + .18, .04, BEV(.24, .08), gr); bar(HB + .42, .04, RND(.04), g, .03); bar(HB - .04, .04, RND(.045), g, .05); bar(HB + .14, .04, RND(.022), p, .07)
    # golden arches on the inside
    for side in range(4):
        R = Matrix.Rotation(side * math.pi / 2, 4, 'Z'); e = empty(); e.matrix_world = R
        for f in (1, -1):
            for x0, L in ((.36, .66), (.98, .66)):      # flame arches
                blade(L, .085, g, (x0, HB - .06, .14), -math.pi / 2 - .38, .80, shape='leaf', flip=f, parent=e); blade(L * .62, .06, p, (x0 + .05, HB + .06, .16), -math.pi / 2 + .30, -.7, shape='sharp', flip=f, parent=e)
            blade(.26, .07, g, (.98, HB - .06, .15), math.pi, 0, shape='spear', flip=f, parent=e)
    def stone(x, y, r, rot, big):
        e = empty((x, y, 0)); e.rotation_euler = (0, 0, rot)
        for f in (1, -1):
            for i, (L, a, b, m, m2) in enumerate(((1.25, -1.50, .30, g, gr2), (1.05, -1.78, .55, p, None), (.85, -1.22, -.5, g, None), (.62, -2.20, .6, g, gr2), (.55, -.70, -.7, p, None), (.42, -2.65, .6, g, None))):
                o = blade(L * big, .12 * big, m, (.12, .0, .20 + .02 * i), a, b, shape='sharp', flip=f, parent=e, inlay=None); o['wig'] = .03; o['ph'] = i
        for a in (math.pi, 0): blade(.62 * big if a else .34 * big, .10 * big, p, (0, 0, .24), a, 0, shape='sharp', parent=e)
        plate(poly(36, r * 1.25), d, .26, .04, .03, e); plate(poly(36, r * 1.10), g, .31, .04, .03, e); gem((0, 0, .40), r, r, eg, None, parent=e, h=.5)
    stone(0, HB + .08, .25, 0, 1.15); stone(0, -HB - .10, .21, math.pi, 1.0); stone(HB + .14, 0, .20, -math.pi / 2, .80); stone(-HB - .14, 0, .20, math.pi / 2, .80)
    for f in (1, -1):
        for s in (1, -1):
            c = HB + .20; gem((c * f, c * s, .24), .12, .12, eg, g)
            for a in ((.75, 1.57 + .05, -.5), (.75, -.05, .5)) if s > 0 else ((.75, 1.57 - .05, .5), (.75, math.pi + .05, -.5)):
                if s > 0: a = (a[0], a[1] if a[1] > 1 else math.pi, a[2] if a[1] > 1 else -a[2])
                else: a = (a[0], a[1] if a[1] < 2 else 0, a[2])
                blade(a[0], .11, g, (c, c * s, .18), a[1], a[2], shape='flame', flip=f, inlay=p)


def star():
    g, d, p = metal('gold'), metal('dgold'), metal('pale'); vi = mat('vp', (.25, .07, .72), .55, .28, .10, None, .8); vd = SHINY('vd', (.28, .05, .70), .12)
    bar(HB + .18, .05, BEV(.23, .05), vi); bar(HB + .40, .05, RND(.035), g, .03); bar(HB - .05, .16, RND(.045), g, .05); bar(HB - .12, .16, RND(.02), d, .03)
    rng_ = np.random.default_rng(4)
    for side in range(4):
        a = side * math.pi / 2; c, s = round(math.cos(a)), round(math.sin(a))
        for i, u in enumerate((-1.45, -1.05, -.70, .70, 1.05, 1.45)):
            x, y = u, HB + .20 + .05 * (1 if i % 2 else -1); r = .105 if i % 2 else .075
            o = plate(starpts(5, r, .42, .2 * (i % 3 - 1)), p if i % 2 else g, .13, .02, .012, loc=(x * c - y * s, x * s + y * c)); o['pul'] = 0; del o['pul']
    for f in (1, -1):
        for s in (1, -1): gem(((HB + .20) * f, (HB + .20) * s, .20), .14, .14, gm('pur'), g)
        for s in (1, -1):       # sides: a violet diamond held by two golden horns
            blade(.68, .11, g, (HB + .02, .08 * s, .22), .12 if s > 0 else math.pi - .12, -.55 * s, shape='horn', flip=f, inlay=None, kind='ridge'); blade(.46, .09, p, (HB + .06, .05 * s, .24), -.25 if s > 0 else math.pi + .25, -.5 * s, shape='horn', flip=f)
        gem(((HB - .02) * f, 0, .34), .22, .16, gm('pur'), p, k=4)
    swept(.12, HB - .0, .24, [(.0 + .20 * i, .0, 1.30 - .13 * i, .10, -.06 - .055 * i, i % 2) for i in range(7)], g, p, wig=.05); swept(.12, HB + .12, .28, [(.0, .0, .80, .09, .05, 0), (.0, .03, .60, .08, .28, 1), (.0, .05, .42, .07, .52, 0)], g, vd)
    gem((0, HB + .09, .42), .16, .21, gm('pur'), g, pointed=True)
    swept(.22, -HB + .0, .26, [(.0, -.04, 1.15, .13, .14, 0), (.0, .02, 1.32, .15, .32, 1), (.0, .08, 1.42, .16, .50, 0), (.0, .12, 1.20, .14, .68, 1), (-.02, .14, .90, .12, .86, 0)], g, p, wig=.10); swept(.16, -HB - .02, .40, [(.0, .0, .62, .12, .20, 0), (.0, .04, .72, .12, .46, 1), (.0, .08, .62, .11, .72, 0)], metal('lilac'), vd, wig=.09)
    ob = ring(.25, .05, g, .50); ob.location = (0, -HB - .12, 0); gem((0, -HB - .12, .50), .22, .22, gm('pur'), None, h=.6); gem((0, -HB + .28, .52), .11, .15, gm('pur'), p, k=4)


GM = {'red': (.95, .01, .03), 'pur': (.24, .03, 1), 'blue': (.02, .25, 1)}
def gm(n): return gemm(n, GM[n])
ALL = {**{'a%d' % i: (lambda i=i: setA(i)) for i in (1, 2, 3)}, **{'b%d' % i: (lambda i=i: setB(i)) for i in (1, 2, 3)}, **{'c%d' % i: (lambda i=i: setC(i)) for i in (1, 2, 3)}, 'rose': rose, 'emerald': emerald, 'star': star}


def scene(k, res, samples):
    reset(res, samples); s = bpy.context.scene; s.camera.data.ortho_scale = 4.84; 
    ALL[k]()
    for o in bpy.data.objects:
        if 'wig' in o: o['wig'] *= 1.7
    return s


if __name__ == '__main__':
    out, a, b = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    for k in sys.argv[4:]:
        s = scene(k, int(os.environ.get('RES', 576)), int(os.environ.get('SPP', 12)))
        if os.environ.get('THREADS'): s.render.threads_mode = 'FIXED'; s.render.threads = int(os.environ['THREADS'])
        os.makedirs(f'{out}/{k}', exist_ok=True)
        for i in range(a, b):
            f = f'{out}/{k}/{i:03d}.png'
            if not os.path.exists(f): anim(i / 32); render(f)

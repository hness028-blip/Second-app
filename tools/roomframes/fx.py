# light, sparks, aura and the app files for the room frames. usage: fx.py <in> <out> <name ...>
import sys, os, math, numpy as np
from PIL import Image
from scipy import ndimage as ni
N = 32; S = 576; U = S / 4.84; HB = 1.84
Y, X = np.mgrid[0:S, 0:S].astype(np.float32); xx = (X - S / 2) / U; yy = (S / 2 - Y) / U
px = lambda x: S / 2 + x * U
py = lambda y: S / 2 - y * U
T = 256


def tn(c, seed):
    r = np.random.default_rng(seed).random((c, c)); z = ni.zoom(np.tile(r, (3, 3)), T / c, order=3, mode='grid-wrap', grid_mode=True); return z[T:2 * T, T:2 * T].astype(np.float32)


NO = [tn(6, 1), tn(14, 2), tn(30, 3)]
samp = lambda k, u, v: ni.map_coordinates(NO[k], [(v * T) % T, (u * T) % T], order=1, mode='grid-wrap')
G = (1, .80, .35); V = (.70, .45, 1); R = (1, .58, .36); B = (.30, .85, 1)
# hole = inner half width, aura colour and strength, sparks colour, running light, lightning
C = {'a1': dict(c=G, sp=(1, .95, .8), n=26), 'a2': dict(c=V, sp=(.95, .88, 1), n=24), 'a3': dict(c=R, sp=(1, .9, .85), n=16),
     'b1': dict(c=G, sp=(1, .93, .7), n=10, run=(1, .95, .7)), 'b2': dict(c=V, sp=(.93, .85, 1), n=10, run=(.88, .72, 1)), 'b3': dict(c=R, sp=(1, .88, .8), n=10, run=(1, .80, .66)),
     'c1': dict(c=(1, .55, .05), sp=(1, .9, .6), n=26, aura=.95, hole=1.64, bolt=(1, .85, .3)), 'c2': dict(c=(.10, .80, 1), sp=(.85, .97, 1), n=20, aura=.95, hole=1.64, bolt=(.55, .95, 1)), 'c3': dict(c=R, sp=(1, .9, .82), n=18),
     'rose': dict(c=(.62, .36, 1), sp=(.95, .88, 1), n=34, big=1), 'emerald': dict(c=(1, .60, .06), sp=(1, .92, .55), n=22, aura=.85, hole=1.80), 'star': dict(c=(1, .62, .08), sp=(1, .95, .7), n=22, aura=.85, hole=1.74)}


def star(L, x, y, r, col, a):
    if a < .02: return
    Q = int(r * 1.3) + 3; x0, x1, y0, y1 = max(0, int(x) - Q), min(S, int(x) + Q + 1), max(0, int(y) - Q), min(S, int(y) + Q + 1)
    if x1 <= x0 or y1 <= y0: return
    a_, b_ = np.abs(X[y0:y1, x0:x1] - x), np.abs(Y[y0:y1, x0:x1] - y)
    f = np.exp(-b_ / 1.0 - a_ / (r * .33)) + np.exp(-a_ / 1.0 - b_ / (r * .33)) + .9 * np.exp(-(a_ ** 2 + b_ ** 2) / (r * .17) ** 2)
    L[y0:y1, x0:x1] += (np.clip(f, 0, 1.4) * a)[..., None] * (np.array(col) * .45 + .55)


def run(k, src, dst, frames=range(N)):
    c = C[k]; os.makedirs(f'{dst}/{k}', exist_ok=True); rng = np.random.default_rng(sum(map(ord, k))); col = np.array(c['c'], np.float32); sp = c['sp']
    pts = []
    for _ in range(c['n']):     # sparks lie near the frame, on the inside, and float up
        s = rng.integers(0, 4); u = rng.uniform(-1.4, 1.4); d = 1.64 - abs(rng.normal(0, .22)); x, y = ((u, d), (u, -d), (d, u), (-d, u))[s]
        pts.append((x, y, rng.uniform(.08, .35), rng.random(), rng.uniform(9, 24) * (1.25 if c.get('big') else 1)))
    ins = np.maximum(np.abs(xx), np.abs(yy)); ang = np.arctan2(yy, xx) / (2 * math.pi); gl = None
    for i in frames:
        t = i / N; T2 = 2 * math.pi * t; q = np.asarray(Image.open(f'{src}/{k}/{i:03d}.png').convert('RGBA')).astype(np.float32) / 255; a = q[..., 3]; rgb = q[..., :3]
        # colour: deeper shadows, richer tone
        l = rgb @ np.array([.3, .59, .11], np.float32); rgb = l[..., None] + (rgb - l[..., None]) * 1.10; rgb = np.clip(rgb, 0, 1) * .94; rgb = rgb * .35 + (rgb * rgb * (3 - 2 * rgb)) * .65
        edge = ni.gaussian_filter(1 - a, 1.3); rgb = rgb * (1 - .25 * np.clip(edge * 2, 0, 1))[..., None]
        L = np.zeros((S, S, 3), np.float32); BK = np.zeros((S, S, 3), np.float32); p = .8 + .2 * math.sin(T2)
        near = ni.gaussian_filter(a, 4); far = ni.gaussian_filter(a, 13)
        BK += (np.clip(near * 1.1, 0, 1) * .26 * p + np.clip(far, 0, 1) ** 1.3 * .28 * p)[..., None] * col
        if c.get('aura'):
            h = c['hole']; d = np.clip(h - ins, 0, 9)
            # smoke of light on the inside (noise that moves whole tiles, so the loop has no seam), and thin threads in it
            n = .6 * samp(0, xx * .13 + t, yy * .13 - t) + .4 * samp(1, xx * .13 - t, yy * .13 + t); f1 = samp(1, xx * .10 + t, yy * .10 + t)
            w = np.clip(.10 + .50 * (n - .25), .05, .42); g = np.exp(-(d / w) ** 1.25) * (ins < h + .1)
            BK += (g * 1.25 * c['aura'] * (.78 + .22 * math.sin(T2 + 1)))[..., None] * col
            wisp = (np.exp(-np.abs(f1 - .5) / .010) + .45 * np.exp(-np.abs(f1 - .5) / .04)) * np.exp(-(d / .26) ** 2) * (ins < h) * np.clip((n - .44) * 7, 0, 1)
            BK += (wisp * 1.1)[..., None] * np.array(c.get('bolt', (1, .9, .5)))
        L += ni.gaussian_filter(np.clip(rgb - .86, 0, 1) * a[..., None] * 2, (5, 5, 0)) * .22
        # a band of light that crosses all the metal
        s = (xx + yy * .45); pos = -4.2 + 8.4 * ((t * 1.0) % 1); L += (np.exp(-((s - pos) / .22) ** 2) * a * .30)[..., None] * (col * .4 + .6)
        if c.get('run'):        # two lights that run up both sides and meet at the crown
            z = -2.0 + 4.6 * ((t * 2) % 1); m = np.exp(-((yy - z) / .32) ** 2 * np.where(yy > z, 9, 1)) * (np.abs(np.abs(xx) - HB - .08) < .22)
            z2 = z - 2.0; m2 = np.exp(-((2.0 - np.abs(xx) - (z2 * 3)) / .4) ** 2) * (np.abs(yy - HB - .08) < .25)
            for mm in (m, m2): L += (mm * a * .9)[..., None] * np.array(c['run']); BK += (ni.gaussian_filter(mm * a, 6) * 1.1)[..., None] * col
        else:                   # two comets of light that run round the whole frame
            per = np.where(np.abs(xx) >= np.abs(yy), np.where(xx > 0, .125 + .125 * yy / np.maximum(np.abs(xx), 1e-3), .625 - .125 * yy / np.maximum(np.abs(xx), 1e-3)), np.where(yy > 0, .375 - .125 * xx / np.maximum(np.abs(yy), 1e-3), .875 + .125 * xx / np.maximum(np.abs(yy), 1e-3)))
            z = (t - per * 1.0) % .5; mm = np.exp(-z / .055) * np.clip(z / .02, 0, 1) * (ins > 1.55) * (ins < 2.25)
            L += (mm * a * .80)[..., None] * (col * .35 + .65); BK += (ni.gaussian_filter(mm * a, 7) * 1.5)[..., None] * col
        # flare of the crown / stone once in every round
        e = max(0, 1 - abs(((t - .55 + .5) % 1) - .5) / .16); fl = np.exp(-(xx / .95) ** 2 - ((yy - HB - .1) / .34) ** 2) * e; L += (fl * a * .55)[..., None] * (col * .5 + .5); BK += (fl * .55)[..., None] * col
        star(L, px(0), py(HB + .12), 62, sp, e * .95)
        e2 = max(0, 1 - abs(((t - .08 + .5) % 1) - .5) / .13); star(L, px(.26 if k[0] != 'b' else -HB + .62), py(-HB + .34 if k[0] in 'a' or k in ('rose', 'emerald', 'star') else HB + .30 if k[0] == 'c' else HB - .12), 46, sp, e2 * .9)
        for x, y, v, ph, r in pts:
            z = (t + ph) % 1; star(L, px(x), py(y + v * z), r, sp, math.sin(math.pi * z) ** 2 * (.55 + .45 * math.sin(T2 * 3 + ph * 9)))
        for j, (x, y) in enumerate(((HB, HB), (-HB, HB), (HB, -HB), (-HB, -HB), (HB, .1), (-HB, .1))):
            z = (t + j * .382) % 1; star(L, px(x + .05), py(y + .08), 34, sp, max(0, 1 - abs(z - .5) / .13) * .9)
        BK = 1 - np.exp(-BK); L = np.clip(L, 0, 1.3); pr = BK * (1 - a[..., None]) + rgb * a[..., None]; A = 1 - (1 - a) * (1 - np.clip(BK.max(-1), 0, 1))
        pr = pr + L * (1 - .35 * np.clip(pr, 0, 1)); A = 1 - (1 - A) * (1 - np.clip(L.max(-1), 0, 1)); pr = np.clip(pr, 0, 1); A = np.maximum(A, pr.max(-1))
        # nothing may be cut hard at the border of the picture
        b = np.clip(np.minimum.reduce([X, Y, S - 1 - X, S - 1 - Y]) / 10, 0, 1); A = np.where(a > .5, A, A * b)
        o = np.concatenate([pr / np.maximum(np.maximum(A, pr.max(-1) * (A > 0)), 1e-4)[..., None], A[..., None]], -1)
        Image.fromarray((np.clip(o, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(f'{dst}/{k}/{i:03d}.png', compress_level=1)


if __name__ == '__main__':
    fr = [int(v) for v in os.environ['FR'].split(',')] if os.environ.get('FR') else range(N)
    for k in sys.argv[3:]: run(k, sys.argv[1], sys.argv[2], fr)

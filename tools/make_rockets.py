"""Draws our own 5 treasure rockets (white/blue, green, red, purple, gold) and makes a moving SVGA for each
(hover, engine flames flicker, sparkles). Output: assets/rocket_*.png and assets/svga/rocket_*.svga"""
import io, json, math, os, random, zipfile
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = os.path.join(ROOT, 'assets'); S = 4; W = H = 300
COLS = {'blue': ((205, 230, 255), (70, 140, 230)), 'green': ((215, 240, 215), (40, 170, 80)),
        'red': ((255, 215, 205), (205, 40, 40)), 'purple': ((235, 215, 255), (140, 70, 210)),
        'gold': ((255, 240, 190), (222, 160, 40))}

def grad(size, top, bot):
    w, h = size; a = np.zeros((h, w, 4), np.uint8)
    t = np.linspace(0, 1, h)[:, None]
    for k in range(3): a[..., k] = (top[k] * (1 - t) + bot[k] * t)
    a[..., 3] = 255
    return Image.fromarray(a)

def rocket(light, dark):
    w, h = W * S, H * S; im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); cx = w // 2
    def paste_shape(draw_fn, top, bot):
        m = Image.new('L', (w, h), 0); draw_fn(ImageDraw.Draw(m))
        im.paste(grad((w, h), top, bot), (0, 0), m)
    dk = tuple(int(c * 0.6) for c in dark)
    # fins
    paste_shape(lambda d: d.polygon([(cx-60*S, 170*S), (cx-105*S, 235*S), (cx-70*S, 232*S), (cx-35*S, 205*S)], fill=255), dark, dk)
    paste_shape(lambda d: d.polygon([(cx+60*S, 170*S), (cx+105*S, 235*S), (cx+70*S, 232*S), (cx+35*S, 205*S)], fill=255), dark, dk)
    # body
    paste_shape(lambda d: d.polygon([(cx, 20*S), (cx+28*S, 60*S), (cx+58*S, 130*S), (cx+62*S, 215*S), (cx+40*S, 236*S),
                (cx-40*S, 236*S), (cx-62*S, 215*S), (cx-58*S, 130*S), (cx-28*S, 60*S)], fill=255), light, tuple(int(c*0.55+dark[i]*0.2) for i, c in enumerate(light)))
    # nose cone
    paste_shape(lambda d: d.polygon([(cx, 20*S), (cx+28*S, 60*S), (cx+40*S, 90*S), (cx-40*S, 90*S), (cx-28*S, 60*S)], fill=255), dark, dk)
    # band
    d = ImageDraw.Draw(im); d.rectangle((cx-60*S, 182*S, cx+60*S, 194*S), fill=dark + (255,))
    # window
    d.ellipse((cx-30*S, 100*S, cx+30*S, 160*S), fill=(255, 255, 255, 255))
    d.ellipse((cx-25*S, 105*S, cx+25*S, 155*S), fill=(20, 40, 100, 255))
    d.ellipse((cx-17*S, 111*S, cx-3*S, 125*S), fill=(150, 200, 255, 220))
    # nozzle
    d.polygon([(cx-30*S, 236*S), (cx+30*S, 236*S), (cx+22*S, 252*S), (cx-22*S, 252*S)], fill=tuple(int(c*0.5) for c in dark) + (255,))
    return im.resize((W, H), Image.LANCZOS)

def flame(k):
    s = 120; im = Image.new('RGBA', (80, s), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    L = [70, 95, 110, 85][k]
    d.polygon([(10, 0), (70, 0), (40, L)], fill=(255, 140, 20, 230))
    d.polygon([(25, 0), (55, 0), (40, L*0.62)], fill=(255, 230, 120, 255))
    return im.filter(ImageFilter.GaussianBlur(2))

def png(i):
    b = io.BytesIO(); i.save(b, 'PNG'); return b.getvalue()

def mat(sx, sy, cx, cy, w, h, rot=0):
    c, s = math.cos(rot), math.sin(rot)
    a, b, cc, d = sx*c, sx*s, -sy*s, sy*c
    return dict(a=round(a, 4), b=round(b, 4), c=round(cc, 4), d=round(d, 4), tx=round(cx-(a*w/2+cc*h/2), 2), ty=round(cy-(b*w/2+d*h/2), 2))

def fr(a, m, w, h): return dict(alpha=a, layout=dict(x=0, y=0, width=w, height=h), transform=m)

def star():
    im = Image.new('RGBA', (40, 40), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.polygon([(20, 1), (25, 15), (39, 20), (25, 25), (20, 39), (15, 25), (1, 20), (15, 15)], fill=(255, 250, 215, 255))
    return im.filter(ImageFilter.GaussianBlur(0.6))

for name, (light, dark) in COLS.items():
    r = rocket(light, dark); r.save(os.path.join(A, f'rocket_{name}.png'))
    N, W2, H2 = 60, 360, 420
    imgs = {'rocket': r, 'star': star()}
    for k in range(4): imgs[f'fl{k}'] = flame(k)
    sp = []
    def bob(i): return -9 * math.sin(i / N * 2 * math.pi)
    sp.append(dict(imageKey='rocket', frames=[fr(1, mat(1, 1, W2/2, 160 + bob(i), W, H, 0.03*math.sin(i/N*4*math.pi)), W, H) for i in range(N)]))
    for k in range(4):
        sp.append(dict(imageKey=f'fl{k}', frames=[fr(1 if (i // 2) % 4 == k else 0, mat(1, 1, W2/2, 160 - 150 + 252 + 56 + bob(i), 80, 120), 80, 120) for i in range(N)]))
    rnd = random.Random(name)
    for s in range(10):
        x0 = rnd.uniform(40, 320); y0 = rnd.uniform(40, 340); ph = rnd.random()
        frames = []
        for i in range(N):
            v = (i / N + ph) % 1; a = math.sin(v * math.pi) ** 2
            frames.append(fr(round(a, 3), mat(0.3+0.5*a, 0.3+0.5*a, x0, y0, 40, 40, v*2), 40, 40))
        sp.append(dict(imageKey='star', frames=frames))
    spec = dict(ver='1.1.0', movie=dict(viewBox=dict(width=W2, height=H2), fps=30, frames=N), images={k: k for k in imgs}, sprites=sp)
    with zipfile.ZipFile(os.path.join(A, 'svga', f'rocket_{name}.svga'), 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('movie.spec', json.dumps(spec, separators=(',', ':')))
        for k, i in imgs.items(): z.writestr(k + '.png', png(i))
print('ok')

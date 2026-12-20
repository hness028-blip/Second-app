"""Turns each gift picture into a real moving SVGA 1.5 file (assets/svga/gift_*.svga).
Layers: turning rays, breathing glow, the gift swinging in 3D (never flips),
a shine sweeping across it, and twinkling sparkles. Usage: python3 tools/gift_to_svga.py"""
import io, json, math, os, random, sys, zipfile
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = os.path.join(ROOT, 'assets'); OUT = os.path.join(A, 'svga')
W = H = 400; FPS = 30; N = 72; GS = 230  # gift drawn size
os.makedirs(OUT, exist_ok=True)

def png(img):
    b = io.BytesIO(); img.quantize(256, method=Image.Quantize.FASTOCTREE).save(b, 'PNG'); return b.getvalue()

def tint(img):
    a = np.asarray(img.convert('RGBA')).astype(float)
    m = a[..., 3] > 128
    c = a[m][:, :3].mean(0) if m.any() else np.array([255, 200, 80])
    mx = c.max() or 1
    c = np.clip(c / mx * 255 * 1.0, 60, 255)
    return tuple(int(v) for v in c)

def rays(col):
    im = Image.new('RGBA', (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for k in range(12):
        t = k * math.pi / 6; w = 0.09
        pts = [(W/2, W/2), (W/2 + 200*math.cos(t-w), W/2 + 200*math.sin(t-w)), (W/2 + 200*math.cos(t+w), W/2 + 200*math.sin(t+w))]
        d.polygon(pts, fill=col + (110,))
    im = im.filter(ImageFilter.GaussianBlur(6))
    yy, xx = np.mgrid[0:W, 0:W]; r = np.hypot(xx-W/2, yy-W/2) / (W/2)
    arr = np.asarray(im).copy(); arr[..., 3] = (arr[..., 3] * np.clip(1-r, 0, 1)).astype(np.uint8)
    return Image.fromarray(arr)

def glow(col):
    s = 300; yy, xx = np.mgrid[0:s, 0:s]; r = np.hypot(xx-s/2, yy-s/2) / (s/2)
    arr = np.zeros((s, s, 4), np.uint8); arr[..., :3] = col
    arr[..., 3] = (np.clip(1-r, 0, 1) ** 1.8 * 200).astype(np.uint8)
    return Image.fromarray(arr)

def star():
    s = 48; im = Image.new('RGBA', (s, s), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    c = s/2
    d.polygon([(c, 2), (c+5, c-5), (s-2, c), (c+5, c+5), (c, s-2), (c-5, c+5), (2, c), (c-5, c-5)], fill=(255, 250, 220, 255))
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    d = ImageDraw.Draw(im); d.ellipse((c-4, c-4, c+4, c+4), fill=(255, 255, 255, 255))
    return im

def shines(gift, n=10):
    a = np.asarray(gift)[..., 3].astype(float) / 255
    s = gift.size[0]; yy, xx = np.mgrid[0:s, 0:s]
    out = []
    for k in range(n):
        p = -0.4 + 1.8 * k / (n - 1)  # band centre in 0..1 along the diagonal
        dist = np.abs((xx + yy) / (2 * s) - p)
        band = np.clip(1 - dist / 0.08, 0, 1) ** 1.5
        arr = np.zeros((s, s, 4), np.uint8); arr[..., :3] = 255
        arr[..., 3] = (band * a * 170).astype(np.uint8)
        out.append(Image.fromarray(arr))
    return out

def mat(sx, sy, rot, cx, cy, w, h, shear=0.0):
    cr, sr = math.cos(rot), math.sin(rot)
    a, b = sx*cr, sx*sr
    c, d = -sy*sr + shear*sx*cr, sy*cr + shear*sx*sr
    tx = cx - (a*w/2 + c*h/2); ty = cy - (b*w/2 + d*h/2)
    return dict(a=round(a, 4), b=round(b, 4), c=round(c, 4), d=round(d, 4), tx=round(tx, 2), ty=round(ty, 2))

def fr(alpha, m, w, h):
    return dict(alpha=round(max(0.0, min(1.0, alpha)), 3), layout=dict(x=0, y=0, width=w, height=h), transform=m)

def make(name, path):
    g = Image.open(path)
    g.seek(0); g = g.convert('RGBA')
    arr = np.asarray(g).copy(); arr[..., 3][arr[..., 3] < 60] = 0  # drop faint specks
    g = Image.fromarray(arr)
    bb = g.getbbox() or (0, 0, g.width, g.height); g = g.crop(bb)
    side = max(g.size); sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    sq.paste(g, ((side-g.width)//2, (side-g.height)//2)); g = sq.resize((256, 256), Image.LANCZOS)
    col = tint(g)
    imgs = {'rays': rays(col), 'glow': glow(col), 'gift': g, 'star': star()}
    sh = shines(g)
    for k, im in enumerate(sh): imgs[f'shine{k}'] = im
    sprites = []
    cx, cy = W/2, H/2
    # rays
    sprites.append(dict(imageKey='rays', frames=[fr(0.55 + 0.25*math.sin(i/N*4*math.pi), mat(1, 1, i/N*math.pi/3, cx, cy, W, W), W, W) for i in range(N)]))
    sprites.append(dict(imageKey='glow', frames=[fr(0.8, mat(1+0.12*math.sin(i/N*4*math.pi), 1+0.12*math.sin(i/N*4*math.pi), 0, cx, cy, 300, 300), 300, 300) for i in range(N)]))
    def gm(i):
        t = i / N * 2 * math.pi
        swing = 0.5 * math.sin(t)          # 3D turn, about +-29 degrees, never flips
        sx = math.cos(swing) * GS / 256
        sq = 1 + 0.05 * math.sin(2*t + 1)  # breathing squash
        sy = GS / 256 * sq
        sx = sx / sq ** 0.5
        bob = -10 * math.sin(2*t)
        return mat(sx, sy, 0.05*math.sin(t+0.6), cx, cy + bob, 256, 256, shear=0.12*math.sin(swing))
    sprites.append(dict(imageKey='gift', frames=[fr(1, gm(i), 256, 256) for i in range(N)]))
    half = N // 2
    for k in range(len(sh)):
        frames = []
        for i in range(N):
            j = i % half
            on = (j * len(sh)) // 18 == k if j < 18 else False
            frames.append(fr(1 if on else 0, gm(i), 256, 256))
        sprites.append(dict(imageKey=f'shine{k}', frames=frames))
    rnd = random.Random(name)
    for s in range(14):
        ang = rnd.random()*2*math.pi; rad = rnd.uniform(95, 175); ph = rnd.random(); spd = rnd.choice([1, 2])
        frames = []
        for i in range(N):
            v = (i / N * spd + ph) % 1
            al = math.sin(v * math.pi) ** 2
            sc = 0.2 + 0.45 * al
            x = cx + rad*math.cos(ang + i/N*0.6); y = cy + rad*math.sin(ang + i/N*0.6) - 20*v
            frames.append(fr(al, mat(sc, sc, v*1.5, x, y, 48, 48), 48, 48))
        sprites.append(dict(imageKey='star', frames=frames))
    spec = dict(ver='1.1.0', movie=dict(viewBox=dict(width=W, height=H), fps=FPS, frames=N),
                images={k: k for k in imgs}, sprites=sprites)
    with zipfile.ZipFile(os.path.join(OUT, name + '.svga'), 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('movie.spec', json.dumps(spec, separators=(',', ':')))
        for k, im in imgs.items(): z.writestr(k + '.png', png(im))

if __name__ == '__main__':
    done = 0
    for f in sorted(os.listdir(A)):
        if f.startswith('gift_') and (f.endswith('.png') or f.endswith('.gif')):
            make(os.path.splitext(f)[0], os.path.join(A, f)); done += 1
    print('made', done)

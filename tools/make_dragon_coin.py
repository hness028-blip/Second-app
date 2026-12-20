# Original dragon coin (our own design, nothing copied): embossed serpent dragon with wings on a
# minted gold/bronze coin, then 30 animation frames: the coin turns a little and a light sweeps over it.
import math, sys, os, zipfile, io
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 720
cx = cy = S / 2
R = S * 0.46
y, x = np.mgrid[0:S, 0:S].astype(np.float32)
dx, dy = (x - cx) / R, (y - cy) / R
r = np.sqrt(dx * dx + dy * dy)
ang = np.arctan2(dy, dx)

def P(px, py):
    return (cx + px * R, cy + py * R)

# ---- height map
h = np.zeros((S, S), np.float32)
edge = (r > 0.94) & (r <= 1.0)
h[edge] = (0.5 + 0.3 * (0.5 + 0.5 * np.cos(ang * 140)))[edge]   # reeded edge
rim = (r > 0.80) & (r <= 0.94)
h[rim] = 1.0 - ((r[rim] - 0.87) / 0.07) ** 2 * 0.4
field = r <= 0.80
h[field] = 0.22
# inner rings of tiny dots + a thin line ring (engraved look)
dots = (np.abs(r - 0.755) < 0.018) & (np.cos(ang * 72) > 0.3)
h[dots] = 0.55
ring = np.abs(r - 0.70) < 0.006
h[ring] = 0.45

# ---- dragon emblem (drawn as our own shapes)
em = Image.new('L', (S, S), 0)
d = ImageDraw.Draw(em)
# serpent body: an S-curve of overlapping circles getting thinner to the tail
pts = []
for i in range(260):
    t = i / 259.0
    yy = -0.42 + t * 0.90
    xx = 0.26 * math.sin(t * math.pi * 2.1 + 0.4) * (1 - 0.25 * t)
    w = 0.115 * (1 - 0.78 * t) + 0.02
    pts.append((xx, yy, w))
for xx, yy, w in pts:
    a, b = P(xx, yy)
    d.ellipse([a - w * R, b - w * R, a + w * R, b + w * R], fill=255)
# head (towards the top right) with jaw and horns
hx, hy = pts[0][0] + 0.10, pts[0][1] - 0.05
d.polygon([P(hx - 0.10, hy + 0.06), P(hx + 0.18, hy - 0.02), P(hx + 0.20, hy + 0.05), P(hx + 0.02, hy + 0.12)], fill=255)
d.polygon([P(hx - 0.02, hy - 0.02), P(hx + 0.06, hy - 0.16), P(hx + 0.04, hy - 0.01)], fill=255)
d.polygon([P(hx - 0.08, hy), P(hx - 0.06, hy - 0.17), P(hx - 0.02, hy - 0.01)], fill=255)
# wings: fan of feathers on both sides
for side in (-1, 1):
    bx, by = 0.02 * side, -0.12
    for k in range(5):
        a0 = math.radians(200 + k * 14) if side < 0 else math.radians(-20 - k * 14)
        L = 0.50 - k * 0.05
        tip = (bx + L * math.cos(a0), by + L * math.sin(a0) * 0.85)
        d.polygon([P(bx, by), P(*tip), P(bx + 0.06 * side, by + 0.10 + k * 0.03)], fill=255)
# claws
for fx, fy in ((-0.20, 0.05), (0.22, 0.20)):
    for k in range(3):
        d.line([P(fx, fy), P(fx + 0.05 * (k - 1), fy + 0.09)], fill=255, width=int(R * 0.025))
emh = np.asarray(em.filter(ImageFilter.GaussianBlur(S * 0.005)), np.float32) / 255
# scales: small engraved dots on the body
sc = Image.new('L', (S, S), 0)
sd = ImageDraw.Draw(sc)
for i, (xx, yy, w) in enumerate(pts[::6]):
    a, b = P(xx, yy)
    rr = w * R * 0.35
    sd.ellipse([a - rr, b - rr, a + rr, b + rr], outline=255, width=2)
sch = np.asarray(sc.filter(ImageFilter.GaussianBlur(1)), np.float32) / 255
h = np.where(field, h + emh * 0.55 - sch * 0.10 * emh, h)
h = np.asarray(Image.fromarray(np.clip(h * 180, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.4)), np.float32) / 180

gy, gx = np.gradient(h * S * 0.03)
nz = np.ones_like(h)
n = np.sqrt(gx * gx + gy * gy + 1)
nx, ny, nz = -gx / n, -gy / n, nz / n
alpha = np.clip((1.0 - r) * R / 1.5 + 0.5, 0, 1)

dark = np.array([96, 50, 14], np.float32)
mid = np.array([214, 140, 40], np.float32)
light = np.array([255, 222, 130], np.float32)

def render(lx, ly, sweep):
    L = np.array([lx, ly, 0.7]); L /= np.linalg.norm(L)
    diff = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
    H = L + np.array([0, 0, 1.0]); H /= np.linalg.norm(H)
    spec = np.clip(nx * H[0] + ny * H[1] + nz * H[2], 0, 1) ** 36
    t = diff[..., None]
    col = np.where(t < 0.6, dark + (mid - dark) * (t / 0.6), mid + (light - mid) * ((t - 0.6) / 0.4))
    col = col + spec[..., None] * np.array([255, 245, 210])
    # moving shine band across the face
    band = np.exp(-((dx + dy) * 0.7 - sweep) ** 2 / 0.02)[..., None]
    col = col + band * 90
    col = np.clip(col, 0, 255)
    img = Image.fromarray(np.dstack([col, alpha * 255]).astype(np.uint8), 'RGBA')
    return img

frames = []
N = 30
for i in range(N):
    t = i / N
    a = t * 2 * math.pi
    fr = render(-0.5 + 0.35 * math.cos(a), -0.6 + 0.25 * math.sin(a), -1.6 + 3.2 * t)
    # slight 3D turn: squeeze the width a little and back
    sx = 1 - 0.10 * (0.5 - 0.5 * math.cos(a))
    w2 = int(S * sx)
    fr = fr.resize((w2, S), Image.LANCZOS)
    canvas = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    canvas.alpha_composite(fr, ((S - w2) // 2, 0))
    frames.append(canvas.resize((256, 256), Image.LANCZOS))

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
frames[0].resize((96, 96), Image.LANCZOS).save(os.path.join(out, 'coin.png'))
frames[0].resize((220, 220), Image.LANCZOS).save(os.path.join(out, 'coin_big.png'))
with zipfile.ZipFile(os.path.join(out, 'coin_anim.zip'), 'w', zipfile.ZIP_STORED) as z:
    for i, f in enumerate(frames):
        b = io.BytesIO(); f.save(b, 'PNG'); z.writestr('coin_%02d.png' % i, b.getvalue())
# a preview strip for checking
strip = Image.new('RGBA', (256 * 4, 256), (30, 30, 40, 255))
for k, i in enumerate((0, 8, 15, 23)):
    strip.alpha_composite(frames[i], (256 * k, 0))
strip.save(os.path.join(out, 'preview.png'))

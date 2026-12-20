# Draws a realistic 3D gold coin (crown + star emblem, reeded rim, metal light). No fish.
import numpy as np, math, sys
from PIL import Image, ImageDraw, ImageFilter

S = 880  # draw big, shrink at the end for smooth edges
y, x = np.mgrid[0:S, 0:S].astype(np.float32)
cx = cy = S / 2
R = S * 0.46
dx, dy = (x - cx) / R, (y - cy) / R
r = np.sqrt(dx * dx + dy * dy)

# height map: outer rim (raised), reeded edge, inner field (lower), emblem (raised)
h = np.zeros((S, S), np.float32)
rim_in = 0.80
ang = np.arctan2(dy, dx)
reed = 0.5 + 0.5 * np.cos(ang * 120)
edge = (r > 0.93) & (r <= 1.0)
h[edge] = 0.55 + 0.25 * reed[edge]
rim = (r > rim_in) & (r <= 0.93)
h[rim] = 1.0 - ((r[rim] - 0.865) / 0.065) ** 2 * 0.35
field = r <= rim_in
h[field] = 0.25 + 0.05 * (1 - r[field])
# beaded ring inside the rim
beads = (np.abs(r - 0.755) < 0.022) & (np.cos(ang * 48) > 0.2)
h[beads] = 0.65

# emblem: crown + star drawn as a mask, then blurred into a soft raised height
em = Image.new('L', (S, S), 0)
d = ImageDraw.Draw(em)
def P(px, py):  # coin-space (-1..1) to pixels
    return (cx + px * R, cy + py * R)
# crown
base_y, top_y = 0.18, -0.38
pts = [P(-0.46, base_y), P(-0.52, top_y + 0.05), P(-0.26, -0.08), P(0.0, top_y - 0.06),
       P(0.26, -0.08), P(0.52, top_y + 0.05), P(0.46, base_y)]
d.polygon(pts, fill=255)
d.rounded_rectangle([*P(-0.5, 0.20), *P(0.5, 0.34)], radius=int(R * 0.04), fill=255)
for px, py in [(-0.52, top_y + 0.02), (0.0, top_y - 0.1), (0.52, top_y + 0.02)]:
    a, b = P(px, py); rr = R * 0.07
    d.ellipse([a - rr, b - rr, a + rr, b + rr], fill=255)
# star under the crown
def star(px, py, ro, ri):
    out = []
    for i in range(10):
        rr = ro if i % 2 == 0 else ri
        t = -math.pi / 2 + i * math.pi / 5
        out.append(P(px + rr * math.cos(t), py + rr * math.sin(t)))
    return out
d.polygon(star(0, 0.54, 0.15, 0.065), fill=255)
emh = np.asarray(em.filter(ImageFilter.GaussianBlur(S * 0.006)), np.float32) / 255
# carved gems on the crown band (small dips)
gem = Image.new('L', (S, S), 0); g = ImageDraw.Draw(gem)
for px in (-0.3, 0.0, 0.3):
    a, b = P(px, 0.27); rr = R * 0.045
    g.ellipse([a - rr, b - rr, a + rr, b + rr], fill=255)
gemh = np.asarray(gem.filter(ImageFilter.GaussianBlur(S * 0.004)), np.float32) / 255
h = np.where(field, h + emh * 0.5 - gemh * 0.25, h)
h = np.asarray(Image.fromarray((np.clip(h, 0, 1.5) * 160).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 160

# normals from the height map -> lighting
gy, gx = np.gradient(h * S * 0.035)
nx, ny, nz = -gx, -gy, np.ones_like(h)
n = np.sqrt(nx * nx + ny * ny + nz * nz); nx, ny, nz = nx / n, ny / n, nz / n
L = np.array([-0.45, -0.6, 0.66]); L = L / np.linalg.norm(L)
diff = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
Hv = L + np.array([0, 0, 1.0]); Hv = Hv / np.linalg.norm(Hv)
spec = np.clip(nx * Hv[0] + ny * Hv[1] + nz * Hv[2], 0, 1) ** 40

dark = np.array([120, 66, 8], np.float32)
mid = np.array([226, 160, 30], np.float32)
light = np.array([255, 226, 120], np.float32)
t = diff[..., None]
col = np.where(t < 0.6, dark + (mid - dark) * (t / 0.6), mid + (light - mid) * ((t - 0.6) / 0.4))
# soft environment gradient across the face
col *= (0.9 + 0.18 * (-dy[..., None] * 0.5 + 0.5))
col += spec[..., None] * np.array([255, 250, 225])
col = np.clip(col, 0, 255)

alpha = np.clip((1.0 - r) * R / 1.5 + 0.5, 0, 1)
img = np.dstack([col, alpha * 255]).astype(np.uint8)
coin = Image.fromarray(img, 'RGBA')

# drop shadow + a little sparkle glint
out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
sh = Image.new('L', (S, S), 0)
ImageDraw.Draw(sh).ellipse([cx - R + S * 0.015, cy - R + S * 0.03, cx + R + S * 0.015, cy + R + S * 0.03], fill=110)
sh = sh.filter(ImageFilter.GaussianBlur(S * 0.02))
out.paste(Image.new('RGBA', (S, S), (60, 30, 0, 255)), (0, 0), sh)
out.alpha_composite(coin)
gl = Image.new('L', (S, S), 0); gd = ImageDraw.Draw(gl)
gx0, gy0 = cx - R * 0.62, cy - R * 0.62
for w, l in ((S * 0.012, S * 0.11), (S * 0.008, S * 0.07)):
    pass
gd.polygon([(gx0, gy0 - S * 0.09), (gx0 + S * 0.012, gy0), (gx0, gy0 + S * 0.09), (gx0 - S * 0.012, gy0)], fill=255)
gd.polygon([(gx0 - S * 0.09, gy0), (gx0, gy0 + S * 0.012), (gx0 + S * 0.09, gy0), (gx0, gy0 - S * 0.012)], fill=255)
gl = gl.filter(ImageFilter.GaussianBlur(2))
out.paste(Image.new('RGBA', (S, S), (255, 255, 240, 255)), (0, 0), gl)

for name, size in (('coin', 96), ('coin_big', 220)):
    out.resize((size, size), Image.LANCZOS).save(sys.argv[1] + f'/{name}.png')
out.resize((440, 440), Image.LANCZOS).save(sys.argv[1] + '/coin_preview.png')

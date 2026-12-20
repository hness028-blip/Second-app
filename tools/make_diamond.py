# Draws a clean brilliant-cut diamond with real facet shading on a clear background.
import math, sys
from PIL import Image, ImageDraw, ImageFilter
S = 880
img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
cx = S / 2
top, girdle, tip = S * 0.22, S * 0.40, S * 0.86
tw, gw = S * 0.25, S * 0.42  # table half width, girdle half width
def c(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)
pale, mid, deep, ice = (225, 245, 255), (90, 170, 255), (20, 70, 200), (160, 220, 255)
# crown facets (top part)
n = 6
gx = [cx - gw + 2 * gw * i / n for i in range(n + 1)]
tx = [cx - tw + 2 * tw * i / (n - 2) for i in range(n - 1)]
crown = [(gx[0], girdle), (tx[0], top), (gx[1], girdle), (tx[1], top), (gx[2], girdle), (tx[2], top),
         (gx[3], girdle), (tx[3], top), (gx[4], girdle), (tx[4], top), (gx[5], girdle)]
shades = [0.15, 0.55, 0.3, 0.8, 0.45, 0.95, 0.35, 0.7, 0.2]
for i in range(len(crown) - 2):
    t = shades[i % len(shades)]
    d.polygon([crown[i], crown[i + 1], crown[i + 2]], fill=c(deep, pale, t))
d.polygon([crown[-1], crown[-2], (gx[6], girdle)], fill=c(deep, pale, 0.3))
d.polygon([(gx[0], girdle), (tx[0], top), (tx[0] - 1, top)], fill=c(deep, pale, 0.6))
# table (flat top)
d.polygon([(tx[0], top), (tx[-1], top), (tx[-1] - S * 0.03, top + S * 0.02), (tx[0] + S * 0.03, top + S * 0.02)], fill=(235, 250, 255, 255))
# pavilion (bottom) facets to the tip
pav = [0.25, 0.6, 0.1, 0.85, 0.35, 0.7]
for i in range(n):
    d.polygon([(gx[i], girdle), (gx[i + 1], girdle), (cx, tip)], fill=c(deep, ice, pav[i]))
    mx = (gx[i] + gx[i + 1]) / 2
    d.polygon([(mx, girdle), (gx[i + 1], girdle), (cx + (mx - cx) * 0.25, tip - S * 0.12)], fill=c(deep, pale, pav[(i + 3) % n] * 0.8))
# girdle band
d.rectangle([gx[0], girdle - 3, gx[-1], girdle + 3], fill=(240, 252, 255, 255))
# edges: thin bright lines over every facet
lines = Image.new('RGBA', (S, S), (0, 0, 0, 0)); L = ImageDraw.Draw(lines)
for i in range(len(crown) - 1): L.line([crown[i], crown[i + 1]], fill=(255, 255, 255, 170), width=3)
for x in gx: L.line([(x, girdle), (cx, tip)], fill=(255, 255, 255, 120), width=2)
img.alpha_composite(lines)
# soft glow behind + sparkles
glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
mask = img.split()[3].filter(ImageFilter.GaussianBlur(S * 0.04))
glow.paste((80, 170, 255, 255), (0, 0), mask.point(lambda v: v * 0.55))
out = Image.alpha_composite(glow, img)
sp = Image.new('L', (S, S), 0); G = ImageDraw.Draw(sp)
for (x, y, r) in ((cx - tw * 0.6, top + S * 0.04, S * 0.09), (cx + gw * 0.7, girdle - S * 0.04, S * 0.06), (cx + S * 0.05, tip - S * 0.25, S * 0.05)):
    G.polygon([(x, y - r), (x + r * 0.13, y), (x, y + r), (x - r * 0.13, y)], fill=255)
    G.polygon([(x - r, y), (x, y + r * 0.13), (x + r, y), (x, y - r * 0.13)], fill=255)
out.paste((255, 255, 255, 255), (0, 0), sp.filter(ImageFilter.GaussianBlur(1.5)))
out.resize((300, 300), Image.LANCZOS).save(sys.argv[1] + '/dia_big.png')
out.resize((96, 96), Image.LANCZOS).save(sys.argv[1] + '/dia.png')

# Draws our own gem frames (round photo frames) and gem badges in many colours.
# python3 tools/make_gem_art.py  ->  assets/frame_g_*.png (320x320) and assets/nb_*.png (240x240)
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets')
S = 4  # draw 4x bigger, shrink at the end (smooth edges)

# name: (dark, main, light, gem, metal)  metal = 'gold' or 'silver'
COLS = {
    'royal':    ((40, 8, 90), (124, 58, 237), (216, 180, 254), (168, 85, 247), 'gold'),
    'night':    ((14, 6, 40), (67, 26, 140), (150, 120, 230), (99, 102, 241), 'silver'),
    'sapphire': ((6, 20, 70), (29, 78, 216), (147, 197, 253), (59, 130, 246), 'silver'),
    'ruby':     ((70, 6, 14), (200, 20, 50), (255, 170, 170), (239, 68, 68), 'gold'),
    'emerald':  ((4, 50, 30), (16, 150, 90), (160, 240, 200), (34, 197, 94), 'gold'),
    'midnight': ((8, 8, 12), (40, 40, 52), (140, 140, 160), (250, 204, 21), 'gold'),
    'rose':     ((80, 10, 50), (219, 39, 119), (251, 207, 232), (244, 114, 182), 'gold'),
    'ice':      ((6, 50, 70), (14, 165, 233), (207, 250, 254), (103, 232, 249), 'silver'),
}
METAL = {'gold': [(110, 70, 10), (255, 214, 102), (255, 248, 210), (180, 120, 20)],
         'silver': [(80, 86, 100), (210, 215, 228), (255, 255, 255), (130, 136, 150)]}


def metal_ring(size, r_out, r_in, metal):
    """a shiny metal ring: light from the top left, bright edge lines"""
    h = w = size
    y, x = np.mgrid[0:h, 0:w].astype(float)
    cx = cy = size / 2
    dx, dy = x - cx, y - cy
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    t = (r - r_in) / (r_out - r_in)  # 0 inside edge .. 1 outside edge
    inside = (t >= 0) & (t <= 1)
    m = METAL[metal]
    # bevel: bright in the middle of the band, darker at the edges, plus light direction
    bevel = np.sin(np.clip(t, 0, 1) * math.pi) ** 0.6
    light = 0.55 + 0.45 * np.cos(ang + math.pi * 0.75)
    band = np.clip(bevel * light * 1.15, 0, 1)
    stripes = 0.08 * np.sin(ang * 36)  # fine engraving
    v = np.clip(band + stripes, 0, 1)
    lo, mid, hi = np.array(m[0]), np.array(m[1]), np.array(m[2])
    rgb = np.where(v[..., None] < 0.6, lo + (mid - lo) * (v[..., None] / 0.6), mid + (hi - mid) * ((v[..., None] - 0.6) / 0.4))
    a = inside.astype(float) * 255
    return Image.fromarray(np.dstack([rgb, a]).astype(np.uint8), 'RGBA')


def colour_ring(size, r_out, r_in, col):
    dark, main, light = map(np.array, col[:3])
    y, x = np.mgrid[0:size, 0:size].astype(float)
    dx, dy = x - size / 2, y - size / 2
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    t = (r - r_in) / (r_out - r_in)
    inside = (t >= 0) & (t <= 1)
    v = np.sin(np.clip(t, 0, 1) * math.pi) * (0.6 + 0.4 * np.cos(ang + math.pi * 0.75))
    v = np.clip(v + 0.15 * np.sin(ang * 8) ** 2, 0, 1)
    rgb = np.where(v[..., None] < 0.5, dark + (main - dark) * (v[..., None] / 0.5), main + (light - main) * ((v[..., None] - 0.5) / 0.5))
    return Image.fromarray(np.dstack([rgb, inside * 255]).astype(np.uint8), 'RGBA')


def gem(d, cx, cy, rad, colour, shape='round'):
    """a faceted gem with a white shine"""
    c = np.array(colour)
    dark = tuple((c * 0.35).astype(int))
    light = tuple(np.clip(c * 1.4 + 60, 0, 255).astype(int))
    if shape == 'diamond':
        pts = [(cx, cy - rad * 1.3), (cx + rad, cy), (cx, cy + rad * 1.3), (cx - rad, cy)]
        d.polygon(pts, fill=dark)
        inner = [(cx, cy - rad), (cx + rad * 0.72, cy), (cx, cy + rad), (cx - rad * 0.72, cy)]
        d.polygon(inner, fill=tuple(c))
        d.polygon([(cx, cy - rad), (cx + rad * 0.72, cy), (cx, cy)], fill=light)
    else:
        d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=dark)
        d.ellipse([cx - rad * 0.82, cy - rad * 0.82, cx + rad * 0.82, cy + rad * 0.82], fill=tuple(c))
        for k in range(8):  # facets
            a0 = k * math.pi / 4
            d.line([(cx, cy), (cx + math.cos(a0) * rad * 0.82, cy + math.sin(a0) * rad * 0.82)], fill=tuple((c * 0.7).astype(int)), width=max(1, int(rad / 10)))
        d.ellipse([cx - rad * 0.45, cy - rad * 0.45, cx + rad * 0.45, cy + rad * 0.45], fill=light)
    d.ellipse([cx - rad * 0.55, cy - rad * 0.7, cx - rad * 0.15, cy - rad * 0.3], fill=(255, 255, 255, 230))


def sparkle(d, cx, cy, s, col=(255, 255, 255, 255)):
    d.polygon([(cx, cy - s), (cx + s * 0.22, cy - s * 0.22), (cx + s, cy), (cx + s * 0.22, cy + s * 0.22),
               (cx, cy + s), (cx - s * 0.22, cy + s * 0.22), (cx - s, cy), (cx - s * 0.22, cy - s * 0.22)], fill=col)


def wing(size, side, col, metal):
    """a wing made of layered feathers; side=-1 left, 1 right"""
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = METAL[metal]
    for i in range(7):
        ln = size * (0.42 - i * 0.035)
        a = math.radians(-25 + i * 14)
        x0, y0 = size * 0.5, size * 0.5
        x1 = x0 + side * math.cos(a) * ln
        y1 = y0 - math.sin(a) * ln * 0.9
        w = size * 0.05
        pts = [(x0, y0 - w), (x1, y1), (x0, y0 + w)]
        shade = tuple(int(m[1][k] * (1 - i * 0.06)) for k in range(3))
        d.polygon(pts, fill=shade + (255,), outline=m[0] + (255,))
    for i in range(5):  # coloured inner feathers
        ln = size * (0.30 - i * 0.03)
        a = math.radians(-15 + i * 15)
        x0, y0 = size * 0.5, size * 0.52
        d.polygon([(x0, y0 - size * 0.03), (x0 + side * math.cos(a) * ln, y0 - math.sin(a) * ln * 0.9), (x0, y0 + size * 0.03)],
                  fill=col[1] + (255,), outline=col[0] + (255,))
    return im


def crown(d, cx, cy, w, metal, gemc):
    m = METAL[metal]
    h = w * 0.6
    pts = [(cx - w / 2, cy + h / 2), (cx - w / 2, cy - h * 0.1), (cx - w * 0.3, cy + h * 0.15), (cx - w * 0.15, cy - h / 2),
           (cx, cy + h * 0.05), (cx + w * 0.15, cy - h / 2), (cx + w * 0.3, cy + h * 0.15), (cx + w / 2, cy - h * 0.1), (cx + w / 2, cy + h / 2)]
    d.polygon(pts, fill=m[1] + (255,), outline=m[0] + (255,))
    d.rectangle([cx - w / 2, cy + h * 0.3, cx + w / 2, cy + h / 2], fill=m[3] + (255,))
    for px in (cx - w * 0.15, cx + w * 0.15):
        d.ellipse([px - w * 0.05, cy - h / 2 - w * 0.05, px + w * 0.05, cy - h / 2 + w * 0.05], fill=m[2] + (255,))
    gem(d, cx, cy + h * 0.12, w * 0.11, gemc, 'diamond')


def make_frame(name, col):
    size = 320 * S
    dark, main, light, gemc, metal = col
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    c = size / 2
    # soft coloured glow behind
    glow = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([c - size * 0.46, c - size * 0.46, c + size * 0.46, c + size * 0.46], fill=main + (150,))
    gd.ellipse([c - size * 0.30, c - size * 0.30, c + size * 0.30, c + size * 0.30], fill=(0, 0, 0, 0))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(size * 0.03)))
    # wings left and right
    for side in (-1, 1):
        wg = wing(int(size * 0.62), side, col[:2], metal)
        im.alpha_composite(wg, (int(c - wg.width / 2 + side * size * 0.27), int(c - wg.height / 2 + size * 0.06)))
    # rings: outer metal, colour band, inner metal
    im.alpha_composite(metal_ring(size, size * 0.395, size * 0.345, metal))
    im.alpha_composite(colour_ring(size, size * 0.352, size * 0.318, col))
    im.alpha_composite(metal_ring(size, size * 0.322, size * 0.300, metal))
    d = ImageDraw.Draw(im)
    # gems round the ring
    for k in range(12):
        a = k * math.pi / 6 + math.pi / 12
        r = size * 0.335
        gem(d, c + math.cos(a) * r, c + math.sin(a) * r, size * (0.018 if k % 3 else 0.026), gemc)
    # big gem at the bottom, crown on top
    gem(d, c, c + size * 0.37, size * 0.045, gemc, 'diamond')
    crown(d, c, c - size * 0.40, size * 0.22, metal, gemc)
    for (sx, sy, ss) in [(0.16, 0.2, 0.025), (0.86, 0.28, 0.02), (0.12, 0.78, 0.018), (0.88, 0.74, 0.024), (0.5, 0.05, 0.015)]:
        sparkle(d, size * sx, size * sy, size * ss)
    im = im.resize((320, 320), Image.LANCZOS)
    im.save(os.path.join(OUT, 'frame_g_%s.png' % name), optimize=True)


def font(sz):
    for f in ['/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf']:
        if os.path.exists(f):
            return ImageFont.truetype(f, sz)
    return ImageFont.load_default()


def make_badge(name, col, label, icon):
    size = 240 * S
    dark, main, light, gemc, metal = col
    m = METAL[metal]
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    c = size / 2
    for side in (-1, 1):  # small wings
        wg = wing(int(size * 0.7), side, col[:2], metal)
        im.alpha_composite(wg, (int(c - wg.width / 2 + side * size * 0.22), int(c - wg.height / 2 - size * 0.04)))
    d = ImageDraw.Draw(im)
    # shield: hexagon with metal edge and colour inside
    def hexa(rx, ry, oy=0):
        return [(c + math.cos(math.radians(a)) * rx, c - size * 0.04 + oy + math.sin(math.radians(a)) * ry) for a in range(-90, 270, 60)]
    d.polygon(hexa(size * 0.30, size * 0.33), fill=m[0] + (255,))
    d.polygon(hexa(size * 0.285, size * 0.315), fill=m[1] + (255,))
    d.polygon(hexa(size * 0.25, size * 0.28), fill=dark + (255,))
    # colour gradient inside
    inner = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    idr = ImageDraw.Draw(inner)
    for i in range(30):
        f = i / 29
        cc = tuple(int(dark[k] + (main[k] - dark[k]) * (1 - f)) for k in range(3))
        idr.polygon(hexa(size * 0.25 * (1 - f * 0.55), size * 0.28 * (1 - f * 0.55), -size * 0.02 * f), fill=cc + (255,))
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).polygon(hexa(size * 0.25, size * 0.28), fill=255)
    im.paste(inner, (0, 0), mask)
    d = ImageDraw.Draw(im)
    # top shine
    sh = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([c - size * 0.2, c - size * 0.33, c + size * 0.2, c - size * 0.15], fill=(255, 255, 255, 60))
    sm = Image.new('L', (size, size), 0)
    ImageDraw.Draw(sm).polygon(hexa(size * 0.25, size * 0.28), fill=255)
    im.paste(Image.alpha_composite(im, sh.filter(ImageFilter.GaussianBlur(size * 0.02))), (0, 0), sm)
    d = ImageDraw.Draw(im)
    # centre icon
    if icon == 'crown':
        crown(d, c, c - size * 0.06, size * 0.26, metal, gemc)
    elif icon == 'star':
        pts = []
        for k in range(10):
            rr = size * (0.13 if k % 2 == 0 else 0.055)
            a = -math.pi / 2 + k * math.pi / 5
            pts.append((c + math.cos(a) * rr, c - size * 0.05 + math.sin(a) * rr))
        d.polygon(pts, fill=m[1] + (255,), outline=m[0] + (255,))
        gem(d, c, c - size * 0.05, size * 0.035, gemc)
    elif icon == 'heart':
        hh = size * 0.11
        d.ellipse([c - hh, c - size * 0.12, c, c - size * 0.12 + hh], fill=gemc + (255,))
        d.ellipse([c, c - size * 0.12, c + hh, c - size * 0.12 + hh], fill=gemc + (255,))
        d.polygon([(c - hh, c - size * 0.07), (c + hh, c - size * 0.07), (c, c + size * 0.07)], fill=gemc + (255,))
        d.ellipse([c - hh * 0.7, c - size * 0.10, c - hh * 0.2, c - size * 0.06], fill=(255, 255, 255, 200))
    else:
        gem(d, c, c - size * 0.05, size * 0.10, gemc, 'diamond')
    # ribbon with the word
    ry = c + size * 0.18
    d.polygon([(c - size * 0.40, ry - size * 0.045), (c - size * 0.30, ry), (c - size * 0.40, ry + size * 0.045), (c - size * 0.26, ry + size * 0.045)], fill=tuple((np.array(main) * 0.6).astype(int)) + (255,))
    d.polygon([(c + size * 0.40, ry - size * 0.045), (c + size * 0.30, ry), (c + size * 0.40, ry + size * 0.045), (c + size * 0.26, ry + size * 0.045)], fill=tuple((np.array(main) * 0.6).astype(int)) + (255,))
    d.rounded_rectangle([c - size * 0.30, ry - size * 0.055, c + size * 0.30, ry + size * 0.055], radius=size * 0.02, fill=main + (255,), outline=m[1] + (255,), width=int(size * 0.008))
    f = font(int(size * 0.075))
    tw = d.textlength(label, font=f)
    d.text((c - tw / 2 + size * 0.004, ry - size * 0.043 + size * 0.004), label, font=f, fill=(0, 0, 0, 160))
    d.text((c - tw / 2, ry - size * 0.043), label, font=f, fill=m[2] + (255,))
    for (sx, sy, ss) in [(0.2, 0.18, 0.03), (0.82, 0.24, 0.025), (0.5, 0.06, 0.02)]:
        sparkle(d, size * sx, size * sy, size * ss)
    bb = im.getbbox()
    im = im.crop(bb)
    im.thumbnail((240, 240), Image.LANCZOS)
    out = Image.new('RGBA', (240, 240), (0, 0, 0, 0))
    out.alpha_composite(im, ((240 - im.width) // 2, (240 - im.height) // 2))
    out.save(os.path.join(OUT, 'nb_%s.png' % name), optimize=True)


BADGES = [  # name, colour, word, icon
    ('royal_king', 'royal', 'KING', 'crown'),
    ('night_legend', 'night', 'LEGEND', 'gem'),
    ('sapphire_star', 'sapphire', 'STAR', 'star'),
    ('ruby_hero', 'ruby', 'HERO', 'crown'),
    ('emerald_elite', 'emerald', 'ELITE', 'gem'),
    ('midnight_boss', 'midnight', 'BOSS', 'crown'),
    ('rose_queen', 'rose', 'QUEEN', 'heart'),
    ('ice_ace', 'ice', 'ACE', 'star'),
    ('royal_vip', 'royal', 'VIP', 'star'),
    ('sapphire_vip', 'sapphire', 'VIP', 'crown'),
    ('ruby_vip', 'ruby', 'VIP', 'gem'),
    ('night_svip', 'night', 'SVIP', 'crown'),
]

if __name__ == '__main__':
    for n, c in COLS.items():
        make_frame(n, c)
    for n, c, w, ic in BADGES:
        make_badge(n, COLS[c], w, ic)
    print('ok')

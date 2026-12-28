# draws the sky of AFFI Ludo (tables, lobby, rooms) and the seats of the voice rooms; run by hand, results are in assets/ludo
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
rng = np.random.default_rng(7)


def sky(w, h, stops, cloud, dark=1.0, clouds=True, seed=7):
    rng = np.random.default_rng(seed)
    y = np.linspace(0, 1, h)[:, None]
    x = np.linspace(0, 1, w)[None, :]
    t = np.clip(y * .92 + .08 * x, 0, 1)
    img = np.zeros((h, w, 3), np.float32)
    ps = [s[0] for s in stops]
    for c in range(3):
        img[..., c] = np.interp(t, ps, [s[1][c] for s in stops])
    # soft light in the middle, two bows of light
    g = np.exp(-(((x - .5) / .55) ** 2 + ((y - .42) / .38) ** 2))[..., None]
    img += g * np.array([30, 60, 90]) * dark
    lay = np.zeros((h, w, 3), np.uint8)
    for cx, cy, r, col in [(-.25, .52, .62, (60, 190, 255)), (1.28, .6, .6, (200, 90, 255)), (-.3, .56, .72, (90, 120, 255))]:
        cv2.circle(lay, (int(cx * w), int(cy * h)), int(r * w), col, max(2, w // 200), cv2.LINE_AA)
    img += cv2.GaussianBlur(lay, (0, 0), w / 90).astype(np.float32) * 1.5 * dark + lay * .35 * dark
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).convert('RGBA')
    if clouds:
        k = Image.new('L', (w, h), 0)
        d = ImageDraw.Draw(k)
        for side in (0, 1):
            for i in range(13):
                r = rng.uniform(.07, .17) * w
                px = rng.uniform(-.05, .3) * w
                px = px if side == 0 else w - px
                py = h * rng.uniform(.9, 1.02) + abs(px - side * w) * .25
                d.ellipse([px - r, py - r, px + r, py + r], fill=255)
            for i in range(6):
                r = rng.uniform(.04, .09) * w
                px = rng.uniform(-.04, .12) * w
                px = px if side == 0 else w - px
                py = h * (.17 + .05 * side) + rng.uniform(-.02, .02) * h
                d.ellipse([px - r, py - r, px + r, py + r], fill=150)
        k = k.filter(ImageFilter.GaussianBlur(w / 260))
        sh = np.asarray(k).astype(np.float32) / 255
        lit = np.clip(sh - np.roll(sh, int(w * .02), 0) * .55, 0, 1)
        a = np.asarray(im).astype(np.float32)
        cl = np.array(cloud, np.float32)
        a[..., :3] = a[..., :3] * (1 - sh[..., None] * .62) + cl * sh[..., None] * (.36 + .26 * lit[..., None])
        im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    o = Image.new('RGBA', (w * 2, h * 2))
    d = ImageDraw.Draw(o)
    for i in range(16):  # bubbles
        r = rng.uniform(.006, .026) * w * 2
        px, py = rng.uniform(.02, .98) * w * 2, rng.uniform(.05, .92) * h * 2
        d.ellipse([px - r, py - r, px + r, py + r], fill=(160, 210, 255, 34), outline=(205, 235, 255, 150), width=3)
        d.ellipse([px - r * .55, py - r * .6, px - r * .15, py - r * .25], fill=(255, 255, 255, 190))
    for i in range(34):  # sparkles
        r = rng.uniform(.002, .012) * w * 2
        px, py = rng.uniform(0, 1) * w * 2, rng.uniform(0, 1) * h * 2
        q = r * .16
        d.polygon([(px, py - r), (px + q, py - q), (px + r, py), (px + q, py + q), (px, py + r), (px - q, py + q), (px - r, py), (px - q, py - q)], fill=(255, 255, 255, int(rng.uniform(90, 230))))
    im.alpha_composite(o.resize((w, h), Image.LANCZOS))
    return im.convert('RGB')


def seat(kind, z=300):
    k = z * 3
    im = Image.new('RGBA', (k, k))
    d = ImageDraw.Draw(im)
    c = k / 2

    def disc(r, top, bot):
        g = np.linspace(0, 1, k)[:, None, None]
        a = (np.array(top) * (1 - g) + np.array(bot) * g).repeat(k, 1).astype(np.uint8)
        m = Image.new('L', (k, k), 0)
        ImageDraw.Draw(m).ellipse([c - r, c - r, c + r, c + r], fill=255)
        im.paste(Image.fromarray(a), (0, 0), m)
    disc(k * .47, (255, 214, 96), (214, 122, 20))
    disc(k * .435, (255, 246, 205), (255, 190, 60))
    disc(k * .41, *(((104, 132, 255), (74, 34, 190)) if kind == 'empty' else ((120, 120, 160), (50, 44, 90))))
    gl = Image.new('RGBA', (k, k))
    ImageDraw.Draw(gl).ellipse([c - k * .3, c - k * .385, c + k * .3, c - k * .03], fill=(255, 255, 255, 62))
    im.alpha_composite(gl)
    d = ImageDraw.Draw(im)
    w = (255, 255, 255, 255)
    if kind == 'empty':  # a microphone
        d.rounded_rectangle([c - k * .075, c - k * .2, c + k * .075, c + k * .06], k * .075, fill=w)
        d.arc([c - k * .135, c - k * .14, c + k * .135, c + k * .13], 0, 180, fill=w, width=int(k * .032))
        d.rectangle([c - k * .016, c + k * .12, c + k * .016, c + k * .2], fill=w)
        d.rounded_rectangle([c - k * .085, c + k * .185, c + k * .085, c + k * .217], k * .016, fill=w)
    else:
        d.arc([c - k * .085, c - k * .2, c + k * .085, c + k * .0], 180, 360, fill=w, width=int(k * .036))
        d.rectangle([c - k * .085, c - k * .1, c - k * .049, c], fill=w)
        d.rectangle([c + k * .049, c - k * .1, c + k * .085, c], fill=w)
        d.rounded_rectangle([c - k * .13, c - k * .04, c + k * .13, c + k * .17], k * .035, fill=w)
        d.ellipse([c - k * .03, c + k * .025, c + k * .03, c + k * .085], fill=(80, 60, 160, 255))
    return im.resize((z, z), Image.LANCZOS)


if __name__ == '__main__':
    A = 'assets/ludo/'
    blue = [(0, (28, 78, 214)), (.35, (30, 98, 235)), (.7, (74, 52, 214)), (1, (104, 40, 190))]
    sky(810, 1755, blue, (190, 205, 255)).save(A + 'sky.webp', quality=84)
    night = [(0, (46, 36, 150)), (.4, (52, 44, 176)), (1, (38, 16, 104))]
    sky(810, 1755, night, (150, 130, 240), dark=.6, seed=11).save(A + 'room.webp', quality=84)
    sky(1080, 520, [(0, (52, 84, 236)), (1, (126, 70, 230))], (255, 255, 255), clouds=False, seed=3).save(A + 'head.webp', quality=84)
    seat('empty').save(A + 'seat_empty.webp', quality=90)
    seat('locked').save(A + 'seat_locked.webp', quality=90)

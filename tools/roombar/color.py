"""Coloured room bar art from the black-gold originals (assets before 1 Jan 2027, git show 555474c:assets/...):
python3 color.py <originals> <out> <bar: pearl|a|b>. The app uses pearl: pearl white and silver, like the New Year theme."""
import sys
import numpy as np
from PIL import Image, ImageFilter
A, O, V = sys.argv[1:4]
COL = dict(chat=(40, 140, 255), msg=(255, 70, 150), emoji=(255, 150, 20), games=(140, 80, 255),
           menu=(0, 190, 185), mic=(40, 195, 95), micoff=(110, 120, 150))
BAR = dict(a=[(70, 40, 190), (150, 40, 170), (30, 90, 210)], b=[(150, 20, 50), (200, 60, 40), (150, 20, 90)]).get(V)

def silver(rgb):
    l = rgb.max(-1) / 255
    return np.stack([np.interp(l, [0, .35, .6, .85, 1], q) for q in ([40, 98, 158, 222, 255], [46, 108, 168, 230, 255], [62, 128, 188, 242, 255])], -1)

def load(n):
    return np.asarray(Image.open(f'{A}/{n}.png').convert('RGBA')).astype(float)

def save(a, n):
    Image.fromarray(a.clip(0, 255).astype('uint8'), 'RGBA').save(f'{O}/{n}.png', optimize=True)

for n, c in COL.items():
    a = load('rbtn_' + n)
    rim = silver(a[..., :3]) if V == 'pearl' else a[..., :3]
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    dx, dy = (x - w / 2 + .5) / (w / 2), (y - h / 2 + .5) / (h / 2)
    r = np.hypot(dx, dy)
    rgb = a[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    icon = ((mx - 70) / 90).clip(0, 1) * ((mx - mn - 30) / 40).clip(0, 1) * (r < .74)
    red = icon * ((rgb[..., 0] - rgb[..., 1]) > 150)
    c = np.array(c, float)
    t = ((dy + 1) / 2)[..., None]
    glass = (c * .85 + 255 * .15) * (1 - t) + c * .66 * t                      # light above, deep below
    glass += c * .3 * np.exp(-((dx / .5) ** 2 + ((dy - .72) / .28) ** 2))[..., None]   # light inside, low
    shine = (((dx / .66) ** 2 + ((dy + .46) / .34) ** 2) < 1) * (.42 * (-dy).clip(0, 1) + .05)
    glass = glass * (1 - shine[..., None]) + 255 * shine[..., None]
    glass *= (1 - .45 * ((r - .66) / .16).clip(0, 1))[..., None]             # round edge
    k = ((r - .80) / .03).clip(0, 1)[..., None]                               # the thin gold rim stays
    out = glass * (1 - k) + rim * k
    sh = np.asarray(Image.fromarray((icon * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(3))) / 255.
    out *= (1 - .45 * np.roll(sh, 4, 0) * (1 - k[..., 0]))[..., None]
    out = out * (1 - icon[..., None]) + np.array([255, 255, 255.]) * icon[..., None]
    out = out * (1 - red[..., None]) + np.array([240, 25, 45.]) * red[..., None]
    save(np.dstack([out, a[..., 3]]), 'rbtn_' + n)

def tint(a, colfn, gain, floor):
    rgb = a[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    gold = ((mx - mn - 26) / 40).clip(0, 1)[..., None]
    l = (mx / 255)[..., None]
    c = colfn
    new = c * (floor + gain * l) + 255 * (l ** 2) * .5
    return np.dstack([new * (1 - gold) + rgb * gold, a[..., 3]])

a = load('room_bar'); w = a.shape[1]
if V == 'pearl':
    rgb = a[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    gold = ((mx - mn - 26) / 40).clip(0, 1)[..., None]
    l = (mx / 255).clip(0, .5) * 2
    y, x = np.mgrid[0:a.shape[0], 0:w] / float(w)
    pearl = np.stack([np.interp(l, [0, .35, 1], q) for q in ([206, 240, 255], [213, 243, 255], [228, 250, 255])], -1)
    # mother of pearl: a breath of rose, sky and mint
    for k, c in enumerate([(8, -6, 2), (-9, 0, 5), (-6, 6, -2)]):
        pearl += (np.sin(x * 9 + y * 14 + k * 2.1)[..., None] * .5 + .5) * np.array(c, float)
    save(np.dstack([pearl * (1 - gold) + silver(rgb) * gold, a[..., 3]]), 'room_bar')
else:
    u = np.linspace(0, 1, w)
    g = np.stack([np.interp(u, [0, .5, 1], [c[i] for c in BAR]) for i in range(3)], -1)[None]
    save(tint(a, g, 1.6, .42), 'room_bar')
save(tint(load('room_gift_btn'), np.array([235, 30, 90.]), 1.5, .5), 'room_gift_btn')

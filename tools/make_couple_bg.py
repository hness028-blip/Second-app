"""Original soft background: a couple silhouette at sunset with bokeh lights and a small heart.
Drawn in code (no photo, no copyright). Two colour sets: royal blue/gold (Second), warm (VIBE)."""
import math
import random
import sys
from PIL import Image, ImageDraw, ImageFilter

W, H = 720, 1280


def grad(top, mid, bot):
    im = Image.new("RGB", (W, H))
    px = im.load()
    for y in range(H):
        f = y / (H - 1)
        if f < 0.5:
            a, b, t = top, mid, f / 0.5
        else:
            a, b, t = mid, bot, (f - 0.5) / 0.5
        c = tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
        for x in range(W):
            px[x, y] = c
    return im


def couple(d, cx, base, col):
    # soft rounded silhouettes: heads leaning together, rounded shoulders (no hard corners)
    # man
    d.ellipse((cx - 175, base - 360, cx + 25, base + 200), fill=col)          # shoulders / body
    d.ellipse((cx - 105, base - 420, cx - 45, base - 330), fill=col)          # neck
    d.ellipse((cx - 140, base - 545, cx - 30, base - 420), fill=col)          # head
    d.ellipse((cx - 150, base - 560, cx - 35, base - 500), fill=col)          # hair top
    # woman
    d.ellipse((cx - 5, base - 330, cx + 175, base + 200), fill=col)
    d.ellipse((cx + 45, base - 390, cx + 95, base - 310), fill=col)
    d.ellipse((cx + 5, base - 500, cx + 105, base - 385), fill=col)           # head
    d.chord((cx + 10, base - 515, cx + 150, base - 240), 250, 110, fill=col)  # long hair
def heart(d, cx, cy, s, col):
    pts = []
    for i in range(60):
        t = i / 60 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * s / 16, cy - y * s / 16))
    d.polygon(pts, fill=col)


def make(path, top, mid, bot, sun, sil, bok):
    random.seed(7)
    im = grad(top, mid, bot)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.ellipse((W / 2 - 300, 560, W / 2 + 300, 1160), fill=sun + (150,))
    glow = glow.filter(ImageFilter.GaussianBlur(90))
    im.paste(glow, (0, 0), glow)
    b = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(b)
    for _ in range(40):
        r = random.randint(10, 46)
        x, y = random.randint(0, W), random.randint(80, H - 200)
        bd.ellipse((x - r, y - r, x + r, y + r), fill=bok + (random.randint(30, 80),))
    b = b.filter(ImageFilter.GaussianBlur(6))
    im.paste(b, (0, 0), b)
    s = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(s)
    couple(sd, W // 2, H + 10, sil + (235,))
    heart(sd, W // 2 + 10, 560, 46, sun + (220,))
    s = s.filter(ImageFilter.GaussianBlur(3))
    im.paste(s, (0, 0), s)
    im.save(path, quality=88)


if __name__ == "__main__":
    which = sys.argv[1]
    if which == "blue":
        make(sys.argv[2], (24, 42, 88), (70, 70, 140), (230, 160, 90), (255, 200, 120), (20, 24, 52), (255, 230, 180))
    else:
        make(sys.argv[2], (255, 214, 170), (255, 170, 140), (250, 120, 110), (255, 240, 200), (120, 50, 60), (255, 255, 240))

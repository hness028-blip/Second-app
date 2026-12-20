# Draws our own room-cover frames (square, metal edge, gems, crown) -> assets/rframe_*.png
# Usage: python3 tools/make_room_frames.py  (writes 512x512 RGBA PNGs, transparent middle)
import math, sys
from PIL import Image, ImageDraw, ImageFilter

S = 512
STYLES = {
    # name: (metal light, metal dark, gem, glow)
    "gold":     ((255, 226, 130), (150, 92, 20), (220, 40, 60), (255, 200, 80)),
    "crystal":  ((210, 240, 255), (70, 120, 200), (80, 170, 255), (140, 210, 255)),
    "rose":     ((255, 200, 220), (170, 50, 100), (255, 60, 140), (255, 120, 180)),
    "amethyst": ((230, 200, 255), (90, 40, 160), (170, 80, 255), (190, 120, 255)),
    "emerald":  ((210, 255, 220), (20, 120, 70), (40, 210, 120), (90, 240, 160)),
}


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def metal_ring(img, light, dark, outer, width, radius):
    d = ImageDraw.Draw(img)
    for k in range(width):
        t = k / max(1, width - 1)
        # shiny band: dark -> light -> dark
        c = lerp(dark, light, 1 - abs(t - 0.45) * 2 if t < 0.95 else 0.2)
        o = outer + k
        d.rounded_rectangle([o, o, S - 1 - o, S - 1 - o], radius=max(4, radius - k), outline=c + (255,), width=1)


def gem(img, cx, cy, r, color):
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    pts = [(cx, cy - r), (cx + r * 0.8, cy), (cx, cy + r), (cx - r * 0.8, cy)]
    d.polygon(pts, fill=color + (255,), outline=(255, 255, 255, 220))
    d.polygon([(cx, cy - r), (cx + r * 0.8, cy), (cx, cy)], fill=lerp(color, (255, 255, 255), 0.45) + (255,))
    d.ellipse([cx - r * 0.25, cy - r * 0.6, cx + r * 0.05, cy - r * 0.3], fill=(255, 255, 255, 230))
    img.alpha_composite(g)


def crown(img, cx, top, w, light, dark, gemc):
    d = ImageDraw.Draw(img)
    h = w * 0.55
    base = top + h
    pts = [(cx - w / 2, base), (cx - w / 2, top + h * 0.35), (cx - w / 4, top + h * 0.6), (cx, top),
           (cx + w / 4, top + h * 0.6), (cx + w / 2, top + h * 0.35), (cx + w / 2, base)]
    d.polygon(pts, fill=light + (255,), outline=dark + (255,))
    d.rectangle([cx - w / 2, base - h * 0.18, cx + w / 2, base], fill=dark + (255,))
    for x in (cx - w / 2, cx, cx + w / 2):
        d.ellipse([x - 7, (top if x == cx else top + h * 0.35) - 7, x + 7, (top if x == cx else top + h * 0.35) + 7],
                  fill=(255, 255, 255, 255))
    gem(img, cx, base - h * 0.42, w * 0.13, gemc)


def frame(name, light, dark, gemc, glow):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # soft outer glow
    gl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(gl).rounded_rectangle([26, 26, S - 27, S - 27], radius=70, outline=glow + (200,), width=22)
    img.alpha_composite(gl.filter(ImageFilter.GaussianBlur(14)))
    metal_ring(img, light, dark, 34, 26, 70)
    # thin inner line
    ImageDraw.Draw(img).rounded_rectangle([62, 62, S - 63, S - 63], radius=46, outline=light + (255,), width=3)
    # corner gems
    for cx, cy in ((48, 48), (S - 48, 48), (48, S - 48), (S - 48, S - 48)):
        gem(img, cx, cy, 26, gemc)
    # side gems
    for cx, cy in ((S / 2, S - 46), (46, S / 2), (S - 46, S / 2)):
        gem(img, cx, cy, 17, gemc)
    crown(img, S / 2, 0, 150, light, dark, gemc)
    img.save(name)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "assets"
    for k, (l, d, g, w) in STYLES.items():
        frame("%s/rframe_%s.png" % (out, k), l, d, g, w)
    print("ok", len(STYLES))

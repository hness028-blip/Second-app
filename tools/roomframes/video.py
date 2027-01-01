# one 1080x1920 sample of all 12 frames, moving, with a room picture inside. usage: video.py <frames dir> <out.mp4>
import sys, subprocess, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
D, out = sys.argv[1:3]; W, H = 1080, 1920; FPS = 30; N = 32

def font(s, b=True):
    for p in ('/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'):
        try: return ImageFont.truetype(p, s)
        except OSError: pass
K = 'a1 a2 a3 b1 b2 b3 c1 c2 c3 rose emerald star'.split()
bg = np.zeros((H, W, 3), np.float32); y = np.linspace(0, 1, H)[:, None, None]; bg[:] = np.array([30, 27, 40]) * (1 - y) + np.array([17, 16, 24]) * y; BG = Image.fromarray(bg.astype(np.uint8)).convert('RGBA')
def photo(i, s):   # a plain made-up room picture
    import colorsys
    a, b = [np.array(colorsys.hsv_to_rgb(h % 1, sa, v)) * 255 for h, sa, v in ((.58 + i * .11, .55, .62), (.72 + i * .11, .7, .22))]
    q = np.linspace(0, 1, s)[:, None, None]; im = Image.fromarray((np.ones((s, s, 1)) * (a * (1 - q) + b * q)).astype(np.uint8)).convert('RGBA'); d = ImageDraw.Draw(im); c = s / 2; w = (255, 255, 255, 200)
    d.rounded_rectangle((c - s * .09, s * .26, c + s * .09, s * .55), s * .09, fill=w); d.arc((c - s * .16, s * .30, c + s * .16, s * .63), 0, 180, fill=w, width=max(2, s // 40)); d.line((c, s * .63, c, s * .71), fill=w, width=max(2, s // 40)); d.line((c - s * .08, s * .71, c + s * .08, s * .71), fill=w, width=max(2, s // 40)); return im
fr = {k: [Image.open(f'{D}/{k}/{i:03d}.png') for i in range(N)] for k in K}
def scene(ks, size, pos, title, sub, t0):
    B = BG.copy(); d = ImageDraw.Draw(B); d.text((W / 2, 110), title, font=font(62), anchor='mm', fill=(255, 222, 140)); d.text((W / 2, 186), sub, font=font(32), anchor='mm', fill=(205, 200, 220))
    h = int(size * 1.80 / 2.42)
    for k, (x, y_) in zip(ks, pos):
        p = photo(K.index(k), h); m = Image.new('L', (h, h), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, h - 1, h - 1), h // 30, fill=255); B.paste(p, (x + (size - h) // 2, y_ + (size - h) // 2), m)
        n = str(K.index(k) + 1); d.ellipse((x + size / 2 - 30, y_ + size + 4, x + size / 2 + 30, y_ + size + 64), fill=(60, 52, 84)); d.text((x + size / 2, y_ + size + 34), n, font=font(34), anchor='mm', fill='white')
    S = {k: [f.resize((size, size), Image.LANCZOS) for f in fr[k]] for k in ks}
    L = []
    for i in range(N):
        c = B.copy()
        for k, (x, y_) in zip(ks, pos): c.alpha_composite(S[k][i], (x, y_))
        L.append(c.convert('RGB').tobytes())
    return L
def grid(s, n, y0, dy): return [((W - s * c) // (c + 1) * (x + 1) + s * x, y0 + dy * r) for r, c in enumerate(n) for x in range(c)]
three = lambda s: [((W - s) // 2, 240), (20, 1010), (W - s - 20, 1010)]
S = [(K[0:3], 510), (K[3:6], 510), (K[6:9], 510), (K[9:12], 510)]
T = [('Room frames: Top 3, style A', 'Top 1, 2, 3 rooms ke liye'), ('Room frames: Top 3, style B', 'Top 1, 2, 3 rooms ke liye'), ('Room frames: Top 3, style C', 'Top 1, 2, 3 rooms ke liye'), ('Room frames: bina number', 'Har room owner chun sakega')]
ff = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-', '-an', '-c:v', 'libx264', '-preset', 'medium', '-crf', '17', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], stdin=subprocess.PIPE)
for (ks, s), (a, b) in zip(S, T):
    pos = [((W - 740) // 2, 250), (20, 1180), (W - 530, 1180)]
    # the first one large, two below
    L1 = scene(ks[:1], 800, [((W - 800) // 2, 240)], a, b, 0)
    L2 = scene(ks[1:], 510, [(20, 1180), (W - 530, 1180)], a, b, 0)
    cut = 1130 * W * 3
    for i in range(int(FPS * 5.12)):
        j = int(i / 2.4) % N; ff.stdin.write(L1[j][:cut] + L2[j][cut:])       # 12.5 pictures a second, as in the app
L = scene(K, 340, [(15 + 355 * (i % 3), 250 + 412 * (i // 3)) for i in range(12)], 'Saare 12 room frames', 'App ki list mein aise dikhenge', 0)
for i in range(int(FPS * 5.12)): ff.stdin.write(L[int(i / 2.4) % N])
ff.stdin.close(); ff.wait()

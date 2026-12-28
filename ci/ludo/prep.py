# AFFI Ludo only, on the build's own copy (Second and Mehfil are never touched):
# 1. the money of the voice rooms is the purple diamond (words + pictures); what gifts bring is called charm
# 2. the voice rooms get their own colours: plum and aqua, nothing like Second (orange, night blue, gold)
# 3. pubspec: name font, pictures, sounds
import colorsys, glob, io, os, re, shutil, zipfile
import numpy as np
from PIL import Image

SKIP = {'control_main.dart', 'f3d_list.dart', 'noto_list.dart', 'flavor.dart'}
BADGE = {'roomthemes.dart', 'chess.dart', 'carrom.dart', 'domino.dart', 'cards.dart', 'ludo.dart', 'pool.dart', 'countries.dart'}


def turn(h):  # hue in degrees -> new hue: the same blue, violet and gold as the Ludo side
    if 12 <= h < 37:
        return 262                        # Second's orange -> violet
    if 160 <= h < 200:
        return 199                        # teal -> sky blue
    if 200 <= h < 262:
        return 244 + (h - 200) * .2       # night blue -> clear indigo
    return h                              # gold stays gold


def fix(m):
    a, x = m.group(1), m.group(2)
    r, g, b = [int(x[k:k + 2], 16) / 255 for k in (0, 2, 4)]
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    if s < .06:
        return m.group(0)
    if 200 <= h * 360 < 262 and v < .4 and s > .3:
        v = v * .75 + .22  # Second's near-black blue is a clear, friendly blue here
    r, g, b = colorsys.hsv_to_rgb((turn(h * 360) % 360) / 360, s, v)
    return '0x%s%02X%02X%02X' % (a, round(r * 255), round(g * 255), round(b * 255))


LIT = re.compile(r"(?<![\\\w])'((?:[^'\\\n]|\\.)*)'")
HOLE = re.compile(r'(\$\{[^}]*\}|\$\w+)')


def words(t):
    def one(m):
        x = m.group(1)
        if ' ' not in x or 'assets/' in x or 'http' in x:
            return m.group(0)
        out = []
        for part in HOLE.split(x):
            if not HOLE.fullmatch(part):
                part = re.sub(r'\bdiamonds?\b', 'charm', part)
                part = re.sub(r'\bDiamonds?\b', 'Charm', part)
                part = re.sub(r'\b(gold|coins)\b(?! (frame|crown|ring|car|name|edge|colou?r|seat|mic))', 'diamonds', part)
                part = re.sub(r'\b(Gold|Coins)\b(?! [A-Z])', 'Diamonds', part)
            out.append(part)
        return "'" + ''.join(out) + "'"
    return '\n'.join(l if l.startswith(('import ', 'export ')) else LIT.sub(one, l) for l in t.split('\n'))


n = 0
for f in glob.glob('lib/*.dart'):
    b = os.path.basename(f)
    if b in SKIP:
        continue
    s = open(f, encoding='utf-8').read()
    t = words(s)
    if b not in BADGE:
        t = re.sub(r'0x([0-9A-Fa-f]{2})([0-9A-Fa-f]{6})\b', fix, t)
    if t != s:
        n += 1
        open(f, 'w', encoding='utf-8').write(t)
print('ludo words and colours:', n, 'files')


# his blue sky instead of Second's palace, black-gold room and armchairs
def put(src, dst, size=None):
    im = Image.open('assets/ludo/' + src)
    if size:
        im = im.resize(size, Image.LANCZOS)
    im.convert('RGB').save('assets/' + dst, quality=88) if dst.endswith('.jpg') else im.save('assets/' + dst)


put('room.webp', 'room_bg_royal.jpg')
put('head.webp', 'home_header_bg.jpg')
put('seat_empty.webp', 'seat_empty.png')
put('seat_locked.webp', 'seat_locked.png')

# the purple gem in place of the gold coin (drawn here, 3 times bigger, then made small)
from PIL import ImageDraw


def gem(z):
    k = z * 3
    im = Image.new('RGBA', (k, k))
    d = ImageDraw.Draw(im)
    P = lambda x, y: (x * k, y * k)
    A, B, C, D, E = P(.26, .14), P(.74, .14), P(.95, .42), P(.5, .93), P(.05, .42)
    F, G = P(.36, .42), P(.64, .42)
    M = P(.5, .14)
    for pts, c in [((A, F, E), '#F7B4FF'), ((A, M, F), '#EE82FF'), ((M, G, F), '#FFD6FF'), ((M, B, G), '#D65BFF'), ((B, C, G), '#B23CF0'),
                   ((E, F, D), '#C04DFF'), ((F, G, D), '#9A25F0'), ((G, C, D), '#6A10C0')]:
        d.polygon(pts, fill=c)
    return im.resize((z, z), Image.LANCZOS)


for p in ['coin.png', 'coin_big.png']:
    f = 'assets/' + p
    if os.path.exists(f):
        gem(Image.open(f).size[0]).save(f)
f = 'assets/coin_anim.zip'
if os.path.exists(f):
    z = zipfile.ZipFile(f)
    names = z.namelist()
    g = gem(200)
    out = zipfile.ZipFile('/tmp/gem.zip', 'w', zipfile.ZIP_DEFLATED)
    for i, nm in enumerate(names):
        w = max(24, int(200 * abs(np.cos(np.pi * i / len(names)))))  # turns round like the coin did
        c = Image.new('RGBA', (256, 256))
        q = g.resize((w, 200), Image.LANCZOS)
        c.paste(q, (128 - w // 2, 28), q)
        b = io.BytesIO()
        c.save(b, 'PNG')
        out.writestr(nm, b.getvalue())
    out.close()
    shutil.move('/tmp/gem.zip', f)

# lighter app: the heavy png pictures become webp inside (same name, same size on the screen; the phone looks at the content)
def light(b):
    im = Image.open(io.BytesIO(b))
    if getattr(im, 'n_frames', 1) > 1:
        return b
    o = io.BytesIO()
    im.convert('RGBA').save(o, 'WEBP', quality=86, method=4)
    return o.getvalue() if o.tell() < len(b) else b


was = now = 0
for f in glob.glob('assets/*.png') + glob.glob('assets/f3d/*.png'):
    b = open(f, 'rb').read()
    try:
        c = light(b)
    except Exception as e:
        print('kept', f, e)
        continue
    was += len(b)
    now += len(c)
    open(f, 'wb').write(c)
for f in glob.glob('assets/*.zip'):
    z = zipfile.ZipFile(f)
    out = zipfile.ZipFile('/tmp/l.zip', 'w', zipfile.ZIP_DEFLATED)
    for i in z.infolist():
        b = z.read(i)
        out.writestr(i.filename, light(b) if i.filename.lower().endswith('.png') else b)
    out.close()
    was += os.path.getsize(f)
    shutil.move('/tmp/l.zip', f)
    now += os.path.getsize(f)
print('pictures: %.1f MB -> %.1f MB' % (was / 1e6, now / 1e6))

s = open('pubspec.yaml', encoding='utf-8').read()
s = s.replace("    - assets/f3d/\n", "    - assets/f3d/\n    - assets/ludo/\n    - assets/ludo/dice/\n", 1)
s = s.replace("  fonts:\n", "  fonts:\n    - family: Lilita\n      fonts:\n        - asset: fonts/LilitaOne-Regular.ttf\n", 1)
s = s.replace("  in_app_purchase: ^3.2.0\n", "  in_app_purchase: ^3.2.0\n  audioplayers: ^6.1.0\n", 1)
s = s.replace('name: second\n', 'name: affiludo\n', 1).replace('description: Second - live video, audio rooms, gifts.', 'description: AFFI Ludo - board games and voice rooms.', 1)
open('pubspec.yaml', 'w', encoding='utf-8').write(s)
shutil.copy('ci/ludo/sfx_full.dart', 'lib/ludo/sfx.dart')
print('ludo ready')

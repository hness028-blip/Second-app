# Mehfil only (owner 23 Dec: nothing pink): runs inside the Mehfil build, on the build's own copy of lib/.
# Every pink colour written in the code becomes a warm red (hearts) or blue (purple-pink). Second is never touched.
import colorsys, glob, re

SKIP = {'control_main.dart', 'roomthemes.dart'}  # themes are turned by _app()


def fix(m):
    a, h = m.group(1), m.group(2)
    r, g, b = [int(h[k:k + 2], 16) / 255 for k in (0, 2, 4)]
    hue, s, v = colorsys.rgb_to_hsv(r, g, b)
    hue *= 360
    if not (300 <= hue <= 349 and s > 0.12 and v > 0.25):
        return m.group(0)
    new = 6 if hue >= 322 else 212
    r, g, b = colorsys.hsv_to_rgb(new / 360, s, v)
    return '0x%s%02X%02X%02X' % (a, round(r * 255), round(g * 255), round(b * 255))


n = 0
for f in glob.glob('lib/*.dart'):
    if f.split('/')[-1] in SKIP:
        continue
    s = open(f, encoding='utf-8').read()
    t = re.sub(r'0x([0-9A-Fa-f]{2})([0-9A-Fa-f]{6})\b', fix, s)
    if t != s:
        n += 1
        open(f, 'w', encoding='utf-8').write(t)
print('no pink:', n, 'files')

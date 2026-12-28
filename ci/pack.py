# Light app (owner 28 Dec): takes the big MOVING pictures out of the app and puts them, unchanged, into one file on GitHub
# (release second-pack-N, N = kPackNo in lib/pack.dart). lib/pack.dart fetches each one the first time somebody looks at it.
# Everything of the first screens, badges, icons and backgrounds stays in the app.
# usage: pack.py make = also write pack.bin + pack.txt; without it pack.txt of the release is used.
import glob, hashlib, io, os, sys
from concurrent.futures import ProcessPoolExecutor
from PIL import Image

KEEP = ('home_', 'room_', 'rbtn_', 'nav_', 'seat_', 'coin', 'top', 'still_')


def heavy(f):
    if not os.path.isfile(f) or os.path.basename(f).startswith(KEEP) or os.path.getsize(f) <= 25000:
        return False
    return f.endswith(('.zip', '.svga')) or (f.endswith('.webp') and getattr(Image.open(f), 'n_frames', 1) > 1)


def same(f):
    return hashlib.sha1(open(f, 'rb').read()).hexdigest()[:12]


def lossless(f):
    # the png pictures that stay: the same dots, packed better (the phone looks at the content, not at the name)
    b = open(f, 'rb').read()
    try:
        im = Image.open(io.BytesIO(b))
        if getattr(im, 'n_frames', 1) > 1:
            return 0
        o = io.BytesIO()
        im.convert('RGBA').save(o, 'WEBP', lossless=True, quality=70, method=4)
        if o.tell() < len(b):
            open(f, 'wb').write(o.getvalue())
            return len(b) - o.tell()
    except Exception as e:
        print('as it is:', f, e)
    return 0


if __name__ == '__main__':
    big = [f for f in sorted(glob.glob('assets/*') + glob.glob('assets/svga/*')) if heavy(f)]
    if 'make' in sys.argv:
        at = 0
        with open('pack.bin', 'wb') as out, open('pack.txt', 'w') as t:
            for f in big:
                b = open(f, 'rb').read()
                out.write(b)
                t.write('%s %d %d %s\n' % (f, at, len(b), same(f)))
                at += len(b)
        print('pack: %d files, %.1f MB' % (len(big), at / 1e6))
    lines, gone = [], 0
    for l in open('pack.txt'):
        p = l.split()
        if len(p) != 4:
            continue
        if os.path.isfile(p[0]) and same(p[0]) == p[3]:
            os.remove(p[0])
            lines.append(l)
            gone += 1
        elif os.path.isfile(p[0]):
            print('changed, stays in the app until kPackNo goes up:', p[0])
    open('assets/pack.txt', 'w').write(''.join(lines))
    # a folder named in pubspec.yaml must not be empty
    open('assets/svga/keep.txt', 'w').write('-')
    pngs = [f for f in glob.glob('assets/*.png') + glob.glob('assets/f3d/*.png') if os.path.getsize(f) > 4000]
    with ProcessPoolExecutor() as ex:
        won = sum(ex.map(lossless, pngs, chunksize=8))
    t = sum(os.path.getsize(f) for f in glob.glob('assets/**/*', recursive=True) if os.path.isfile(f))
    print('out of the app: %d files; png saved %.1f MB; left in the app: %.1f MB' % (gone, won / 1e6, t / 1e6))

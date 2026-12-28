# AFFI Ludo: takes the big pictures of the voice rooms out of the app and makes one lighter file of them.
# usage: pack.py [make]   (make = also write pack.bin + pack.txt; without it the files are only taken out)
import glob, io, os, sys, zipfile
from concurrent.futures import ProcessPoolExecutor
from PIL import Image, ImageSequence

KEEP = ('home_', 'room_', 'rbtn_', 'nav_', 'seat_empty', 'seat_locked', 'coin')


def anim(b, scale, q, box=None, every=False):
    im = Image.open(io.BytesIO(b))
    n = getattr(im, 'n_frames', 1)
    if n == 1:
        return b
    skip = 2 if n > 50 and not every else 1
    fr, du = [], []
    for i, f in enumerate(ImageSequence.Iterator(im)):
        f.load()  # the time of a picture is only known after it is read
        d = f.info.get('duration') or 40
        if i % skip == 0:
            k = min(1, box / f.width) if box else scale
            fr.append(f.convert('RGBA').resize((max(1, round(f.width * k)), max(1, round(f.height * k))), Image.LANCZOS))
            du.append(d)
        else:
            du[-1] += d
    o = io.BytesIO()
    fr[0].save(o, 'WEBP', save_all=True, append_images=fr[1:], duration=du, loop=im.info.get('loop', 0), quality=q, method=3)
    return o.getvalue() if o.tell() < len(b) else b


def one(f):
    b = open(f, 'rb').read()
    try:
        if f.endswith('.webp'):
            # gx_ films are played by the app at 20 pictures a second: none may be missing
            return f, anim(b, .75, 45 if '/gx_' in f else 52, every='/gx_' in f)
        if f.endswith('.zip'):
            z = zipfile.ZipFile(io.BytesIO(b))
            o = io.BytesIO()
            with zipfile.ZipFile(o, 'w', zipfile.ZIP_STORED) as out:
                for i in z.infolist():
                    x = z.read(i)
                    if i.filename.lower().endswith(('.png', '.webp')):
                        im = Image.open(io.BytesIO(x)).convert('RGBA')
                        im = im.resize((round(im.width * .75), round(im.height * .75)), Image.LANCZOS)
                        t = io.BytesIO()
                        im.save(t, 'WEBP', quality=62, method=4)
                        x = t.getvalue() if t.tell() < len(x) else x
                    out.writestr(i.filename, x)
            return f, o.getvalue()
    except Exception as e:
        print('as it is:', f, e)
    return f, b


def small(f):
    b = open(f, 'rb').read()
    return f, anim(b, 1, 55, box=200)


def heavy(f):
    n = os.path.getsize(f)
    if not os.path.isfile(f) or os.path.basename(f).startswith(KEEP):
        return False
    if f.endswith('.webp'):
        moving = getattr(Image.open(f), 'n_frames', 1) > 1
        return n > (25000 if moving else 90000)
    return n > (25000 if f.endswith(('.zip', '.svga')) else 90000)


if __name__ == '__main__':
    big = [f for f in sorted(glob.glob('assets/*') + glob.glob('assets/svga/*')) if os.path.isfile(f) and heavy(f)]
    if 'make' in sys.argv:
        at, was, lines = 0, sum(map(os.path.getsize, big)), []
        with ProcessPoolExecutor() as ex, open('pack.bin', 'wb') as out:
            for f, b in ex.map(one, big):
                out.write(b)
                lines.append('%s %d %d' % (f, at, len(b)))
                at += len(b)
        open('pack.txt', 'w').write('\n'.join(lines) + '\n')
        print('pack: %d files, %.1f MB -> %.1f MB' % (len(big), was / 1e6, at / 1e6))
    names = {l.split(' ')[0] for l in open('pack.txt')}
    for f in big:
        if f in names:
            os.remove(f)
        else:
            print('new, stays in the app until the next pack number:', f)
    open('assets/ludo/pack.txt', 'w').write(open('pack.txt').read())
    open('assets/svga/keep.txt', 'w').write('-')
    # the moving emojis stay in the app (used at the tables), in a smaller size
    with ProcessPoolExecutor() as ex:
        for f, b in ex.map(small, glob.glob('assets/noto/*.webp')):
            open(f, 'wb').write(b)
    t = sum(os.path.getsize(f) for f in glob.glob('assets/**/*', recursive=True) if os.path.isfile(f))
    print('left in the app: %.1f MB' % (t / 1e6))

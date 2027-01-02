# Light app (owner 28 Dec): takes the big MOVING pictures out of the app and puts them, unchanged, into one file on GitHub
# (release second-pack-N, N = kPackNo in lib/pack.dart). lib/pack.dart fetches each one the first time somebody looks at it.
# Everything of the first screens, badges, icons and backgrounds stays in the app.
# A picture that an older pack already has stays there, so a phone never fetches it twice: a new pack only holds what is new.
# NEVER delete or change an old second-pack-N: the installed apps and the newer builds read them all.
# usage: pack.py <owner/repo>. Writes pack.bin + pack.txt and "made=1" to $GITHUB_OUTPUT when pack kPackNo is not there yet.
import glob, hashlib, io, os, re, sys, time, urllib.error, urllib.request
from concurrent.futures import ProcessPoolExecutor
from PIL import Image

KEEP = ('home_', 'room_', 'rbtn_', 'nav_', 'seat_', 'coin', 'top', 'still_')


def heavy(f):
    if not os.path.isfile(f) or os.path.basename(f).startswith(KEEP) or os.path.getsize(f) <= 25000:
        return False
    # some moving pictures are called .png (name plates np3_*, family shields)
    return f.endswith(('.zip', '.svga')) or (f.endswith(('.webp', '.png')) and getattr(Image.open(f), 'n_frames', 1) > 1)


def still(f):
    # the first picture of a moving one, small: shows (lib/pack.dart PackPic) while the moving one is on its way
    if not f.startswith(('assets/noto/', 'assets/np3_', 'assets/fam_shield_', 'assets/rf_')):
        return
    im = Image.open(f)
    im.seek(0)
    im = im.convert('RGBA')
    im.thumbnail((192, 192))
    im.save('assets/still_p_%s.webp' % os.path.splitext(os.path.basename(f))[0], 'WEBP', quality=90, alpha_quality=100)


def index_of(repo, n):
    # pack.txt of a release; None = there is no such pack. Any other trouble stops the build: an existing pack must never be made again
    url = 'https://github.com/%s/releases/download/second-pack-%d/pack.txt' % (repo, n)
    for t in range(4):
        try:
            return urllib.request.urlopen(url, timeout=30).read().decode()
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            last = e
        except Exception as e:
            last = e
        time.sleep(3 * (t + 1))
    raise SystemExit('pack %d: %s' % (n, last))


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
    repo = sys.argv[1]
    no = int(re.search(r'const kPackNo = (\d+);', open('lib/pack.dart').read()).group(1))
    have = {}  # (file, check) -> (from, length, pack); the newest pack wins
    now = None
    for n in range(1, no + 1):
        now = index_of(repo, n)
        for l in (now or '').splitlines():
            p = l.split()
            if len(p) == 4:
                have[(p[0], p[3])] = (int(p[1]), int(p[2]), n)
    big = [f for f in sorted(glob.glob('assets/*') + glob.glob('assets/svga/*') + glob.glob('assets/noto/*')) if heavy(f)]
    if now is None:
        at = 0
        with open('pack.bin', 'wb') as out, open('pack.txt', 'w') as t:
            for f in big:
                if (f, same(f)) in have:
                    continue
                b = open(f, 'rb').read()
                out.write(b)
                t.write('%s %d %d %s\n' % (f, at, len(b), same(f)))
                have[(f, same(f))] = (at, len(b), no)
                at += len(b)
        print('pack %d: %.1f MB new' % (no, at / 1e6))
        if os.environ.get('GITHUB_OUTPUT'):
            open(os.environ['GITHUB_OUTPUT'], 'a').write('made=1\n')
    lines, gone = [], 0
    for f in big:
        h = same(f)
        if (f, h) in have:
            still(f)
            os.remove(f)
            lines.append('%s %d %d %s %d\n' % (f, *have[(f, h)][:2], h, have[(f, h)][2]))
            gone += 1
        else:
            print('changed, stays in the app until kPackNo goes up:', f)
    open('assets/pack.txt', 'w').write(''.join(lines))
    # a folder named in pubspec.yaml must not be empty
    for d in ('svga', 'noto'):
        os.makedirs('assets/' + d, exist_ok=True)
        open('assets/%s/keep.txt' % d, 'w').write('-')
    pngs = [f for f in glob.glob('assets/*.png') + glob.glob('assets/f3d/*.png') if os.path.getsize(f) > 4000]
    with ProcessPoolExecutor() as ex:
        won = sum(ex.map(lossless, pngs, chunksize=8))
    t = sum(os.path.getsize(f) for f in glob.glob('assets/**/*', recursive=True) if os.path.isfile(f))
    print('out of the app: %d files; png saved %.1f MB; left in the app: %.1f MB' % (gone, won / 1e6, t / 1e6))

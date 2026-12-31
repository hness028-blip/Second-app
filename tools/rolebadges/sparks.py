# The moving overlays fx_sparkle / fx_embers had a wide band of light across the whole box: around a badge it showed as a
# pale box (owner's screenshot, 31 Dec). Here only the band goes, every spark stays. Usage: python sparks.py assets
import io, os, sys, zipfile
import numpy as np
from PIL import Image, ImageFilter
for k in ('fx_sparkle', 'fx_embers'):
    p = '%s/%s.zip' % (sys.argv[1], k)
    z = zipfile.ZipFile(p); o = io.BytesIO(); big = 0
    with zipfile.ZipFile(o, 'w', zipfile.ZIP_STORED) as w:
        for n in sorted(z.namelist()):
            im = Image.open(io.BytesIO(z.read(n))).convert('RGBA'); a = np.array(im).astype(float)
            al = im.getchannel('A')
            band = al.filter(ImageFilter.MinFilter(25)).filter(ImageFilter.MaxFilter(25)).filter(ImageFilter.GaussianBlur(3))
            q = np.clip(a[..., 3] - np.array(band) * 1.12, 0, 255); q[q < 14] = 0
            a[..., 3] = q; a[q == 0] = 0; big = max(big, q.mean())
            b = io.BytesIO(); Image.fromarray(a.astype('uint8')).save(b, 'PNG', optimize=True); w.writestr(n, b.getvalue())
    was = os.path.getsize(p); open(p, 'wb').write(o.getvalue()); print(k, was, os.path.getsize(p), 'brightest frame', round(big, 2))

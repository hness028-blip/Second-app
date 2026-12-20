"""Turns the luxury gift effect sheets (assets/fx_*.png + .json) into SVGA files
(assets/svga/gift_fx_*.svga): every frame a sprite, played at double speed with
a soft cross-fade between frames so the motion is smooth."""
import io, json, os, sys, zipfile
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = os.path.join(ROOT, 'assets')

def conv(name):
    info = json.load(open(os.path.join(A, name + '.json')))
    sh = Image.open(os.path.join(A, name + '.png')).convert('RGBA')
    n, cols, w, h, fps = info['n'], info['cols'], info['w'], info['h'], info['fps']
    imgs, sprites = {}, []
    N = n * 2
    for k in range(n):
        x, y = (k % cols) * w, (k // cols) * h
        imgs[f'f{k}'] = sh.crop((x, y, x + w, y + h))
        frames = []
        for i in range(N):
            j, half = divmod(i, 2)
            a = 0.0
            if j == k: a = 1.0
            elif half and j + 1 == k: a = 0.5
            frames.append(dict(alpha=a, layout=dict(x=0, y=0, width=w, height=h),
                               transform=dict(a=1, b=0, c=0, d=1, tx=0, ty=0)))
        sprites.append(dict(imageKey=f'f{k}', frames=frames))
    spec = dict(ver='1.1.0', movie=dict(viewBox=dict(width=w, height=h), fps=fps * 2, frames=N),
                images={k: k for k in imgs}, sprites=sprites)
    out = os.path.join(A, 'svga', 'gift_' + name + '.svga')
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('movie.spec', json.dumps(spec, separators=(',', ':')))
        for k, im in imgs.items():
            b = io.BytesIO(); im.quantize(256, method=Image.Quantize.FASTOCTREE).save(b, 'PNG'); z.writestr(k + '.png', b.getvalue())

for nm in sys.argv[1:] or ['fx_hearts', 'fx_chest', 'fx_lion', 'fx_lion_ice', 'fx_car_gold', 'fx_car_ruby', 'fx_chariot_gold']:
    conv(nm); print('made', nm)

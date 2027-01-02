# The three things that fall over Home when the app opens: gold star, pair of balloons, party popper. Our own 3D art.
# python (with bpy, numpy, pillow) art.py OUT_DIR [samples]   -> home_fall_star / _balloons / _popper .webp
import math, os, random, sys
import bpy
from mathutils import Vector
from PIL import Image
OUT = sys.argv[1]; SPP = int(sys.argv[2]) if len(sys.argv) > 2 else 96
os.makedirs(OUT, exist_ok=True)
S = bpy.context

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = SPP; s.cycles.use_denoising = False
    s.render.film_transparent = True; s.render.resolution_x = s.render.resolution_y = 480
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True
    n = w.node_tree.nodes; l = w.node_tree.links
    # studio: bright above, warm below, so metal has something to mirror
    tc = n.new('ShaderNodeTexCoord'); r = n.new('ShaderNodeValToRGB')
    mix = n.new('ShaderNodeVectorMath'); mix.operation = 'DOT_PRODUCT'; mix.inputs[1].default_value = (-.55, 0, .83); l.new(tc.outputs['Generated'], mix.inputs[0])  # light comes from the upper left
    m = n.new('ShaderNodeMapRange'); m.inputs['From Min'].default_value = -1; l.new(mix.outputs['Value'], m.inputs['Value']); l.new(m.outputs[0], r.inputs[0])
    e = r.color_ramp.elements; e[0].color = (.16, .05, .01, 1); e[1].color = (1.9, 1.8, 1.5, 1)
    x = e.new(.3); x.color = (.5, .26, .1, 1); x = e.new(.5); x.color = (1, .82, .55, 1); x = e.new(.68); x.color = (1.6, 1.45, 1.1, 1)
    l.new(r.outputs[0], n['Background'].inputs[0]); n['Background'].inputs[1].default_value = .9
    for loc, size, p in [((-3, -5, 5), 2.2, 420), ((4, -4, 1), 1.6, 120), ((0, -3, -5), 3, 60)]:
        d = bpy.data.lights.new('a', 'AREA'); d.size = size; d.energy = p
        o = bpy.data.objects.new('a', d); o.location = loc; o.rotation_euler = (-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); s.collection.objects.link(o)
    c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.ortho_scale = 4; o = bpy.data.objects.new('c', c)
    o.location = (0, -10, 0); o.rotation_euler = (math.pi / 2, 0, 0); s.collection.objects.link(o); s.camera = o

def mat(col, metal=0., rough=.25, coat=0., emit=0.):
    m = bpy.data.materials.new('m'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Metallic'].default_value = metal; b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat
    if emit: b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = emit
    return m
gold = lambda r=.2: mat((1, .62, .15), 1, r)
red = lambda: mat((.85, .03, .01), 0, .18, .8, .05)
orange = lambda: mat((1, .17, .02), 0, .25, .6, .15)

def mesh(v, f, mats, smooth=False, idx=None):
    me = bpy.data.meshes.new('x'); me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new('x', me); bpy.context.scene.collection.objects.link(o)
    for m in (mats if isinstance(mats, list) else [mats]): me.materials.append(m)
    for i, p in enumerate(me.polygons):
        p.use_smooth = smooth
        if idx: p.material_index = idx[i]
    return o

def mod(o, kind, **k):
    m = o.modifiers.new(kind, kind)
    for a, b in k.items(): setattr(m, a, b)
    return o

def ribbon(a, b, turns, width, m, amp=.16, seed=0):
    """a curled paper streamer from a to b in the picture plane"""
    a, b = Vector(a), Vector(b); d = b - a; side = Vector((-d.z, 0, d.x)).normalized(); N = 40; v = []
    for i in range(N + 1):
        t = i / N; ang = turns * 2 * math.pi * t + seed
        p = a + d * t + side * math.sin(ang) * amp * (.4 + .6 * t); w = Vector((side.x * math.cos(ang * .8), math.sin(ang * .8) * .9, side.z * math.cos(ang * .8))) * width * (1 - .25 * t) + d.normalized() * width * .25
        v += [p - w, p + w]
    o = mesh(v, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(N)], m, True)
    return mod(o, 'SOLIDIFY', thickness=.03)

def bit(p, s, m, r):
    o = mesh([(-s, 0, -s * .6), (s, 0, -s * .6), (s * .8, .05, s * .6), (-s * 1.1, -.05, s * .6)], [(0, 1, 2, 3)], m)
    o.location = p; o.rotation_euler = (r.uniform(-.7, .7), r.uniform(0, 3), r.uniform(-.7, .7)); mod(o, 'SOLIDIFY', thickness=.03)

def star(R, r, h, m, loc=(0, 0, 0), rot=0., n=5, bev=.05):
    pts = [(math.sin(math.pi * i / n + rot) * (R if i % 2 == 0 else r), math.cos(math.pi * i / n + rot) * (R if i % 2 == 0 else r)) for i in range(2 * n)]
    v = [(x, 0, z) for x, z in pts] + [(0, -h, 0), (0, h, 0)]; f = []
    for i in range(2 * n):
        j = (i + 1) % (2 * n); f += [(i, j, 2 * n), (j, i, 2 * n + 1)]
    o = mesh(v, f, m); o.location = loc
    if bev: mod(o, 'BEVEL', width=bev, segments=3, limit_method='ANGLE', angle_limit=.2)
    return o

def lathe(prof, mats, band=None, seg=64):
    """prof: (radius, z) from top to bottom; band(i) = which material the ring i has"""
    v = []; f = []; idx = []
    for r, z in prof: v += [(r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z) for k in range(seg)]
    for i in range(len(prof) - 1):
        for k in range(seg):
            f.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k)); idx.append(band(i) if band else 0)
    return mesh(v, f, mats, True, idx)

def line(pts, w, m):
    c = bpy.data.curves.new('l', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = w; s = c.splines.new('NURBS'); s.points.add(len(pts) - 1); s.use_endpoint_u = True; s.order_u = 4
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    o = bpy.data.objects.new('l', c); c.materials.append(m); bpy.context.scene.collection.objects.link(o)

def shoot(name, size):
    p = f'{OUT}/{name}.png'; bpy.context.scene.render.filepath = p; bpy.ops.render.render(write_still=True)
    im = Image.open(p).convert('RGBA'); im = im.crop(im.getchannel('A').point(lambda a: 255 if a > 8 else 0).getbbox())
    im.thumbnail((size, size), Image.LANCZOS); im.save(f'{OUT}/{name}.webp', quality=92, method=6); print(name, im.size, os.path.getsize(f'{OUT}/{name}.webp'))

def do_star():
    reset(); r = random.Random(4); G, R, O = gold(.25), red(), orange()
    star(1.5, .74, .6, gold(.2), rot=.12, bev=.035)
    for a, b, t, w, m, k in [((-.75, .3, .95), (-1.5, .3, 1.55), .7, .13, O, 0), ((.55, .3, 1.0), (.95, .3, 1.7), .8, .11, G, 1), ((.95, .3, .55), (1.75, .3, .75), .8, .12, R, 2),
                             ((-.95, .3, -.35), (-1.55, .3, -1.25), .8, .13, O, 3), ((.75, .3, -.8), (.95, .3, -1.75), .9, .12, R, 1), ((1.0, .3, -.35), (1.7, .3, -.5), .5, .1, G, 2)]: ribbon(a, b, t, w, m, seed=k)
    for p in [(-1.6, 0, .35), (-.35, 0, 1.55), (.1, 0, 1.75), (1.5, 0, 1.3), (-.35, 0, -1.55), (1.65, 0, .1), (-1.2, 0, -1.6)]: bit(p, r.uniform(.07, .12), r.choice([G, O, R]), r)
    shoot('home_fall_star', 168)

def balloon(loc, s, m, tilt):
    prof = []
    for i in range(49):
        t = math.pi * i / 48; z = math.cos(t); k = 1 - .16 * max(0, -z) ** 1.5 * 1.2
        prof.append((max(.001, math.sin(t) * k * .9), z if z > 0 else z * 1.16))
    o = lathe(prof, m); kn = lathe([(.03, -1.13), (.05, -1.18), (.15, -1.3), (.12, -1.32), (.001, -1.3)], m, seg=24)
    for q in (o, kn): q.scale = (s, s, s); q.location = loc; q.rotation_euler = (0, tilt, 0)

def do_balloons():
    reset(); th = gold(.35)
    balloon((-.42, 0, .55), 1.05, gold(.2), .05); balloon((.72, .9, .5), .84, red(), -.14)
    line([(-.49, 0, -.82), (-.42, 0, -1.15), (-.58, 0, -1.5), (-.38, 0, -1.95)], .022, th)
    line([(.87, .5, -.58), (.72, .3, -.95), (.3, .2, -1.2), (.15, .1, -1.55), (-.2, 0, -1.9)], .02, th)
    shoot('home_fall_balloons', 168)

def do_popper():
    reset(); r = random.Random(2); G, R = gold(.3), red(); inner = mat((.75, .03, .01), 0, .4, 0, .15)
    L = 2.3; N = 46; prof = [(.10 + .68 * (1 - i / N), 1 - L * i / N) for i in range(N + 1)]
    prof = [(.70, .9), (.74, 1.03), (.82, 1.05), (.845, 1.0), (.80, .95)] + prof[2:] + [(.06, 1 - L - .05), (.001, 1 - L - .06)]
    def band(i):
        z = (prof[i][1] + prof[i + 1][1]) / 2
        return 0 if z > .12 else 1 if z > -.38 else 0 if z > -.82 else 1
    inn = lathe([(.74, 1.02), (.2, -.6), (.001, -.7)], inner); body = lathe(prof, [G, R], band)
    parts = [body, inn]
    rot = (math.radians(38), math.radians(40), 0)  # mouth up right and a little towards us
    from mathutils import Euler
    M = Euler((math.radians(26), 0, 0)).to_matrix(); T = Euler((0, math.radians(42), 0)).to_matrix(); Q = (T @ M).to_euler()
    for o in parts: o.rotation_euler = Q; o.location = (-.45, 0, -.4)
    c = Vector((-.45, 0, -.4)) + Q.to_matrix() @ Vector((0, 0, .9))
    for k, (ang, ln) in enumerate([(-8, 1.05), (14, 1.3), (36, 1.0), (58, 1.3), (80, 1.0)]):
        a = math.radians(ang); d = Vector((math.sin(a), 0, math.cos(a))); s = Vector((c.x, c.y - .2, c.z))
        n = Vector((d.z, 0, -d.x)) * (.18 if k % 2 else -.15)
        line([s, s + d * ln * .35 + n, s + d * ln * .7 - n * .5, s + d * ln], .035, [G, R, G, R, G][k])
    for p, s in [((1.55, 0, 1.35), .26), ((-1.15, 0, 1.0), .22), ((-.35, 0, 1.55), .15), ((1.25, 0, -.35), .18), ((.7, 0, -1.0), .13)]: star(s, s * .3, s * .3, [G, orange()][s < .2], p, n=4, bev=0)
    for p in [(.45, 0, 1.75), (1.75, 0, .75), (1.0, 0, 1.75), (1.7, 0, .2)]: bit(p, .09, r.choice([G, R]), r)
    shoot('home_fall_popper', 168)

do_star(); do_balloons(); do_popper()

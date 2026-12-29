import sys,os; sys.path.insert(0,'/tmp/b'); import d3; from lib import *
a,b=int(sys.argv[1]),int(sys.argv[2])
for k in sys.argv[3:]:
    reset(768,10); s=bpy.context.scene; s.render.threads_mode='FIXED'; s.render.threads=1; getattr(d3,k)(); os.makedirs(f'/tmp/b/seq2/{k}',exist_ok=True)
    for i in range(a,b):
        p=f'/tmp/b/seq2/{k}/{i:03d}.png'
        if not os.path.exists(p): anim(i/32); render(p)

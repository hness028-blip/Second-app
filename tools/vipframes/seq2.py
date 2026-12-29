import sys,os; sys.path.insert(0,'/tmp/b'); import d2; from lib import *
k,a,b=sys.argv[1],int(sys.argv[2]),int(sys.argv[3])
reset(768,14); bpy.context.scene.render.threads_mode='FIXED'; bpy.context.scene.render.threads=1
getattr(d2,k)(); os.makedirs(f'seq2/{k}',exist_ok=True)
for i in range(a,b): anim(i/32); render(f'/tmp/b/seq2/{k}/{i:03d}.png')

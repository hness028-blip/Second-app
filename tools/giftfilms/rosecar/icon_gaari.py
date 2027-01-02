import sys;sys.path.insert(0,'/tmp/g')
from lib import *
import m_gaari as m
from PIL import Image
S=reset(40);S.render.resolution_x=972;S.render.resolution_y=2160;go=m.build();go(1.0)
car=next(o for o in bpy.data.objects if o.name.startswith('CAR'));keep=set(allof(car))
for o in bpy.data.objects:
    if o.type!='LIGHT' and o not in keep:o.hide_render=True
    if o.instance_type=='COLLECTION':o.instance_type='NONE'
S.render.filepath='/tmp/g/ic_raw.png';bpy.ops.render.render(write_still=True)
a=Image.open('/tmp/g/ic_raw.png').convert('RGBA');c=a.crop(a.getchannel('A').point(lambda v:255*(v>10)).getbbox());h=int(max(c.size)*1.04);o=Image.new('RGBA',(h,h));o.paste(c,((h-c.width)//2,(h-c.height)//2))
o.resize((400,400),1).save('/tmp/g/out/ga_rosecar.png',optimize=True);o.resize((200,200),1).save('/tmp/g/out/still_g_ga_rosecar.webp',quality=90)
b=Image.new('RGBA',(400,400),(40,24,60,255));b.alpha_composite(o.resize((400,400),1));b.save('/tmp/g/ic_see.png')

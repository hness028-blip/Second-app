from PIL import Image
im=Image.open('/mnt/user-data/uploads/a61825fc-6112.png').convert('RGB')
N=['feather','star','clover','bell','cat','moon','diamond','rose','orb','shell','lamp']
cx=[148,408,670,930]; ys=[(1612,1732),(1846,1978),(2094,2222)]
o=Image.new('RGB',(4*480,3*420))
import os;os.makedirs('c',exist_ok=True)
for i,n in enumerate(N):
    x=cx[i%4];a,b=ys[i//4];c=im.crop((x-76,a,x+76,b));c.save(f'c/{n}.png');o.paste(c.resize((608//1*3//4,(b-a)*3),0),(i%4*480,i//4*420))
    print(n,c.getpixel((75,2)),c.getpixel((3,60)),c.getpixel((75,b-a-2)))
o.save('c.png')

# out_old/vipN (relabel.py) -> assets/frame_pulse_vipxN.zip + .png
import io,zipfile
from PIL import Image
A='/home/user/second-app/assets/'
for i in range(1,9):
    b=0
    with zipfile.ZipFile(f'{A}frame_pulse_vipx{i}.zip','w',zipfile.ZIP_STORED) as z:
        for j in range(32):
            o=io.BytesIO(); Image.open(f'/tmp/b/out_old/vip{i}/{j:03d}.png').save(o,'WEBP',quality=93,alpha_quality=95,method=4); z.writestr(zipfile.ZipInfo(f'{j:03d}.webp',(2026,12,29,0,0,0)),o.getvalue()); b+=o.tell()
    Image.open(f'/tmp/b/out_old/vip{i}/000.png').resize((320,320),Image.LANCZOS).save(f'{A}frame_pulse_vipx{i}.png',optimize=True); print(i,round(b/1e6,2),'MB')

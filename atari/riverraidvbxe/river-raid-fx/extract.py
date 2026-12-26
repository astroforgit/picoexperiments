"""Decode the supplied PM graphics at their actual horizontal sizes."""
import subprocess
from pathlib import Path
from PIL import Image
subprocess.run(['mads','rr.asm','-o:original.bin'],check=True)
rom=Path('original.bin').read_bytes()
assert len(rom)==8192
masks={}
for i in [7,8,9,*range(23,32),*range(39,48)]:
    if i<10:
        p=int.from_bytes(rom[0x1acd+i*2:0x1acf+i*2],'little')-0xa000
        rows=rom[p:p+14]
        scale=2
    else:
        f=i%16
        p=0x1900+rom[0x1b40+i-16]
        rows=rom[p:p+1+rom[0x1b60+f]][::-1]
        scale=2*(1+rom[0x1ba2+f])
    im=Image.new('L',(8*scale,len(rows)))
    im.putdata([255 if v&(128>>x) else 0 for v in rows for x in range(8) for _ in range(scale)])
    masks[i]=im
sheet=Image.new('L',(320,125))
for j,im in enumerate(masks.values()):sheet.paste(im,(64*(j%5),25*(j//5)))
sheet.resize((960,375),Image.Resampling.NEAREST).save('original-pm.png')

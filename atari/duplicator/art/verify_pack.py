"""Run CODE's asset packer on a temporary copy, leaving the game's gen/ alone."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess,sys,shutil
from PIL import Image
art=Path(__file__).resolve().parent
with TemporaryDirectory(dir=art) as tmp:
    root=Path(tmp)
    shutil.copytree(art.parent/'tools',root/'tools')
    shutil.copy(art.parent/'duplicator.txt',root)
    shutil.copytree(art/'tiles',root/'art/tiles')
    for f in ('title.png','panel.png','spec.py'):
        shutil.copy(art/f,root/'art')
    subprocess.run([sys.executable,'tools/make_data.py'],cwd=root,check=True)
    data=(root/'gen/panel.bin').read_bytes()
    assert len(data)==960 and all(not any(data[y*40+x:y*40+x+6]) for y in range(8,16) for x in (11,29))
    data=(root/'gen/title.bin').read_bytes()
    assert len(data)==0x1e00
    total=sum((root/'gen'/(name+'.bin')).stat().st_size for name in ('tiles','tileflags','tilekinds','sprites','things'))
    print('Graphics bytes:',total,'free:',8192-total)
    assert total<=8192, 'over $b000'
    pal=[tuple(int(w[i:i+2],16) for i in (0,2,4)) for l in (root/'tools/pal_colours.txt').read_text().splitlines() if not l.startswith('#') for w in l.split()]
    im=Image.new('RGB',(160,120))
    for y in range(120):
        for x in range(160):
            idx=data[40*y+x//4+16*(y>=102)]>>(6-2*(x%4))&3
            im.putpixel((x,y),pal[data[0x1300+120*idx+y]//2])
    im.resize((640,240),0).save(art/'title-pal.png')
    print('Packed panel digit areas clear. Reconstructed PAL poster from title.bin.')
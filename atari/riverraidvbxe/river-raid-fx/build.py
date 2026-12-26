from PIL import Image,ImageFilter
from pathlib import Path
import subprocess as sp
import numpy as np
from extract import masks
frames={}
def add(i,name,fw,fh,w,h,n=0,mirror=False):
    im=Image.open('art/'+name+'.png').convert('RGBA')
    x=n*fw%im.width
    y=n*fw//im.width*fh
    im=im.crop((x,y,x+fw,y+fh)).resize((w,h),Image.Resampling.LANCZOS)
    if mirror: im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    frames[i]=im.filter(ImageFilter.UnsharpMask(0.8,130,2))
for n in range(4): add(10+n,'wasp',32,16,16,11,n,n>=2)
for n in range(3): add(7+n,'kestrel',32,32,18,16,[0,2,1][n])
for n in range(2,7):add(n,'burst',32,32,16,14,7-n)
for off in (0,16):
    for i in range(7,16):
        name,fw,fh,w,h,n={
          7:('wasp',32,16,18,8,1),12:('decor1',32,32,16,20,0),
          13:('strider',40,24,32,10,1),14:('gate',96,32,64,20,0),
          15:('nectar',24,40,16,24,0)}.get(i,('moth',32,24,18,12,i%2))
        add(16+off+i,name,fw,fh,w,h,n,bool(off))
# Use generated master cutouts for the barge, boat and tank.
master=Image.open('art/atlas.png').convert('RGBA')
for f,box in [(13,(420,35,830,375)),(15,(450,400,810,810)),(12,(845,410,1240,798))]:
    obj=master.crop(box)
    obj=obj.crop(obj.getchannel('A').point(lambda a:255 if a>110 else 0).getbbox())
    art=obj.resize(frames[16+f].size,Image.Resampling.LANCZOS).filter(ImageFilter.UnsharpMask(1,140,2))
    frames[16+f]=art
    frames[32+f]=art.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
for i,mask in masks.items():
    im=frames[i]
    back=Image.new('RGBA',im.size)
    back.paste((12,24,48,255),(0,(im.height-mask.height)//2),mask)
    back.alpha_composite(im)
    frames[i]=back
colors=[p[:3] for im in frames.values() for p in im.getdata() if p[3]>=85]
rgb=Image.new('RGB',(len(colors),1))
rgb.putdata(colors)
pal=rgb.quantize(255)
Path('pal.bin').write_bytes(bytes([0]+pal.getpalette()[:765:3]+[0]+pal.getpalette()[1:765:3]+[0]+pal.getpalette()[2:765:3]))
data=bytearray()
tables=[bytearray(48) for _ in range(4)]
for i,im in frames.items():
    for t,b in zip(tables,[len(data)%256,len(data)//256,im.width-1,im.height-1]):t[i]=b
    indices=np.array(im.convert('RGB').quantize(palette=pal,dither=0))
    data.extend(np.where(np.array(im)[:,:,3]>=85,indices+1,0).astype('uint8').tobytes())
assert len(data)<=12288
Path('sprites.bin').write_bytes(data.ljust(12288,b'\0'))
Path('tables.bin').write_bytes(b''.join(tables))
src=Path('rr.asm').read_text()
for addr,old,new in [('B414','$84','$96'),('B42A','$20','$28'),('AFD4','$D6','$C8')]:
    src=''.join(line.replace(old,new) if '; $'+addr+' ' in line else line for line in src.splitlines(True))
src=src.replace('    ldx #$03                             ; $A02E  A2 03\n    stx SKCTL                            ; $A030  8E 0F D2','    jsr bootfx\n    nop\n    nop')
assert "jsr bootfx" in src
assert src.count('jmp XITVBV')==3
Path('game.asm').write_text(src.replace('opt h-','opt h+').replace('jmp XITVBV','jmp overlay',1))
sp.run(['mads','fx.asm','-o:river-vbxe.xex','-t:fx.lab'],check=True)

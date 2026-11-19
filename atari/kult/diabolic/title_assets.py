"""Convert the title illustration to a native 256x192 monochrome ANTIC F screen."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
ROOT=Path(__file__).resolve().parent
ALPHABET=' ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-/.:+>'
CODES={c:i for i,c in enumerate(ALPHABET)}
def text(s):return bytes(CODES[c] for c in s)
def record(row,s,column=None):
    column=(32-len(s))//2 if column is None else column
    address=0x8000+row*256+column
    return bytes([address&255,address>>8,len(s)])+text(s)
def install(ram,write_files=False):
    from assets import rle
    font=bytearray(len(ALPHABET)*8)
    small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',9)
    for c,code in CODES.items():
        glyph=Image.new('1',(8,8));ImageDraw.Draw(glyph).text((1,-2),c,font=small,fill=1)
        font[code*8:code*8+8]=glyph.tobytes()
    im=Image.open(ROOT/'art/into-the-dark-title.png').convert('L').resize((256,176),Image.Resampling.LANCZOS).point(lambda v:255 if v>=115 else 0,'1')
    raw=im.tobytes()+bytes(512)
    encoded=rle(raw)
    assert len(encoded)<=0xce00-0xc362
    ram[0xc362:0xd000]=encoded+bytes(0xd000-0xc362-len(encoded))
    ram[0xd800:0xd800+len(font)]=font
    pages=[
      [(13,'NEW GAME',2),(15,'OPTIONS',2),(17,'CREDITS',2),(22,'W/S SELECT  ENTER GO',None),(23,'FIRE GO / ESC BACK',None)],
      [(10,'OPTIONS',None),(12,'SOUND EFFECTS',None),(13,'DIFFICULTY',5),(14,'MOVE / JOYSTICK',None),(15,'SELECT ITEM / TAB',None),(16,'WEAPON / SINGLE FIRE',None),(17,'ITEM / DOUBLE FIRE',None),(18,'TIME / Z X C',None),(19,'SHIELD SPACE / BOMB SHIFT',None),(21,'BACK',None)],
      [(10,'CREDITS',None),(12,'GAME BY ASTROFOR',None),(15,'SPIRITUAL SUCCESSOR TO',None),(17,'KULT BY ASF',None),(19,'THANK YOU FOR PLAYING',None),(21,'BACK',None)]]
    at=0xd800+len(font)
    pointers=[]
    for index,page in enumerate(pages):
        destination=0xc309 if index==0 else at
        pointers.append(destination)
        data=b''.join(record(*row) for row in page)+b'\xff'
        ram[destination:destination+len(data)]=data
        if index==0:assert destination+len(data)<=0xc35f
        else:at+=len(data)
    # The short main-menu records reuse the retired display initializer.
    assert at<=0xdac0,hex(at)
    ram[0xc0f1:0xc0f7]=bytes(a&255 for a in pointers)+bytes(a>>8 for a in pointers)
    display=bytes([0x70]*3+[0x4f,0,0x80]+[0x0f]*127+[0x4f,0,0x90]+[0x0f]*63+[0x41,0x10,0xc0])
    ram[0xc010:0xc010+len(display)]=display
    if write_files:
        (ROOT/'title-art.bin').write_bytes(raw)
        out=Image.frombytes('1',(256,192),raw)
        for row,s,col in pages[0]:
            col=(32-len(s))//2 if col is None else col
            for i,c in enumerate(s):out.paste(Image.frombytes('1',(8,8),bytes(font[CODES[c]*8:CODES[c]*8+8])),((col+i)*8,row*8))
        out.resize((768,576),Image.Resampling.NEAREST).save(ROOT/'title-preview.png')

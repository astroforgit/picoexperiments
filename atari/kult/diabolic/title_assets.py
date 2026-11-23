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
def banner_line(s,color=0):
    """16 centred screen bytes for the top-band banner (ANTIC mode 6)."""
    left=(16-len(s))//2
    return bytes([0]*left+[CODES[c]|(color if c!=' ' else 0) for c in s]+[0]*(16-left-len(s)))
def install_banner(ram):
    """Banner lines share their blank edges, then the 10-byte band template."""
    assert all(b==0 for b in ram[0xda8c:0xdac0]),'title text grew into the banner area'
    warn,sector,ready=banner_line('WARNING',0x40),banner_line('SECTOR 1',0x40),banner_line('GET READY')
    assert warn[12:]==sector[:4]==bytes(4) and sector[13:]==ready[:3]==bytes(3)
    ram[0xda8c:0xda9c]=warn;ram[0xda98:0xdaa8]=sector;ram[0xdaa5:0xdab5]=ready
    ram[0xdab5:0xdabf]=bytes([0x20,0x46,0x98,0xda,0x46,0xa5,0xda,0x01,0x14,0x60])
    assert bytes(ram[0xdab5:0xdabf])[7:]==bytes([1,0x14,0x60])
MAIN_TEXT=0x5100 # main-menu records, retired enemy slot 3
NAME_TEXT=0x5150 # name-entry page text, end of slot 3
# Starting high-score table (scores.asm): name, score.
HIGH_SCORES=[('ATARITECA',3552),('ZBYTI',2500),('ASTROFOR',2000),('GENERAL',1500),('LENIWIEC',1000)]
def scores_data():
    """scores.asm include (page texts as records) and the initial 70-byte table."""
    def records(rows):return b''.join(record(r,s) for r,s in rows)+b'\xff'
    table=b''
    for name,score in HIGH_SCORES:
        assert len(name)<=10 and score<10**8
        table+=text(name.ljust(10))+bytes.fromhex(f'{score:08d}')
    # The table-page text sits with scores.asm's tables; the name-page text
    # goes in the free end of slot 3, after the main-menu records.
    name_text=records([(10,'NEW HIGH SCORE'),(17,'ENTER YOUR NAME'),(21,'DONE')])
    inc='TableText dta '+','.join(str(b) for b in records([(10,'HIGH SCORES'),(21,'BACK')]))+'\n'
    inc+=f'NameText2=${NAME_TEXT:04X}\n'
    return inc,table,name_text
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
      [(13,'NEW GAME',1),(15,'OPTIONS',1),(17,'CREDITS',1),(19,'HIGH SCORE',1),(22,'GAME BY ASTROFOR',None),(23,'V1.0.2',None)],
      [(10,'OPTIONS',None),(12,'SOUND EFFECTS',None),(13,'DIFFICULTY',5),(14,'MOVE / JOYSTICK',None),(15,'ITEM TAB / 1 2 3',None),(16,'WEAPON / FIRE CLICK',None),(17,'USE ITEM / FIRE 2',None),(18,'TIME / Z X C',None),(19,'SHIELD SPACE / BOMB SHIFT',None),(21,'BACK',None)],
      [(10,'CREDITS',None),(12,'GAME BY ASTROFOR',None),(15,'SPIRITUAL SUCCESSOR TO',None),(17,'KULT BY ASF',None),(19,'THANK YOU FOR PLAYING',None),(21,'BACK',None)]]
    at=0xd800+len(font)
    pointers=[]
    for index,page in enumerate(pages):
        destination=MAIN_TEXT if index==0 else at
        pointers.append(destination)
        data=b''.join(record(*row) for row in page)+b'\xff'
        ram[destination:destination+len(data)]=data
        if index==0:assert destination+len(data)<=NAME_TEXT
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

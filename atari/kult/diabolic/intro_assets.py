"""Illustrated intro for a standard Atari (intro.asm), placed before the game in the XEX.

Pictures: ../intro-story/01..08 PNGs, cropped to 1.6:1, scaled to 320x160 and
thresholded to one bit (scratchboard art keeps its lines; dithering only adds
noise). Below each picture are four 40-column text lines in the OS font.
The XEX order is: data, code, INIT Setup, then per picture its 6,416-byte
segment and INIT Show, and finally INIT Finish. Picture k loads into buffer
k%2 while the other one is on screen.
"""
import struct
from pathlib import Path
from PIL import Image,ImageOps
ROOT=Path(__file__).resolve().parent
STORY=ROOT.parent/'intro-story'
CODE=0x7000;CAPTIONS=0x7200;DL_A=0x7740;DL_B=0x7800 # ANTIC lists can't cross 1 KB
BUFFERS=(0x3000,0x5000) # lines 0-101 here, 102-159 at +$1000 (no 4 KB crossing)
# Dialogue from intro-story/STORYBOARD.md, at most 36 characters per line.
CAPTIONS_TEXT=[
 ["On TV, Bimbaj's black-metal band","sings of saving Earth from aliens.","The general has an idea...","FIRE: Next     RIGHT or ESC: Skip"],
 ['GENERAL: "Bring Bimbaj here."','SOLDIER: "Sir, it is only a song.','He is an artist!"','GENERAL: "I know. Follow the order."'],
 ['A puzzled Bimbaj is escorted','through the gate of the base.','','BIMBAJ: "Why did you bring me here?"'],
 ['GENERAL: "Szeregowy Bimbaj!','Your mission is to save the Earth.','You will fly our new two-engine','space jet."'],
 ['BIMBAJ: "I am an artist! I cannot fly','a jet. I have no driving licence!"','GENERAL: "I know. You are an elephant.','You will go anyway. That\'s an order."'],
 ['In the hangar the general reveals','the sharp-nosed two-engine jet.','It bears the number 666.',''],
 ['In a pilot helmet Bimbaj grips','the controls. His own trunk','replaces the oxygen hose.',''],
 ['The jet lifts off with Bimbaj aboard.','The general, the soldiers and the','band watch from below.','            INTO THE DARK'],
]
def picture(path):
    im=Image.open(path).convert('L');w,h=im.size;cw=int(h*1.6);x0=(w-cw)//2
    im=im.crop((x0,0,x0+cw,h)).resize((320,160),Image.Resampling.LANCZOS)
    return ImageOps.autocontrast(im,cutoff=1).point(lambda v:255 if v>=110 else 0,'1')
def screen_codes(text):
    out=bytearray()
    for c in text:
        a=ord(c);assert 32<=a<128,c
        out.append(a-32 if a<96 else a)
    return bytes(out)
def captions():
    data=bytearray()
    for lines in CAPTIONS_TEXT:
        assert len(lines)==4
        for line in lines:
            assert len(line)<=38,line
            data+=screen_codes(('  '+line).ljust(40))
    return bytes(data)
def display_list(buffer,dl):
    data=bytes([0x70]*3)+bytes([0x4f])+struct.pack('<H',buffer)+bytes([0x0f]*101)
    data+=bytes([0x4f])+struct.pack('<H',buffer+0x1000)+bytes([0x0f]*57)
    data+=bytes([0x42])+struct.pack('<H',CAPTIONS)+bytes([2]*3)+bytes([0x41])+struct.pack('<H',dl)
    assert len(data)==176 and data[167]==0x42
    return data
def buffer_bytes(im):
    raw=im.tobytes();assert len(raw)==6400
    return raw[:102*40]+bytes(16)+raw[102*40:]
def segment(start,data):return struct.pack('<HH',start,start+len(data)-1)+data
def init(address):return segment(0x2E2,struct.pack('<H',address))
def build(code):
    """intro.asm binary -> XEX bytes (with $FFFF header) to put before the game."""
    assert len(code)<=CAPTIONS-CODE
    pictures=sorted(STORY.glob('0*.png'));assert len(pictures)==8
    out=b'\xff\xff'+segment(CAPTIONS,captions())+segment(DL_A,display_list(BUFFERS[0],DL_A).ljust(DL_B-DL_A,b'\0')+display_list(BUFFERS[1],DL_B))
    assert DL_A//1024==(DL_A+175)//1024 and DL_B//1024==(DL_B+175)//1024
    out+=segment(CODE,code)+init(CODE)
    for k,path in enumerate(pictures):
        out+=segment(BUFFERS[k%2],buffer_bytes(picture(path)))+init(CODE+3)
    return out+init(CODE+6)
def preview(path):
    """All eight screens as the Atari shows them (2x), for review."""
    from PIL import ImageDraw
    sheet=Image.new('L',(640*2,384*4))
    for k,p in enumerate(sorted(STORY.glob('0*.png'))):
        screen=Image.new('L',(320,192));screen.paste(picture(p).convert('L'),(0,0))
        d=ImageDraw.Draw(screen)
        for i,line in enumerate(CAPTIONS_TEXT[k]):d.text((16,161+i*8),line,fill=200)
        sheet.paste(screen.resize((640,384),Image.NEAREST),((k%2)*640,(k//2)*384))
    sheet.save(path)

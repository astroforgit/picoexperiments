"""Three equal 84x16 ability panels, occupying the retired 24-line HUD band."""
from PIL import Image,ImageDraw,ImageFont
from hud_art import packed

def install(ram):
    im=Image.new('1',(256,16));d=ImageDraw.Draw(im)
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',8)
    for x,label in [(1,'TIME'),(86,'SHIELD'),(171,'BOMB')]:
        d.rectangle((x,0,x+83,15),outline=1)
        d.text((x+16,3),label,font=font,fill=1)
    d.ellipse((5,4,13,11),outline=1);d.line((9,5,9,8,11,8),fill=1)
    d.polygon([(90,4),(98,4),(98,9),(94,12),(90,9)],outline=1)
    d.ellipse((176,6,183,12),outline=1);d.line((181,6,181,3,184,3),fill=1)
    ram[0x4c50:0x4e50]=packed(im)
    ram[0x4e50:0x4e75]=bytes(0x25)
    # Four blank scanlines above/below sixteen hires bitmap rows: same sky timing.
    for dl in (0x6001,0x61c3):
        target=dl+26
        data=bytes([0x30,0x4f,0x50,0x4c]+[0x0f]*15+[0x30,0x01,target&255,target>>8])
        ram[dl:dl+len(data)]=data

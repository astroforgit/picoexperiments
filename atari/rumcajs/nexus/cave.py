"""Turn the cave painting into the cartridge's masonry faces and ledge caps."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
# Existing solid tile slots for the full 32x24 painted wall repeat.
WALL = ((150,151,152,153),
        (182,183,168,169),
        (110,111,126,127))
FILL = (69,184,185,186,166,167,109,107,125)
CAP = (123,108,124)

def cave_tiles():
    source = Image.open(ROOT/'sprites/cave-masonry.png').convert('RGB')
    # Four staggered courses in 24 pixels leave each stone readable on an 8px grid.
    palette = bytes.fromhex('292229 393540 414b61 505970 646d80 80838c 999591 b9ada0 d5bd9b e8d3ad 5f593e 888046 554133 765139 aa7645 d69d4c')
    swatch = Image.new('P',(1,1))
    swatch.putpalette(palette + palette[:3]*240)
    painting = source.resize((32,24),Image.Resampling.LANCZOS).quantize(
        palette=swatch,dither=Image.Dither.NONE)
    tiles = {}
    def crop(i,x,y):
        tiles[i]=painting.crop((x,y,x+8,y+8))
    for row,ids in enumerate(WALL):
        for col,i in enumerate(ids):
            crop(i,col*8,row*8)
    for j,i in enumerate(FILL):
        crop(i,8*(j%4),8*(j//4))
    light=max(range(16),key=lambda n:sum(painting.getpalette()[3*n:3*n+3]))
    for j,i in enumerate(CAP):
        crop(i,8*j,0)
        for x in range(8):
            tiles[i].putpixel((x,0 if (x+j)%7 else 1),light)
    return tiles,bytes(painting.getpalette()[:48])

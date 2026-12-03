"""Pack the painted woodland prop sheet into the VBXE terrain and object banks."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

# Bounds in the original illustration, including the breathing room around each prop.
ROWS = (0, 269, 518, 751, 1018, 1254)
COLS = ((0,251,505,748,1008,1254), (0,249,497,744,1012,1254),
        (0,248,480,740,1010,1254), (0,255,503,744,998,1254),
        (0,260,501,731,997,1254))

# Draw the small ground decorations on their actual pixel grid. The last row
# touches the platform; empty pixels separate the stems from their neighbors.
GROUNDCOVER = {
    198: (  # Low forked fern
        "........", "........", "........", ".....l..",
        "..l..g..", "..g.g.l.", ".l.gg.g.", "..gdgd.."),
    199: (  # Small woodland mushroom
        "........", "........", "...rr...", "..hrrr..",
        ".rrrrrr.", ".uuuuu..", "...tt...", "...ut..."),
    121: (  # Left half of the two-tile bellflower patch
        "........", "....gg..", "...gbb..", "...gbBb.",
        "...g....", ".l.g....", "..gg.l..", "...dg..."),
    122: (
        "........", "........", "........", "..gg....",
        ".bb.g...", "bBb.g.l.", "....gg..", "...lgd..")
}
PLANT_INK = {'.':0, 'g':51, 'd':42, 'l':41, 'r':38, 'h':10,
             'u':19, 't':10, 'b':22, 'B':60}

def install(ram, palette):
    sheet = Image.open('sprites/fairy-props.png').convert('RGBA')
    # Reserve the forest's 176 indices for parallax. Index zero is transparent.
    usable = list(range(1,64)) + list(range(240,256))
    colors = [tuple(palette[i*3:i*3+3]) for i in usable]
    def prop(n, size=(8,8), stretch=False):
        row,col=divmod(n,5)
        image=sheet.crop((COLS[row][col],ROWS[row],COLS[row][col+1],ROWS[row+1]))
        mask=image.getchannel('A').point(lambda a: 255 if a>112 else 0)
        image=image.crop(mask.getbbox())
        scaled=image.resize(size,Image.Resampling.LANCZOS) if stretch else ImageOps.contain(image,size,Image.Resampling.LANCZOS)
        result=Image.new('L',size)
        pixels=Image.new('L',scaled.size)
        pixels.putdata([0 if a<83 else usable[min(range(len(colors)),key=lambda i:
            sum((v-w)**2 for v,w in zip((r,g,b),colors[i])))] for r,g,b,a in scaled.getdata()])
        result.paste(pixels,((size[0]-scaled.width)//2,(size[1]-scaled.height)//2))
        return result

    terrain,icons=0x70000,0x74000
    def put(base,tile,image):
        start=base+64*tile
        ram[start:start+64]=image.tobytes()
    for tile,cell in {104:0,70:1,71:2,72:4,53:5,54:6,85:7,87:8,89:10}.items():
        put(icons,tile,prop(cell))
    # At eight pixels the locked state needs its own silhouette: a silver
    # shackle around dark negative space and a brass plate with a keyhole.
    locked_switch = (
        "RR.sss..",
        "rR.sos..",
        ".w.sos..",
        ".woYYYo.",
        "..oYkYo.",
        "..oYkYo.",
        "..oGGGo.",
        ".ooooooo",
    )
    ink = {'.':0,'R':5,'r':3,'w':18,'o':1,'s':25,'Y':15,'k':1,'G':21}
    put(icons,73,Image.frombytes('L',(8,8),bytes(ink[c] for row in locked_switch for c in row)))
    for tile,cell,size in [(76,9,3),(171,11,4),(172,12,8),(173,13,8),(174,14,7),(175,14,4)]:
        image=Image.new('L',(8,8))
        image.paste(prop(cell,(size,size)),((8-size)//2,(8-size)//2))
        put(icons,tile,image)
    for tile,cell in [(154,17),(170,17)]:
        put(terrain,tile,prop(cell))
    strip=prop(20,(16,8),True)
    for n,tile in enumerate(range(176,182)):
        put(terrain,tile,strip.crop(((n%2)*8,0,(n%2)*8+8,8)))
    for tile,rows in GROUNDCOVER.items():
        data=bytes(PLANT_INK[pixel] for row in rows for pixel in row)
        put(terrain,tile,Image.frombytes('L',(8,8),data))
    # Place shelf fungi on one edge variant of the cave stone column.
    fungi=prop(22,(4,4))
    stone=Image.frombytes('L',(8,8),bytes(ram[terrain+166*64:terrain+167*64]))
    stone.paste(fungi,(0,3),fungi.point(lambda p:255 if p else 0))
    put(terrain,166,stone)

    # Each pre-tiled surface still costs one hardware blit regardless of its size.
    for address,tile,cell in [(0x14000,67,18),(0x68000,69,15),(0x2ac00,68,16)]:
        pattern=prop(cell,stretch=True).tobytes()
        put(icons,tile,Image.frombytes('L',(8,8),pattern))
        ram[address:address+16320]=bytes(pattern[(y%8)*8+x%8] for y in range(120) for x in range(136))

    # Hidden passages borrow the actual terrain palette and pattern. Keep a wide
    # repeat for single-blit rows, with a bank edge on each side of the earth.
    from cave import WALL
    import random
    faces=Image.new('L',(192,72))
    rng=random.Random(64)
    for row in range(9):
        for col in range(24):
            if row<3:
                tile=rng.choice((66,82,67,68,84,83,83,83))
            elif row<6:
                tile=144 if col==0 else 149 if col==23 else rng.choice((145,145,161,146,147,162,163))
            else:
                tile=WALL[row-6][(col-1)%4]
            start=terrain+tile*64
            faces.paste(Image.frombytes('L',(8,8),bytes(ram[start:start+64])),(col*8,row*8))
    ram[0x10000:0x10000+192*72]=faces.tobytes()
    faces=faces.convert('P')
    faces.putpalette(palette)
    faces.save('sprites/secret-faces.png',transparency=0)

    frame=prop(23,(112,6),True)
    ram[0x78800:0x78800+672]=frame.tobytes()
    sign=prop(24,(80,16),True)
    ImageDraw.Draw(sign).text((5,2),'FOREST SAVED',fill=9,stroke_width=1,stroke_fill=16)
    ram[0x78b00:0x79000]=sign.tobytes()

    for name,address in [('tiles',terrain),('icons',icons)]:
        atlas=Image.new('P',(128,128))
        atlas.putpalette(palette)
        for i in range(256):
            start=address+64*i
            atlas.paste(Image.frombytes('L',(8,8),bytes(ram[start:start+64])),(i%16*8,i//16*8))
        atlas.save(Path('sprites')/('game-'+name+'.png'),transparency=0)

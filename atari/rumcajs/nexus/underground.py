"""Native 8px underground scenery. Coordinates below are zero-based map cells."""
from pathlib import Path

PALETTE = bytes.fromhex('151328 231f39 302b49 40395c 51476d 695b80 44302a 74452f a66738 d59446 f6c568 ffe5a2 454623 797535 a9a74f fffff2')
INK = dict(zip('abcdefghijklmnop', range(224, 240)))
INK['.'] = 0


def pixels(rows):
    assert len(rows) == 8 and all(len(row) == 8 for row in rows)
    return bytes(INK[c] for row in rows for c in row)


# Two courses of slate. Each band crosses the cell boundaries without mortar.
def slate(x, y):
    # Broad shelves taper into the rock. Only short seams get a dark outline.
    rise = (0,0,0,1,1,1,1,2,2,3,4,4,5,5,5,5,
            5,5,6,6,6,7,7,8,8,8,9,10,10,10,10,10)
    phase = (y + rise[x]) % 16
    if 6 <= x <= 16 and phase == 1:
        return 'b'
    if 3 <= x <= 19 and 2 <= phase <= 4:
        return 'c'
    if 10 <= x <= 22 and phase in (0,15):
        return 'e'
    if y < 3 and (x < 5-y or x >= 23-y):
        return 'c'
    if y >= 13 and (x < 5 or x > 24):
        return 'c'
    return 'd'


def rock_tile(col, row, edge):
    rows = []
    for y in range(8):
        line = ''.join(slate(col*8+x, row*8+y) for x in range(8))
        rows.append(line)
    if edge == 1:
        rows[:3] = [('llllllll','jjkkkijj','iidhhddd'),
                    ('llllllll','kjjijjkk','dhdddihh'),
                    ('llllllll','jkkkjjjk','hhddhidd'),
                    ('llllllll','kjnnnojj','ddmnmnhi')][col]
        if col == 3:
            rows[3] = 'ddmdmddd'
            rows[4] = 'cccdmccc'
    elif edge == 2:
        rows[-2:] = ['bbccbbcc','aabbbabb']
    return pixels(rows)


# Four x two cells per repeat, with a separate walkable lip and ceiling.
ROCK = {37+edge*8+row*4+col: rock_tile(col,row,edge)
        for edge in range(3) for row in range(2) for col in range(4)}
# Quieter infill gives broad walls breathing room between fissures.
for row in range(2):
    for col in range(4):
        rows = []
        for y in range(8):
            line = ''
            for x in range(8):
                u, v = col*8+x, row*8+y
                band = v + u//3
                line += 'c' if 9 <= band < 13 and 4 < u < 29 else 'd'
            rows.append(line)
        ROCK[200+row*4+col] = pixels(rows)

ROOT, STEM, TIP, FORK = 70,71,72,73
BEAM, LEFT, RIGHT, POST, FOOT, LAMP, CHAIN = range(85,92)
ARCH, CURVE, PIER, CAPITAL, AMBER, SHARD = range(187,193)
DECOR = {
    ROOT: ('..ghiiig','..hiiig.','.ghihg..','.hihg...','ghih....','hihg....','ghihg...','.ghih...'),
    STEM: ('.ghih...','..hihg..','...hih..','....hhg.','....hh..','...gh...','...hh...','..ghh...'),
    TIP: ('..ghh...','..hh....','.gh.....','.hnn....','h.mno...','h..mo...','....m...','........'),
    FORK: ('.ghih...','..hihh..','..hh.hh.','.gh...h.','.h....nn','h....mno','h....m..','........'),
    BEAM: ('aaaaaaaa','iiiiiiii','hiiihhhh','hhhhhhhi','gggggggg','........','........','........'),
    LEFT: ('aaaaaaaa','iiiiiiii','hiaghhhh','hhghhhhi','gggggggg','.hih....','.hih....','.hih....'),
    78: ('.hihghhg','.hihhhg.','.hihhg..','.hihg...','.hih....','.hih....','.hih....','.hih....'),
    POST: ('.hih....','.hih....','.hih....','.hih....','.hih....','.hhh....','.hih....','.hih....'),
    FOOT: ('.hih....','.hih....','.hih....','ghihg...','iiiii...','hhghh...','hhhhh...','ggggg...'),
    94: ('aaaaaaaa','iiiiiiii','hiiihhhh','hhhhhhhi','gggggggg','.hhg....','hhg.....','hg......'),
    CHAIN: ('...hg...','...i....','...gh...','....i...','...hg...','...i....','...gh...','...hh...'),
    LAMP: ('...hh...','..hiih..','.gggggg.','.hjlljh.','.hkppkh.','.hjkkjh.','.gggggg.','..hhhh..'),
    ARCH: ('cccccccb','dddddddb','cccccccb','bbbbbbbb','........','........','........','........'),
    CURVE: ('......cc','....cddd','...ccddc','..ccdccb','.cbdcb..','.cdcb...','cdcb....','cdcb....'),
    PIER: ('bccb....','bccb....','bccb....','bccb....','bccb....','bccb....','bccb....','bbbb....'),
    CAPITAL: ('cdcb....','cdcb....','dddddd..','cccccc..','bbbbbb..','bccb....','bccb....','bccb....'),
    AMBER: ('....l...','...lk...','..lkj...','..kkj..k','k.kji.lk','jkjji.kj','ijjihji.','hihhhihh'),
    SHARD: ('........','........','..k.....','..lj..k.','..kj.lj.','k.ji.ki.','ijhihjh.','hhihihhh'),
}
for original, mirrored in ((78,79),(94,95),(POST,92),(FOOT,93),(LEFT,RIGHT),(CURVE,193),(PIER,194),(CAPITAL,195),(ROOT,74),(STEM,75),(TIP,76),(FORK,77)):
    DECOR[mirrored] = tuple(line[::-1] for line in DECOR[original])

GATE = pixels(('iihhghii','hhihghih','hhihgihi','iiiiiiii','haghhhag','gggggggg','hihhghih','ihhhghii'))


def install_tiles(ram):
    for tile, data in ROCK.items():
        ram[0x70000+tile*64:0x70040+tile*64] = data
    for tile, rows in DECOR.items():
        ram[0x70000+tile*64:0x70040+tile*64] = pixels(rows)


def collision_flags():
    from cave import RELIEF_IDS
    flags = (Path(__file__).resolve().parents[1]/'insp/neatonexus/flags.bin').read_bytes()
    return bytes(1 if i in ROCK or i in RELIEF_IDS else 0 if i in DECOR else f & 1
                 for i,f in enumerate(flags))


def decorate(grid, area):
    flags = collision_flags()
    solid = grid.translate(flags)
    def stone(x,y):
        return 0 <= x < 256 and 0 <= y < 128 and solid[y*256+x]
    def place(x,y,tile):
        if 0 <= x < 256 and 0 <= y < 128 and not stone(x,y):
            grid[y*256+x] = tile

    for pos,tile in enumerate(grid):
        x,y = pos%256,pos//256
        if solid[pos]:
            edge = 1 if not stone(x,y-1) else 2 if not stone(x,y+1) else 0
            col = x%4
            if edge == 1 and col == 3 and (x//4+y)%3:
                col = 1
            course = y//2
            panel = (x + course*2)//4
            if edge == 0 and (panel*7 + course*3 + panel*course)%11 < 6:
                grid[pos] = 200 + y%2*4 + (x+course*2)%4
            else:
                grid[pos] = 37 + edge*8 + y%2*4 + (col if edge else (x+course*2)%4)
        elif tile in (105,106,121,122):
            grid[pos] = 0

    if area == 1:
        # Only grow roots from the underside of an actual ceiling.
        for y in range(1,126):
            for x in range(1,134):
                if not stone(x,y-1) or stone(x,y) or stone(x,y+1):
                    continue
                if (x + 3*y)%9 != 0:
                    continue
                mirror = 4 if (x+y)%2 else 0
                place(x,y,ROOT+mirror)
                if (x+y)%3 and not stone(x,y+2):
                    place(x,y+1,STEM+mirror)
                    place(x,y+2,TIP+mirror)
                else:
                    place(x,y+1,FORK+mirror)
    elif area == 2:
        for x in range(2,13):
            place(x,114,LEFT if x==2 else RIGHT if x==12 else BEAM)
        for x in (2,12):
            for y in range(115,125):
                post = FOOT if y==124 else POST
                place(x,y,post+4 if x==12 else post)
        place(2,115,78)
        place(12,115,79)
        place(3,114,94)
        place(11,114,95)
        place(6,115,CHAIN)
        place(6,116,LAMP)
    elif area == 3:
        for x in range(11,17):
            place(x,114,ARCH)
        for x,curve,cap,pier in [(10,CURVE,CAPITAL,PIER),(17,193,195,194)]:
            place(x,114,curve)
            place(x,115,cap)
            for y in range(116,125):
                place(x,y,pier)
        for x,y in [(5,114),(6,114),(24,121),(25,121),(15,124)]:
            if stone(x,y+1):
                place(x,y,AMBER if x in (5,25) else SHARD)
    return grid

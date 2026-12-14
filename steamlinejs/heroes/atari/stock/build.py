"""Build the 64K edition from the shared native rules and indexed artwork."""
import os, subprocess
from pathlib import Path
from PIL import Image, ImageDraw

os.chdir(Path(__file__).resolve().parent)
city = Path('../city')
out = Path('build')
out.mkdir(exist_ok=True)

# Cut at named routine boundaries, never at line numbers. Missing anchors fail the build.
def part(file, start='', end=''):
    source = (city/file).read_text()
    i = source.index(start)
    return source[i:source.index(end, i) if end else None]+'\n'

def main(start, end):
    return part('city-vbxe.asm',start,end)

rules = [
    main('SDMCTL=', 'VBXE_VCTL='), main('SFX_CLICK =', '.macro labeltext'),
    main('.proc new_city', "        icl 'army.inc'"),
    part('army.inc'), part('game-over.inc','','.proc draw_game_over'),
    main('.proc navigate','.proc draw_city').replace('jsr mouse.stick','lda PORTA').replace('jsr mouse.console','lda CONSOL'),
    main('.proc format_number','.proc outline'),
    part('army-ui.inc','.proc popup_count','.proc popup_row'),
    part('encounters.inc','','.proc draw_city_gate'),
    part('encounters.inc','location_name_lo dta','s_disabled dta'),
    part('generated/content.inc'),
    part('battle.inc','','        mva #0 idle_next'),
    part('battle.inc','        mva #1 turn_number','.proc animate_move'),
    "        icl '../motion.inc'\n",
    part('monster-abilities.inc'),part('battle.inc','.proc enemy_phase',"        icl 'battle-render.inc'"),
    part('generated/battle-content.inc'),part('generated/battle-groups.inc'),
    '        .endl\n',part('enemy-path.inc'),part('duel.inc','','        .endl')+'        .endl\n',
    part('duel.inc','.proc can_duel','.proc draw_scout_report'),
    part('release-ui.inc','.local sfx',"        icl 'gallery.inc'"),
    '        .local tavern\n',part('tavern.inc','index   dta 0')
]
(out/'rules.inc').write_text(''.join(rules))

# Convert the three source sheets to ANTIC D bytes using fixed palette indices.
# The same indices feed the GTIA registers in ui.inc. No error diffusion.
def raster(sheet, crop, size, sprite=False):
    x, y, w, h = crop
    args = ['convert', 'art/'+sheet+'.png', '-crop', f'{w}x{h}+{x}+{y}', '+repage']
    if sprite:
        args += ['-fuzz', '12%', '-trim', '+repage']
    args += ['-filter', 'Lanczos', '-resize', f'{size[0]}x{size[1]}!',
             '-depth', '8', 'rgb:-']
    rgb = subprocess.check_output(args)
    assert len(rgb) == 3*size[0]*size[1]
    result = []
    for r,g,b in zip(rgb[0::3],rgb[1::3],rgb[2::3]):
        if sprite:
            color = 2 if min(r,g,b)>137 else 1 if r>112 and r>b else 3 if b>102 else 0
        else:
            color = 2 if g>187 and b>132 else 1 if r>132 else 3 if b>72 else 0
        result.append(color)
    return result

def pack(pixels):
    assert len(pixels)%4 == 0
    return bytes(sum(pixels[i+j]<<(6-2*j) for j in range(4)) for i in range(0,len(pixels),4))

def scene(top, bottom):
    return raster('scenes',(0,top,1182,bottom-top),(160,64))

blobs = {}
(out/'title.bin').write_bytes(pack(scene(0,443)))
blobs['encounters_art'] = pack(scene(444,885))
town = scene(888,1329)
# Draw the road and construction markers into the native map. A completed
# building replaces its entire lot, so the marker never shows through it.
plots = [(7,15),(16,15),(25,15),(11,39),(21,39)]
# Cobbles join the lots to the gate and the pier. Leave the two narrow
# lanes between the sprite rectangles free so upgrades never cover them.
for x in range(41,132,3):
    town[38*160+x] = 1
    town[38*160+x+1] = 0
for x in (59,95):
    for y in range(17,58,3):
        town[y*160+x] = 1
        town[y*160+x+1] = 0
for x in range(129,139):
    town[(38+x-129)*160+x] = 1
for x,y in [(22,18),(33,44),(23,52),(127,56),(121,41),(130,21),
            (30,55),(36,58),(75,49),(80,56),(112,58),(119,49)]:
    for dx,dy in [(-1,-1),(0,0),(1,-1),(2,0)]:
        town[(y+dy)*160+x+dx] = 0
for col,row in plots:
    for y in range(24):
        for x in range(28):
            i = (row+y)*160 + col*4+x
            dx,dy = abs(x-13),abs(y-14)
            if dx+2*dy<=12:
                town[i] = 0 if dx+2*dy<11 else 1
            if (dx==0 and dy<=2) or (dy==0 and dx<=2):
                town[i] = 2
blobs['city_art'] = pack(town)

def tile(sheet, col, row, xs, ys, width, height, canvas, bottom=1):
    x,y = xs[col],ys[row]
    data = raster(sheet,(x,y,xs[col+1]-x,ys[row+1]-y),(width,height),True)
    stride,rows = canvas
    buf = [0]*(stride*rows)
    for i in range(height):
        offset = (rows-height-bottom+i)*stride+(stride-width)//2
        buf[offset:offset+width] = data[i*width:(i+1)*width]
    if sheet=='buildings':
        # The zero ink is used both for black contours and for the source
        # sheet's matte. Only the exterior touches the tile edges.
        outside = {0}
        queue = [0]
        for i in queue:
            for j in (i-stride,i+stride,i-1,i+1):
                if 0<=j<len(buf) and j not in outside and not buf[j]:
                    outside.add(j)
                    queue.append(j)
        for i in outside:
            if all(j in outside for j in (i-stride,i+stride,i-1,i+1) if 0<=j<len(buf)):
                buf[i] = 3
        for x in range(3,stride-3):
            buf[(rows-2)*stride+x] = 0
    return pack(buf)

for col in range(5):
    for row in range(3):
        w,h = [(19,17),(21,19),(24,20)][row]
        blobs[f'house{3*col+row}'] = tile('buildings',col,row,
            [0,340,646,982,1278,1619],[0,301,617,971],w,h,(28,24),2)

# Three barracks, range, lodge, chapel and tower tiers, then the 15 enemy types.
poses = [0,1,2,3,4,4,5,5,6,7,7,7,8,9,9] + list(range(10,25))
for i,pose in enumerate(sorted(set(poses))):
    blobs[f'fighter{i}'] = tile('fighters',pose%5,pose//5,
        [0,239,502,745,986,1254],[0,264,534,758,988,1254],12,10,(16,12))

# A neutral stone outcrop that cannot be mistaken for an orange enemy.
blobs['rock0'] = pack([int(c) for row in [
    '0000000000000000','0000000000000000','0000000000000000',
    '0000000223000000','0000002333300000','0000033333330000',
    '0002233330322000','0023333302333300','0333333033333330',
    '0333333033333330','0000000000000000','0000000000000000'] for c in row])

# Staggered combat cells, drawn once at build time.
board=Image.new('L',(160,64))
pen=ImageDraw.Draw(board)
positions=[]
for i in range(42):
    x=4+20*(i%7)+8*(i//7%2)
    y=2+10*(i//7)
    positions.append((x//4,y))
    pen.polygon([(x,y+3),(x+8,y),(x+16,y+3),(x+16,y+8),(x+8,y+11),(x,y+8)],outline=3)
# Two staggered rows repeat every 20 scanlines.
blobs['board_art']=pack(list(board.getdata())[20*160:40*160])

# Inset range markers leave the two shared scanlines of neighboring
# cells untouched. A striped cell is reachable by either side.
for kind in ['ally','enemy','both']:
    pixels = []
    for y,span in enumerate([0,0,2,4,6,7,7,6,4,2,0,0]):
        for x in range(16):
            d = abs(2*x-15)//2
            ink = 2 if kind=='ally' or (kind=='both' and y%2) else 1
            lit = d<span and (d>=span-2 or (x+y)%2==0)
            pixels.append(ink if lit else 0)
    blobs[kind+'_hex'] = pack(pixels)

def table(name, values):
    return name+' dta '+','.join(map(str,values))+'\n'
with (out/'images.inc').open('w') as f:
    for name,b in blobs.items():
        f.write(name+'\n')
        for i in range(0,len(b),32):f.write('        '+table('',b[i:i+32]))
    for prefix in ['house','fighter']:
        for sign,suffix in [('<','_lo'),('>','_hi')]:
            names = [n for n in blobs if n.startswith(prefix)]
            if prefix == 'fighter':
                names = [names[i] for i in poses]
            f.write(table(prefix+suffix,[sign+n for n in names]))
    f.write(table('px',[x for x,y in plots]+[17]))
    f.write(table('py',[y for x,y in plots]+[0]))
    f.write(table('cx',[x for x,y in positions]))
    f.write(table('cy',[y for x,y in positions]))

subprocess.run(['mads','stock.asm','-x','-o:prince-stock.xex','-t:build/stock.lab','-l:build/stock.lst'],check=True)

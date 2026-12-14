"""Build the 64K edition from the shared native rules and indexed artwork."""
import os, subprocess
from pathlib import Path
from PIL import Image
import title
from town import building, courtyard
from details import fighter, margins, pillar, pine, rock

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

# Retain the original world map. City and battle art use
# native two-bit tiles rather than a reduction of the full-color assets.
def scene(top,height):
    rgb = subprocess.check_output(['convert','art/scenes.png','-crop',f'1182x{height}+0+{top}',
        '+repage','-filter','Lanczos','-resize','160x64!','-depth','8','rgb:-'])
    assert len(rgb)==160*64*3
    return [2 if g>187 and b>132 else 1 if r>132 else 3 if b>72 else 0
            for r,g,b in zip(rgb[0::3],rgb[1::3],rgb[2::3])]

def pack(pixels):
    assert len(pixels)%4 == 0
    return bytes(sum(pixels[i+j]<<(6-2*j) for j in range(4)) for i in range(0,len(pixels),4))

blobs = {}
cover=pack(title.cover())
(out/'cover-top.bin').write_bytes(cover[:68*40])
(out/'cover-bottom.bin').write_bytes(cover[68*40:])
(out/'menu-font.bin').write_bytes(title.font())
(out/'menu-rows.bin').write_bytes(title.menu_data())
plots = [(7,15),(16,15),(25,15),(11,39),(21,39)]
blobs['encounters_art']=pack(scene(444,441))
town_field=courtyard(plots)
blobs['city_art']=pack(town_field)
for col in range(5):
    for row in range(3):
        blobs[f'house{3*col+row}']=pack(building(col,row,town_field,plots[col]))

# Three barracks, range, lodge, chapel and tower tiers, then the 15 enemy types.
poses = [0,1,2,3,4,4,5,5,6,7,7,7,8,9,9] + list(range(10,25))
for i in sorted(set(poses)):
    pixels=fighter(i)
    assert len(pixels)==16*12
    blobs[f'fighter{i}']=pack(pixels)

# Ten lines per rank. Four more shared lines interlock the bevels.
# Each opposing pair of slopes adds up to the eight-pixel row offset.
def hex_tile(kind):
    pixels = []
    for y in range(14):
        k=min(y,13-y)
        for x in range(16):
            d=min(x,15-x)
            ink = {'board':3,'ally':2,'enemy':1,'both':2 if x<8 else 1}[kind]
            lit = (d//2==3-k) if k<4 else (d==0)
            pixels.append(ink if lit else 0)
    return pixels

board=Image.new('L',(160,64))
positions=[]
for i in range(42):
    x=20+16*(i%7)+8*(i//7%2)
    y=2+10*(i//7)
    positions.append((x//4,y))
    for j,c in enumerate(hex_tile('board')):
        if c: board.putpixel((x+j%16,y-2+j//16),c)
margins(board)
blobs['board_art']=pack(list(board.getdata())[20*160:40*160])
for kind in ['ally','enemy','both']:
    blobs[kind+'_hex'] = pack(hex_tile(kind))
blobs['hex_mask']=pack([3-c for c in hex_tile('board')])

blobs['rock0']=pack(rock)
blobs['pine']=pack(pine)
blobs['pillar']=pack(pillar)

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

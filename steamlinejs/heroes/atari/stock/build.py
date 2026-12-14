"""Build the 64K edition from the shared native rules and indexed artwork."""
import base64, json, os, subprocess
from pathlib import Path
from PIL import Image, ImageOps, ImageDraw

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

art = json.loads(Path('../../simulation/combat-art.js').read_text().split('window.GreenhavenCombatArt=')[1].split(';')[0])
assets = city/'assets/profiles/vbxe-v2'
def indexed(data, size):
    im=Image.frombytes('P',size,base64.b64decode(data))
    im.putpalette(base64.b64decode(art['palette']))
    im.info['transparency']=0
    return im.convert('RGBA')

def pack(im):
    pixels=list(im.getdata())
    return bytes(sum(pixels[i+j]<<(6-2*j) for j in range(4)) for i in range(0,len(pixels),4))

def reduce_art(im, size, team=None):
    im=im.convert('RGBA').resize(size,Image.Resampling.LANCZOS)
    lum=ImageOps.autocontrast(im.convert('L'),cutoff=2)
    result=Image.new('L',size)
    for y in range(size[1]):
        for x in range(size[0]):
            r,g,b,a=im.getpixel((x,y))
            v=lum.getpixel((x,y))
            if a<90: color=0
            elif size==(28,26):
                color=3 if v<72 else 1 if v<175 else 2
            elif team is not None:
                color=(3,team,2)[int(v>56)+int(v>163)]
            else:
                color=0 if v<36 else 2 if v>193 else 1 if r>b+32 and r>=g-15 and v>85 or v>146 else 3
            result.putpixel((x,y),color)
    return pack(result)

blobs={}
(out/'title.bin').write_bytes(reduce_art(Image.open('../../art/title-v1/title.png'),(160,64)))
for name in ['city','encounters']:
    im=Image.open(assets/(name+'-background.png'))
    blobs[name+'_art']=reduce_art(im.crop((0,16,320,160)),(160,64))
# Staggered combat cells, drawn once at build time.
board=Image.new('L',(160,64))
pen=ImageDraw.Draw(board)
positions=[]
for i in range(42):
    x=4+20*(i%7)+8*(i//7%2)
    y=2+10*(i//7)
    positions.append((x//4,y))
    pen.polygon([(x,y+3),(x+8,y),(x+16,y+3),(x+16,y+8),(x+8,y+11),(x,y+8)],outline=3)
blobs['board_art']=pack(board)
for i,f in enumerate(['barracks','archery','lodge','chapel','tower']):
    for t in range(3):
        blobs[f'house{i*3+t}']=reduce_art(Image.open(assets/f'{f}-{t+1}.png'),(28,26))
for i,pose in enumerate(art['units'].values()):
    blobs[f'fighter{i}']=reduce_art(indexed(art['frames'][pose],(32,28)),(16,12),2 if i<15 else 1)
for i,v in enumerate(art['obstacles'][:1]):
    blobs[f'rock{i}']=reduce_art(indexed(v,(32,28)),(16,12))
def table(name, values):
    return name+' dta '+','.join(map(str,values))+'\n'
with (out/'images.inc').open('w') as f:
    for name,b in blobs.items():
        f.write(name+'\n')
        for i in range(0,len(b),32):f.write('        '+table('',b[i:i+32]))
    for prefix in ['house','fighter','rock']:
        for sign,suffix in [('<','_lo'),('>','_hi')]:
            f.write(table(prefix+suffix,[sign+n for n in blobs if n.startswith(prefix)]))
    f.write(table('cx',[x for x,y in positions]))
    f.write(table('cy',[y for x,y in positions]))
    f.write(table('mask',[sum(3<<s for s in (0,2,4,6) if not i&(3<<s)) for i in range(256)]))
subprocess.run(['mads','stock.asm','-x','-o:prince-stock.xex','-t:build/stock.lab','-l:build/stock.lst'],check=True)

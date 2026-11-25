"""Reduce the Praxis cartridge's original ship artwork to ANTIC 4 character tiles."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import re
root=Path(__file__).resolve().parents[1]
port=root.parent/'praxis-fighter-x'
gen=port/'gen'
text=(gen/'tables.asm').read_text()
def values(name):
    m=re.search('^'+name+r'\n((?: dta [^\n]+\n)+)',text,re.M)
    return [int(x) for line in m[1].splitlines() for x in line.split('dta ')[1].split(',')]
def emit(name,nums):
    print(name,file=out)
    for i in range(0,len(nums),32):
        print(' dta '+','.join(str(x) for x in nums[i:i+32]),file=out)
out=(root/'data.asm').open('w')
for name in ('enemytype','widths','heights','health','worldlo','worldhi','spawnx','spawntype','pattern'):
    data=values(name)
    if name in ('widths','heights'):
        sizes=(0,8,12,12,16,16,16,16,16,16,12,40) if name=='widths' else (0,10,10,10,10,10,10,10,10,10,10,21)
        for kind in range(1,12):data[values('enemytype')[kind]]=sizes[kind]
    emit(name,data)
print('eventcount =',len(values('worldlo')),file=out)
vram=bytearray(0x80000)
for path in gen.glob('bank*.bin'):
    start=int(path.stem[4:],16)*4096
    vram[start:start+4096]=path.read_bytes()
def image(i):
    a=sum(values(k)[i]<<n for k,n in [('srclo',0),('srcmid',8),('srchi',16)])
    w,h=values('widths')[i],values('heights')[i]
    return Image.frombytes('L',(w,h),bytes(vram[a:a+w*h]))
def pack(row):
    return sum(c<<(6-2*i) for i,c in enumerate(row))
glyph=[bytes(8)]
def intern(data):
    v=bytes(data)
    if v not in glyph:glyph.append(v)
    return glyph.index(v)
# Pre-render common single-projectile cells. Overlapping shots merge at runtime.
for color in (3,1):
    ids=[]
    for y in (0,2,4,6):
        for x in range(4):
            bits=([0xf0,0x3c,0x0f,0x0f][x] if color==3 else color<<(6-x*2))
            ids.append(intern([bits if n in (y,y+1) else 0 for n in range(8)]))
    emit('pellet_glyph' if color==3 else 'shot_glyph',ids)
# Four visual classes keep enough writable character slots for dense overlaps.
render_code=[]
# Half silhouettes, mirrored about the centreline. 1 is steel blue, 2 is copper.
# Keep white exclusively for hazards. Each hull keeps its existing collision footprint.
hulls={
    'scout': ['1000','1200','1120','0212','0021','0122','1202','1000'],
    'turret':['011100','122210','110111','112212','012221','011122','010002','010002'],
    'heavy': ['00000110','01100221','01211222','00122112','11112221','12211222','11000012','10000002'],
    'walker':['00000000111100000000','00000001222100001100','00111011222110012210',
              '01222111111111121210','11211222211222211211','12212211122111222112',
              '11111122112211111111','00121112222211122112','00121001111222122112',
              '00111000111111111111','01221000001222100012','01210000001221000012',
              '01210000001210000001','11200000011210000000','12200000012200000000',
              '11100000011100000000']
}
for tag,half in hulls.items():
    w,h=len(half[0])*2,len(half)
    assert all(len(row)*2==w for row in half)
    im=Image.new('L',(w,h))
    im.putdata([int(pixel) for row in half for pixel in row+row[::-1]])
    cells=[]
    for y in range(0,h,8):
        for x in range(0,w,4):
            cells.append(intern([pack([im.getpixel((x+i,y+j)) for i in range(4)]) for j in range(8)]))
    # Bake clipped positions and straight-line character stores for each hull.
    cols=w//4
    rows=h//8
    emit(tag+'_left',[max(1,min(31-cols,x//4-cols//2)) for x in range(128)])
    tops=[max(0,min(12-rows,(y*3//4-h//2+4)//8))*32 for y in range(128)]
    emit(tag+'_row_lo',[n&255 for n in tops])
    emit(tag+'_row_hi',[n>>8 for n in tops])
    render_code.extend(['draw_'+tag,' ldy enx,x',' lda '+tag+'_left,y',' sta column',
                        ' ldy eny,x',' lda '+tag+'_row_lo,y',' sta cell',
                        ' lda '+tag+'_row_hi,y',' ora screen_page',' sta cell+1',' ldy column'])
    for yy in range(rows):
        if yy:render_code.extend([' lda column',' clc',' adc #'+str(32*yy),' tay'])
        for xx in range(cols):
            if xx:render_code.append(' iny')
            tile=cells[yy*cols+xx]
            if tile:render_code.extend([' lda #'+str(tile),' sta (cell),y'])
    if tag == "walker": render_code.append(" jsr boss_meter")
    render_code.append(' jmp next_enemy')
(root/'draw-objects.asm').write_text('; Generated from the cartridge hulls by tools/assets.py.\n'+'\n'.join(render_code)+'\n')
# Inverse ANTIC glyph: a single dim blue-grey point on a black cell.
star=128+intern([0,0,0,0,0x0c,0,0,0])
print(f'star = {star}',file=out)
for name, pattern in (('warning_tile', [0,0,0x28,0,0,0,0x28,0]),
                      ('bar_full', [0,0,0,0,0,0xff,0xff,0]),
                      ('bar_empty', [0,0,0,0,0,0x55,0x55,0]),
                      ('beam_tile', [0xff]*8)):
    print(f'{name} = {intern(pattern)}',file=out)
print('first_dynamic =',len(glyph),file=out)
assert len(glyph)+60<=128
emit('characters',[b for g in glyph for b in g])
# Alternate 40x16 boss hulls use the walker's dedicated twenty font cells.
# Each pattern describes the left half in two-pixel-wide strokes.
with (root/'boss-art.asm').open('w') as art:
    for tag, rows in {
        'gate_art': [
            '1000000000','1100000000','1210000001','1211000012',
            '1221100122','1122111121','1112212221','0121111112',
            '0122211122','0111122211','0012111112','0012100111',
            '0012100012','0001100012','0001000001','0001000000'],
        'ion_art': [
            '0000000001','0000000012','0000000122','0000001221',
            '0100011221','0121112112','0012221121','0001122212',
            '0000112122','0011121221','0122111122','1221000121',
            '1100000121','1000000012','0000000012','0000000001'],
    }.items():
        pixels=[[int(v) for v in row+row[::-1] for _ in range(2)] for row in rows]
        print(tag,file=art)
        for y in (0,8):
            for x in range(0,40,4):
                tile=[pack(pixels[y+j][x:x+4]) for j in range(8)]
                print(' dta '+','.join(map(str,tile)),file=art)
# Two GTIA player planes make the fighter independent of the playfield tiles.
for i in (0,3,5):
    im=image(i).crop((0,4,image(i).width,image(i).height-4)).resize((8,14),Image.NEAREST)
    hull=[];accent=[]
    for y in range(14):
        row=list(im.crop((0,y,8,y+1)).getdata())
        hull.append(sum(128>>x for x,v in enumerate(row) if v))
        accent.append(sum(128>>x for x,v in enumerate(row) if v in (2,5,7,12,13,14)))
    emit('ship'+str(i),hull+accent)
# Four-color title card with cartridge label and controller instructions.
pal=[(6,10,20),(64,135,157),(205,104,46),(244,239,209)]
card=Image.new('RGB',(128,96),pal[0])
label=Image.open(port.parent.parent/'new/praxis_fighter_x-2.p8.png').convert('RGB').crop((16,24,144,152))
card.paste(label.resize((128,57),Image.NEAREST),(0,0))
font=ImageFont.load_default()
def make_screen(img,lines):
    draw=ImageDraw.Draw(img)
    for y,line in lines:draw.text(((128-len(line)*6)//2,y),line,font=font,fill=pal[3])
    pixels=img.load()
    data=[]
    for y in range(96):
        for x in range(0,128,4):
            row=[]
            for j in range(4):
                rgb=pixels[x+j,y]
                row.append(min(range(4),key=lambda i:sum((a-b)**2 for a,b in zip(rgb,pal[i]))))
            data.append(pack(row))
    return bytes(data)
(root/'title.bin').write_bytes(make_screen(card,[(86,'FIRE: RUN  2-4: BOSS')]))
# Eight-row menu strips are page aligned so the title can update a single row.
menu = bytearray()
for line in ('M MUSIC  ON','M MUSIC  OFF','D SUPER EASY','D VERY QUITE EASY',
             'D EASY','L LIVES','L ENERGY METER'):
    img = Image.new('L',(128,8))
    ImageDraw.Draw(img).text((4,-2),line,font=font,fill=3)
    for y in range(8):
        for x in range(0,128,4):
            menu.append(pack([img.getpixel((x+j,y)) for j in range(4)]))
(root/'menu.bin').write_bytes(menu)
# A small shared sprite font for the score/lives/charge status strip and end screens.
letters={'A':'25757','C':'74447','D':'65556','E':'74747','F':'74744','G':'74557','H':'55755',
         'I':'72227','L':'44447','M':'57755','N':'57775','O':'75557','P':'75744','R':'75655',
         'S':'74717','T':'72222','V':'55552','W':'55575','Y':'55222',' ':'00000','/':'11244'}
for name,labels in [('status',[(0,'SCORE'),(50,'LIVES'),(88,'CHG')]),
                    ('lost',[(12,'GAME OVER / PRESS FIRE')]),('won',[(6,'STAGE CLEAR / PRESS FIRE')])]:
    img=Image.new('L',(128,8))
    for x,label in labels:
        for i,ch in enumerate(label):
            for y,r in enumerate(letters[ch]):
                for j,bit in enumerate((4,2,1)):
                    if int(r)&bit:img.putpixel((x+i*4+j,y+1),1)
    emit(name+'_strip',[pack([img.getpixel((x+k,y)) for k in range(4)]) for y in range(8) for x in range(0,128,4)])
digits=['75557','26227','71747','71717','55711','74717','74757','71111','75757','75717']
emit('digits',[pack([3 if int(d[y])&b else 0 for b in (4,2,1,0)]) for y in range(5) for d in digits])
out.close()

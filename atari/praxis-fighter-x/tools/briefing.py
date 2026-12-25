"""Build illustrated mission cards as deduplicated four-bit scanlines in VBXE VRAM."""
from pathlib import Path
import textwrap
import json
from PIL import Image

STORY_META = [
    ('GENERAL', 'intro-council'),
    ('PRESIDENT', 'intro-council'),
    ('GENERAL', 'intro-council'),
    ('ARCHIVE / 06 FEB 18', 'intro-wager'),
    ('SATIRE / THE WAGER', 'intro-wager'),
    ('THE WINNING BID', 'intro-wager'),
    ('SATURN / 2026', 'intro-crash'),
    ('SATURN / 2230', 'intro-impact'),
    ('PRESIDENT', 'intro-council'),
    ('HYPER AI / ORPHEUS', 'intro-manifest'),
    ('DR. ELIAS WARD', 'intro-interview-elias'),
    ('CASSIAN ROOK', 'intro-interview-cassian'),
    ('DR. LYRA SEN', 'intro-interview-lyra'),
    ('PRESIDENT', 'intro-interview-lyra'),
    ('GENERAL / THOUGHT', 'intro-general-reflection'),
]
CREW_META = [
    ('lyra', 'DR. LYRA SEN', 'Xenocultural anthropologist', 'Kestrel'),
    ('elias', 'DR. ELIAS WARD', 'Psychotherapist', 'Luna Ray'),
    ('iona', 'IONA VALE', 'Zero-G yoga instructor', 'Interceptor'),
    ('cassian', 'CASSIAN ROOK', 'Public relations officer', 'Sunhammer'),
    ('oren', 'PROF. OREN QUILL', 'Space philosopher', 'Needlefin'),
    ('teedeec', 'TEEDEECEE', 'Battle cyborg / guard / cook', 'Blue Wasp'),
    ('maria', 'MARIA CZUBASZEK', 'Satirist', 'Lamplighter'),
]
captions = json.loads((Path(__file__).resolve().parents[1] / 'art/briefing/captions.json').read_text())
if len(captions) != len(STORY_META) + len(CREW_META):
    raise ValueError('Expected one caption per briefing card')
STORY = [(*meta, caption) for meta, caption in zip(STORY_META, captions)]
CREW = [(*meta, caption) for meta, caption in zip(CREW_META, captions[len(STORY):])]

def story_caption_row(picture_height):
    return max(8, (16 + picture_height + 7) // 8)


def blank_grid():
    return [bytearray(21) for _ in range(16)]


# The font only has capitals, so codes past Z are free for Polish letters.
# Tailed letters are shorter: the tail would otherwise touch the next line.
POLISH = str.maketrans('ĄąĘęŁł', '[[\\\\]]')


def put_text(grid, col, row, line):
    line = line.translate(POLISH)
    assert row < 16 and col+len(line) <= 21, (row,line)
    grid[row][col:col+len(line)] = bytes(ord(char)-32 for char in line)


def vram_store(vram, banks, used):
    def store(data):
        i=next((i for i,n in enumerate(used) if n+len(data)<=4096), None)
        if i is None:
            raise ValueError('The briefing exceeds its reserved VBXE memory')
        start=banks[i]*4096+used[i]
        vram[start:start+len(data)]=data
        addr=(used[i]&255,0x90+(used[i]>>8),0x80+banks[i])
        used[i]+=len(data)
        return addr
    return store


def pack_picture(root, name, store):
    with Image.open(root/'art/briefing'/(name+'.png')) as source:
        im = source.convert('RGB').quantize(colors=12)
    raw = im.tobytes()
    ink = bytes((a<<4)|b for a,b in zip(raw[::2],raw[1::2]))
    colors = [7,10,19,170,255,90,229,234,242,120,187,209] + im.getpalette()[:36]
    return store(ink), bytes(colors), im.width, im.height


def build_briefing(root,out,vram,sprites,player_hulls):
    # Page 0x0e is reserved for the runtime blitter command lists 0x0f
    # holds the Lamplighter's flight sprites and 0x65 the enemy fighters.
    banks=[8,9,10,11,13,0x66,0x0c,0x1f,0x64]
    # Display lists occupy the first half of 0x0c. Sprite data uses the
    # beginning of 0x1f and 0x64, so reserve their populated prefixes.
    used=[0]*6+[0x800,0x500,0x900]
    for bank, offset in zip(banks, used):
        start, end = bank*4096 + offset, (bank+1)*4096
        assert not any(vram[start:end]), hex(bank)
        assert all(address+width*height <= start or address >= end
                   for address,width,height in sprites), hex(bank)

    store = vram_store(vram, banks, used)
    pictures = {pic: pack_picture(root, pic, store) for pic, *_ in CREW}
    hulls = {ship:player_hulls[ship.lower().replace(' ','-')][3] for _,_,_,ship,_ in CREW}
    ship_inks = sorted({index for hull in hulls.values() for index in hull.getdata()})
    assert ship_inks[0] == 0 and len(ship_inks) <= 16
    ink_codes = {index:code for code,index in enumerate(ship_inks)}
    headers=[]
    for i,(pic,heading,role,ship,body) in enumerate(CREW, start=1):
        grid = blank_grid()
        colors = [146]*16
        put_text(grid,0,0,f'{heading} {i}/{len(CREW)}')
        put_text(grid,9,2,ship)
        for j,line in enumerate(textwrap.wrap(role,12)):
            put_text(grid,9,3+j,line)
        for j,line in enumerate(textwrap.wrap(body,21,break_on_hyphens=False)):
            assert j < 6
            put_text(grid,0,9+j,line)
        put_text(grid,0,15,'< > SHIP  FIRE SELECT')
        colors[0] = colors[2] = colors[15] = 145
        hull = hulls[ship]
        assert hull.size == (12,9)
        pixels = [ink_codes[index] for index in hull.getdata()]
        icon = bytes((left << 4) | right for left,right in zip(pixels[::2],pixels[1::2]))
        ptr,pal,w,h = pictures[pic]
        headers.append(store(bytes((*ptr,w,h))+pal+bytes(colors)+b''.join(grid)+icon))
    # Modal credits occupy the center of the title screen.
    credits = ['CREDITS', 'AUTHOR / ASTROFOR', '', 'HEAVILY INSPIRED BY',
               'PRAXIS FIGHTER X', 'ON PICO-8', 'BY ERIC BILLINGSLEY', 'FIRE TO CLOSE']
    grid = bytearray(21*16)
    for row,line in enumerate(credits, start=4):
        grid[row*21:(row+1)*21] = bytes(ord(char)-32 for char in line.center(21))
    colors = [146]*16
    colors[4] = colors[11] = 145
    palette = next(iter(pictures.values()))[1]
    headers.append(store(bytes(5)+palette+bytes(colors)+grid))
    write_cards(out/'brief-pages.asm', headers, 0, len(CREW), ship_inks)


def build_intro(root, out):
    from PIL import ImageDraw, ImageFont
    width, height = 256, 192
    vram = bytearray()
    def store(data):
        addr = len(vram)
        vram.extend(data)
        if len(vram) > 0x80000:
            raise ValueError('Standalone intro exceeds 512 KiB VBXE VRAM')
        return addr

    def address(addr):
        return addr.to_bytes(3, 'little')

    scenes = {}
    palettes = []
    for name in dict.fromkeys(pic for _,pic,_ in STORY):
        with Image.open(root/'art/briefing'/(name+'.png')) as im:
            assert im.size == (width,height)
            indexed = im.convert('RGB').quantize(colors=253)
        # 0 is transparent, 254 is caption ink and 255 is the caption background.
        pixels = indexed.tobytes().translate(bytes([min(255,i+1) for i in range(256)]))
        scenes[name] = (store(pixels),len(palettes))
        palettes.append(bytes(3)+bytes(indexed.getpalette()[:759]).ljust(759,b'\0')
                        +bytes([242,244,249,9,13,22]))

    font = ImageFont.load_default()
    pages = []
    for speaker, pic, body in STORY:
        text = speaker + ': ' + body
        lines = textwrap.wrap(text,40,break_on_hyphens=False)
        addr, palette = scenes[pic]
        for offset in range(0,len(lines),2):
            band = Image.new('L',(width,26),255)
            pen = ImageDraw.Draw(band)
            pen.fontmode = '1'
            for i,line in enumerate(lines[offset:offset+2]):
                pen.text((8,1+i*12),line,font=font,fill=254)
            # Each page references a shared picture and the exact caption scanlines.
            xdl = bytearray([0x62,0x08,height-1])+address(addr)+bytes([0,1,0x10,255])
            # Stage a packed page within a single MEMAC bank; the player
            # expands it into a shared 26-scanline band at $7e000.
            packed = band.point(lambda c: 255 if c == 254 else 0,'1').tobytes()
            if len(vram)%4096 + len(packed)>4096:
                store(bytes((-len(vram))%4096))
            caption = store(packed)
            xdl.extend(bytes([0x62,0x80,25])+address(0x7e000)+bytes([0,1]))
            pages.append((store(xdl),palette,caption))
    assert len(vram)<=0x7e000
    with (out/'intro-pages.asm').open('w') as f:
        print('brief_story_count =',len(pages),file=f)
        for k in range(3):
            print(f'xdl{k} dta',','.join(str(address(a)[k]) for a,_,_ in pages),file=f)
        print('page_palette dta',','.join(str(i) for _,i,_ in pages),file=f)
        for name,values in (
            ('caption_lo',[c&255 for _,_,c in pages]),
            ('caption_hi',[0x90+(c%4096)//256 for _,_,c in pages]),
            ('caption_bank',[0x80+c//4096 for _,_,c in pages]),
        ):
            print(name+' dta',','.join(map(str,values)),file=f)
        for op,label in [('<','lo'),('>','hi')]:
            print('pal_'+label+' dta',','.join(op+'intro_pal'+str(i) for i in range(len(palettes))),file=f)
        for i,pal in enumerate(palettes):
            (out/f'intro-pal{i}.bin').write_bytes(pal)
            print(f'intro_pal{i} ins "gen/intro-pal{i}.bin"',file=f)
    with (out/'intro-load.asm').open('w') as f:
        for start in range(0,len(vram),4096):
            bank = start//4096
            name = f'intro-bank{bank:02x}.bin'
            (out/name).write_bytes(vram[start:start+4096].ljust(4096,b'\0'))
            print(f' org banknum\n dta {bank}\n org $a000\n ins "gen/{name}"\n ini upload',file=f)


def write_cards(path, headers, story_count, pilot_count, ship_inks):
    # Five-column native terminal glyphs with one blank tracking column.
    chars="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    columns=[
      "7e1111117e","7f49494936","3e41414122","7f4141221c","7f49494941",
      "7f09090901","3e4149497a","7f0808087f","00417f4100","2040413f01",
      "7f08142241","7f40404040","7f020c027f","7f0408107f","3e4141413e",
      "7f09090906","3e4151215e","7f09192946","4649494931","01017f0101",
      "3f4040403f","1f2040201f","7f2018207f","6314081463","0304780403",
      "6151494543","3e5149453e","00427f4000","4261514946","2141454b31",
      "1814127f10","2745454539","3c4a494930","0171090503","3649494936","064949291e"]
    glyphs=dict(zip(chars,map(bytes.fromhex,columns)))
    for c,code in {" ":"0000000000",".":"0000606000",",":"0000503000",
                   ":":"0000363600","'":"0000030000",'"':"0003000300",
                   "?":"0201510906","-":"0808080808","/":"2010080402",
                   '[':"1e0505255e",'\\':"1f15153551",']':"7f48444040",
                   "<":"0814224100",">":"0041221408"}.items():
        glyphs[c]=bytes.fromhex(code)
    with path.open('w') as f:
        print('brief_story_count =',story_count,file=f)
        print('brief_pilot_count =',pilot_count,file=f)
        print('brief_credits_card =',story_count+pilot_count if pilot_count else 255,file=f)
        print('brief_ship_inks dta',','.join(map(str,ship_inks)),file=f)
        for k,key in enumerate(('brief_hdr_lo','brief_hdr_hi','brief_hdr_bank')):
            print(key,'dta',','.join(str(h[k]) for h in headers),file=f)
        for y in range(8):
            row=[sum(((col>>y)&1)<<(7-x) for x,col in enumerate(glyphs.get(chr(i+32).upper(),glyphs[' ']))) for i in range(96)]
            print('brief_font'+str(y),'dta',','.join(map(str,row)),file=f)
        for op,key in (('<','brief_font_lo'),('>','brief_font_hi')):
            print(key,'dta',','.join(op+'brief_font'+str(y) for y in range(8)),file=f)

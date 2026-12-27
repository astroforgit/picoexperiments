"""Cartridge-only victory window, four large pictures (320x204, 255 colours) and five text pages."""
from pathlib import Path
from PIL import Image, ImageDraw
from make_entries import FONT, keys, letter, palette

ART = Path(__file__).resolve().parents[1] / 'art-exchange/endings/epilog'
poem = [s.splitlines() for s in (ART / 'Dusiolek-epilog.txt').read_text(encoding='utf8').strip().split('\n\n')[1:]]
assert list(map(len, poem)) == [4, 4, 4, 4, 2]

def encode(line):
    line = line.replace('—', '-').replace('„', '"').replace('”', '"')
    return ''.join('^' + c.lower() if c.isupper() else c for c in line)

def rows(lines):
    for line in lines:
        def fits(s):
            k = keys(encode(s))
            return len(k) <= 31 and sum(FONT[c][1] for c in k) <= 114
        if fits(line):
            yield encode(line)
            continue
        choices = [(line[:i], line[i+1:]) for i,c in enumerate(line) if c == ' ' and fits(line[:i]) and fits(line[i+1:])]
        a,b = min(choices, key=lambda pair: abs(len(pair[0])-len(pair[1])) - 6*(pair[0][-1] in ',.!?'))
        yield encode(a)
        yield encode(b)

def victory(vram):
    # PG_WIN at $36000 + 3*512. Keep the standalone XEX ending intact.
    page = bytearray([255]*512)
    lines = list(rows(poem[0]))
    assert len(lines) <= 9
    for i,line in enumerate(lines):
        data = bytes(list(FONT).index(k) for k in keys(line))
        page[i*32:i*32+len(data)] = data
    page[384] = len(lines)
    return vram[:0x36600] + bytes(page) + vram[0x36800:]

def picture(im):
    # 320x204 pixels, then at $ff00 the display list that shows them with palette 2.  Colour 0 is see-through.
    im = im.convert('RGB').resize((320,213),Image.LANCZOS).crop((0,4,320,208))
    im = im.quantize(255,Image.MEDIANCUT,dither=Image.FLOYDSTEINBERG)
    pal = bytes(im.getpalette()).ljust(765,b'\0')[:765]
    xdl = bytes([0x24,0x08,17,0x21,0xff, 0x62,0x80,203,0,0,4,64,1])      # 18 empty lines, then 204 of 320 bytes
    return bytes(p+1 for p in im.getdata()) + xdl.ljust(256,b'\0'), bytes(3) + pal

def pages():
    sheet = Image.open(ART / 'Dusiolek-epilog.png').convert('RGB')
    w,h = sheet.width//2, sheet.height//2
    large, raw, pals, pals2 = bytearray(), bytearray(), bytearray(), bytearray()
    for i,part in enumerate([0,poem[1],1,poem[2],poem[3][:2],2,poem[3][2:],3,poem[4]]):
        if isinstance(part,int):
            data, colours = picture(sheet.crop((part%2*w+3, part//2*h+3, part%2*w+w-3, part//2*h+h-3)))
            large.extend(data)
            pals2.extend(colours)
            continue
        im = Image.new('RGB',(128,128),(17,12,24))
        d = ImageDraw.Draw(im)
        gold = (223,156,62)
        d.rectangle((1,1,126,126),outline=(111,67,36))
        letter(im, '^morał' if i==8 else '^dusiołek', 7, 2)
        d.line((28,22,99,22),gold)
        lines = list(rows(part))
        assert len(lines)<=8
        for n,line in enumerate(lines):
            letter(im,line,68-5*len(lines)+10*n,1)
        letter(im, f'{i+1}/9   ^f^i^r^e',114,1)
        im = im.quantize(96,Image.MEDIANCUT,dither=Image.NONE).convert('RGB')
        colours = sorted(set(im.getdata()))
        idx = {c:j+64 for j,c in enumerate(colours)}
        raw.extend(idx[c] for c in im.getdata())
        pals.extend(palette(colours))
    return bytes(large + raw + pals.ljust(0xa00,b'\xff') + pals2.ljust(8192-0xa00,b'\xff'))

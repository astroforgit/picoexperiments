#!/usr/bin/env python3
"""Extract the PNG cartridge and expand the four streams used by its Lua bootstrap."""
from pathlib import Path
import sys
from PIL import Image

HERE = Path(__file__).resolve().parent.parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / 'scrip'))
import pico_convert as pc

PNG = ROOT / 'new' / 'praxis_fighter_x-2.p8.png'
PAL = [(0, 0, 0), (29, 43, 83), (126, 37, 83), (0, 135, 81), (171, 82, 54),
       (95, 87, 79), (194, 195, 199), (255, 241, 232), (255, 0, 77),
       (255, 163, 0), (255, 255, 39), (0, 231, 88), (41, 173, 255),
       (131, 118, 156), (255, 119, 168), (255, 204, 170)]

raw = pc.cart_bytes(PNG)
cart = raw[:0x8000]
fmt, p8, code = pc.build_p8(raw)
out = HERE / 'pico'
out.mkdir(exist_ok=True)
(out / 'cart.bin').write_bytes(cart)
# Preserve the bits used as compressed data, including silent-channel payloads.
p8 = p8.split(b'__music__\n')[0] + b'__music__\n'
for offset in range(0x3100,0x3200,4):
    a,b,c,d = cart[offset:offset+4]
    flags = (a>>7) | ((b>>7)<<1) | ((c>>7)<<2) | ((d>>7)<<3)
    p8 += f'{flags:02x} {a&127:02x}{b&127:02x}{c&127:02x}{d&127:02x}\n'.encode()
glyphs = {16:'▮',19:'⁙',128:'█',129:'▒',132:'░',151:'❎',255:'◝'}
def as_text(data):
    return ''.join(glyphs[c] if c >=127 or 16<=c<=31 else chr(c) for c in data).encode('utf8')
p8=p8.replace(code,as_text(code),1)
(out / 'praxis_fighter_x-2.p8').write_bytes(p8)
(out / 'praxis_fighter_x-2.lua').write_bytes(as_text(code))


# nm() in the original cart reads four consecutive MSB-first LZW streams.
bit = 0
def unpack_stream(size):
    global bit
    table = [bytes([i]) for i in range(256)]
    width = 9
    result = bytearray()
    previous = b""
    while len(result) < size and bit < 17149 * 8:
        offset, shift = divmod(bit, 8)
        codeword = (int.from_bytes(cart[offset:offset+3], "big") >> (24-shift-width)) & ((1 << width)-1)
        bit += width
        if codeword == len(table) and previous:
            word = previous + previous[:1]
        else:
            assert codeword < len(table), (size,bit,codeword,len(table),len(result),width)
            word = table[codeword]
        result.extend(word)
        if previous:
            table.append(previous + word[:1])
            if len(table) == (1 << width)-1:
                width += 1
        previous = word
    assert len(result) == size or bit >= 17149 * 8
    return bytes(result)

gfx, tilemap, sound, definitions = [unpack_stream(size) for size in (8192,4096,4864,25000)]
cart = gfx + tilemap + sound
(out / 'runtime.bin').write_bytes(cart)
for name,start,end in [('flags',0x3000,0x3100),('music',0x3100,0x3200),('sfx',0x3200,0x4300)]:
    (out / (name+'.bin')).write_bytes(cart[start:end])
(out / 'definitions.txt').write_bytes(definitions + code.split(b'eX=[[',1)[1].split(b']]',1)[0])
(out / 'level.txt').write_bytes(code.split(b'eY=[[',1)[1].split(b']]',1)[0])
def pix(x, y):
    b = cart[y * 64 + x // 2]
    return b >> 4 if x & 1 else b & 15


img = Image.new('RGB', (128, 128))
img.putdata([PAL[pix(x, y)] for y in range(128) for x in range(128)])
img.save(out / 'praxis_fighter_x-2_gfx.png')
img.resize((512, 512), Image.NEAREST).save(out / 'praxis_fighter_x-2_gfx_x4.png')

m = Image.new('RGB', (1024, 256))
for ty in range(32):
    for tx in range(128):
        t = cart[0x2000 + ty * 128 + tx]
        if t == 0:
            continue
        sx, sy = (t % 16) * 8, (t // 16) * 8
        for y in range(8):
            for x in range(8):
                m.putpixel((tx * 8 + x, ty * 8 + y), PAL[pix(sx + x, sy + y)])
m.save(out / 'praxis_fighter_x-2_map.png')
print(f'{PNG.name}: {fmt} code, {len(code)} bytes of Lua')

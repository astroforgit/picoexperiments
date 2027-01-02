#!/usr/bin/env python3
"""Builds Dusiolek-standard.car: the stock Atari version, a 1 MB AtariMax MaxFlash cartridge (CART type 42).

    python3 tools/build.py          (needs MADS, numpy, Pillow)

Converts the pictures and texts of the VBXE version (tools/art.py), arranges the rules
(tools/port.py), assembles dusiolek.asm and packs everything into 128 banks of 8K.
"""
from multiprocessing import Pool
from pathlib import Path
import json
import re
import struct
import subprocess
import sys

HERE = Path(__file__).resolve().parents[1]
LICH = HERE.parent
GEN = HERE / 'gen'
sys.path.insert(0, str(HERE / 'tools'))
import art
import lichdata as LD
import lairs as LR
sys.path.insert(0, str(LICH / 'cartridge'))
import epilogue
from musicbank import player

BANK = 8192
# name, banks; bank 0 and 127 hold the loader
PLAN = [('RAM', 4), ('I', 1), ('Q', 1), ('P', 1), ('V', 1), ('E', 1), ('TEXT', 3), ('LAIR', 12), ('SPR', 8), ('SPRM', 8),
        ('GLYPH', 2), ('HERO', 1), ('SHAD', 1), ('PICS', 16), ('PALS', 3), ('PALN', 3), ('FULL', 18), ('MUS', 1)]
AT, _n = {}, 1
for _name, _count in PLAN:
    AT[_name] = _n
    _n += _count
USED = _n
assert USED <= 127

GLYPHS = LD.parse_font(LD.lua_source())
GIDX = {key: i for i, (key, _, _) in enumerate(GLYPHS)}
G_BAR, G_HEART, G_SWORD = 114, 115, 116
assert len(GLYPHS) <= 118       # 118 and 121 to 127 are signs that art.letters draws
HERO_FIRST, HERO_N, WPN_FIRST, WPN_N = 232, 12, 76, 52


def enc(text):
    """Game spelling ('^' before a capital) -> letter numbers."""
    out, i = [], 0
    while i < len(text):
        key = text[i:i + 2] if text[i] == '^' else text[i] + ' '
        out.append(GIDX[key])
        i += 2 if text[i] == '^' else 1
    return out


def plain(text):
    return enc(''.join('^' + c.lower() if c.isupper() else c for c in
                       text.replace('—', '-').replace('„', '"').replace('”', '"')))


def dta(name, values, width=16):
    values = list(values)
    return '\n'.join([name] + ['        dta ' + ','.join(str(v & 255) for v in values[i:i + width])
                               for i in range(0, len(values), width)]) + '\n'


# ---------------------------------------------------------------- letters
def bits(rows):
    return [int(r.replace('.', '0').replace('#', '1'), 2) for r in rows.split('/')]


SIGN = {
    G_BAR: '...##.../' * 7 + '...##...',
    G_HEART: '......../.##.##../#######./#######./.#####../..###.../...#..../........',
    G_SWORD: '......../.....##./....##../#..##.../.###..../..##..../.#..#.../........',
    GIDX['& ']: '......../.##.##../#######./#######./.#####../..###.../...#..../........',
    GIDX['$ ']: '......../.....##./....##../#..##.../.###..../..##..../.#..#.../........',
}
ACCENT = {     # letter: (model in the machine's set, points added)
    'ą ': ('a ', {7: 0x06}), '^ą': ('^a', {7: 0x06}), 'ć ': ('c ', {0: 0x0c, 1: 0x18}), '^ć': ('^c', {0: 0x0c}),
    'ę ': ('e ', {7: 0x0c}), '^ę': ('^e', {7: 0x0c}), 'ł ': ('l ', {3: 0x1c, 4: 0x38}), '^ł': ('^l', {3: 0x78, 4: 0xe0}),
    'ń ': ('n ', {0: 0x0c, 1: 0x18}), '^ń': ('^n', {0: 0x0c}), 'ó ': ('o ', {0: 0x0c, 1: 0x18}), '^ó': ('^o', {0: 0x0c}),
    'ś ': ('s ', {0: 0x0c, 1: 0x18}), '^ś': ('^s', {0: 0x0c}), 'ź ': ('z ', {0: 0x0c, 1: 0x18}), '^ź': ('^z', {0: 0x0c}),
    'ż ': ('z ', {0: 0x18}), '^ż': ('^z', {0: 0x18}),
}
ORN = [        # one ornament of 16x8 points, four characters
    '.1......1......1',
    '1.1..1.1.1..1.1.',
    '..1.1...1..1.1..',
    '33313333133331333'[:16],
    '33133331333313333'[:16],
    '..1.1...1..1.1..',
    '1.1..1.1.1..1.1.',
    '.1......1......1',
]


def title_data():
    out = []
    rows = []
    for n, rows_ in SIGN.items():
        rows.append([n, 0x80, *bits(rows_)])
    for key, (model, add) in ACCENT.items():
        rows.append([GIDX[key], GIDX[model], *[add.get(y, 0) for y in range(8)]])
    out.append(dta('glyph_dat', [v for r in rows for v in r] + [0x80], 10))
    orn = []
    for c in range(4):
        for row in ORN:
            v = 0
            for ch in row[c * 4:c * 4 + 4]:
                v = v << 2 | int(ch.replace('.', '0'))
            orn.append(v)
    orn += [0] * 16                         # beside a picture: nothing
    out.append(f'ORN_N = {len(orn) // 8}')
    out.append(dta('orn_dat', orn, 8))
    out.append(dta('lair_pal', [v for c in art.LAIR_COLOURS for v in c], 4))
    author = plain('Autor: Astrofor')
    left = (40 - len(author)) // 2
    out.append(dta('s_author40', ([0] * left + author + [0] * 40)[:40], 40))
    # the epilogue: 12 rows of 40 per page
    poem = epilogue.poem
    pages = [poem[1], poem[2], poem[3][:2], poem[3][2:], poem[4]]
    blob = []
    for n, lines in enumerate(pages):
        rows = []
        for line in lines:
            if len(line) <= 38:
                rows += [line]
                continue
            cuts = [i for i, c in enumerate(line) if c == ' ' and i <= 38 and len(line) - i - 1 <= 36]
            i = min(cuts, key=lambda i: abs(2 * i - len(line)) - 12 * (line[i - 1] in ',.!?'))
            rows += [line[:i], '  ' + line[i + 1:]]
        assert len(rows) <= 8, rows
        head = 'Morał' if n == 4 else 'Dusiołek'
        rows = [head, '', *([''] if len(rows) < 7 else []), *rows]
        rows += [''] * (11 - len(rows)) + [f'{2 * n + 2 if n < 2 else [5, 7, 9][n - 2]}/9']
        assert len(rows) == 12
        wide = max(len(r) for r in rows[2:11])
        out.append(f'en_t{n}')
        for y, r in enumerate(rows):
            g = plain(r)
            left = (40 - (wide if 2 <= y < 11 else len(r))) // 2
            out.append('        dta ' + ','.join(map(str, ([0] * left + g + [0] * 40)[:40])))
    out.append('en_lo   dta ' + ','.join(f'<en_t{n}' for n in range(5)))
    out.append('en_hi   dta ' + ','.join(f'>en_t{n}' for n in range(5)))
    out.append(':32 dta 0       ; (a page is read as 512 bytes)')
    return '\n'.join(out) + '\n'


# ---------------------------------------------------------------- tables and strings
ACCENT_PROPS = ('chest', 'altar', 'lever', 'spikes', 'anvil', 'well', 'npc', 'fetch', 'grave', 'door', 'gate')


def tables(game):
    text = (LICH / 'gen/tables.asm').read_text()
    blocks, kept = re.split(r'\n(?=[a-zA-Z_]\w*\n|[a-zA-Z_]\w* (?:=|dta))', text), []
    code = '\n'.join(p.read_text() for p in [*(HERE / 'src').glob('*.asm'), *(LICH / 'src').glob('*.asm')]
                     if not (p.parent == LICH / 'src' and p.name in ('draw.asm', 'vbxe.asm', 'lair.asm', 'late.asm', 'stage.asm',
                                                                     'scenery.asm', 'floors.asm')))
    gone = []
    for b in blocks:
        name = re.match(r'[a-zA-Z_]\w*', b)
        if name and name[0] in ('tall_top', 'tall_page', 'title_pal', 'pal_r', 'pal_g', 'pal_b', 'fade_tab') \
                or name and name[0].startswith('lair'):
            gone.append(name[0])
        elif name and not re.search(rf'\b{name[0]}\b', code):
            gone.append(name[0])
        else:
            kept.append(b)
    out = ['\n'.join(kept)]
    # the tall things: their upper halves are sprites, those of the lairs in the lair's own bank
    over = {int(k): v['top'] for k, v in game['overhangs'].items() if v['enabled']}
    base = [int(v) for v in re.search(r'tall_base\n\s+dta ([\d,]+)', text)[1].split(',')]
    top, page = [], []
    for n in base:
        own = {v: k for k, v in LR.SAME.items()}.get(n, n)
        if own in LR.BASES:
            top.append(64 + LR.BASES.index(own))
            page.append(0x81)
        else:
            top.append(over[n] & 255)
            page.append((over[n] >> 8) + 1)
    out += [dta('tall_top', top), dta('tall_page', page)]
    at = [0] * 128
    for n in (2, 35, 39, 43):
        at[n] = 1
    at[54] = at[55] = 2
    for n in base:
        at[n] = 0x80
    out.append(dta('tile_at', at))
    accent = [0]
    for m in game['monsters']:
        warm = not m['prop'] or any(w in m.get('role', '') for w in ACCENT_PROPS)
        accent.append(0x80 if warm else 0)
    out.append(dta('m_accent', accent))
    out += [f'G_BAR = {G_BAR}', f'G_HEART = {G_HEART}', f'G_SWORD = {G_SWORD}', 'GL_DOTS = 118', 'GL_BAR = 120', f"GL_QUEST = {GIDX['? ']}"]
    (GEN / 'tables.asm').write_text('\n'.join(out) + '\n')
    return gone


ITEM_TEXTS = {
    's_ii_junk': 'Nikt nie wie, na co to komu.', 's_ii_fetch': 'Ktoś za tym płacze.',
    's_ii_wpn': 'Tajemnica. Załóż, to się okaże.', 's_ii_food': 'Tajemnica. Użyj, to się okaże.',
    's_ii_bad': 'Lewizna: wyjdzie ci bokiem.', 's_ii_heal': 'Leczy: ', 's_ii_max': 'Zdrowie na zawsze: +',
    's_ii_hit': 'Cios +', 's_ii_stuck': ', przyrasta do łapy', 's_ii_now': ' (w łapie: +', 's_ii_end': ')',
    's_ii_none': '', 's_ii_st2': ' i truje', 's_ii_st3': ' i mąci', 's_ii_st4': ' i kamieni', 's_ii_st5': ' i wysysa',
}


def strings():
    out = [re.sub(r'(?m)^s_empty .*\n', '', (LICH / 'gen/strings.asm').read_text())]
    for label, text in (('s_awans', 'awans: '), ('hdr_1', 'Urok: '), ('hdr_3', 'Nazwane: '), ('hdr_5', 'Masz: ')):
        out.append(f'{label} dta ' + ','.join(map(str, plain(text) + [255])))
    out.append('s_empty dta ' + ','.join(map(str, plain('-') + [255])))
    say = lambda label, text, wide=0: f'{label} dta ' + ','.join(map(str, plain(text.center(wide) if wide else text) + [255] * (not wide)))
    assert all(len(t) <= 38 for t in ITEM_TEXTS.values())
    (GEN / 'maptext.asm').write_text('\n'.join([say('s_map_hint', 'SELECT: mapa   SPACJA: kto tu straszy'),
                                                say('s_map_key', '<  miga: Dusiołek   żółte: schody  >', 40)]) + '\n')
    (GEN / 'iteminfotext.asm').write_text('\n'.join([say(*t) for t in ITEM_TEXTS.items()]
        + [f'ii_st_{k} dta ' + ','.join([f'{c}s_ii_none'] * 2 + [f'{c}s_ii_st{n}' for n in range(2, 6)]) for k, c in (('lo', '<'), ('hi', '>'))]) + '\n')
    (GEN / 'strings.asm').write_text('\n'.join(out) + '\n')


def story(intro):
    """The story before floor 1, a page for every four verses: a verse of 13 syllables breaks after
    the seventh, as it is spoken, and not where the narrow window of the VBXE version ends."""
    text = LD.load_game(None)['windows']['ml_intro']
    verses = []
    for line in text:
        if line.lstrip('"')[0] == '^':
            verses.append(line)
        else:
            verses[-1] += ' ' + line
    pages = [verses[i:i + 4] for i in range(0, len(verses), 4)]
    assert len(pages) == int(re.search(r'INTRO_PAGES = (\d+)', (LICH / 'gen/intro.asm').read_text())[1])
    for n, page in enumerate(pages):
        rows = []
        for v in page:
            cuts = {}
            for i, c in enumerate(v):
                if c == ' ':
                    sounds = re.sub('i(?=[aąeęoóu])', '', v[:i].lower())
                    cuts[i] = len(re.findall('[aąeęioóuy]', sounds))
            i = min(cuts, key=lambda i: abs(cuts[i] - 7))
            rows += [v[:i], '  ' + v[i + 1:]]
        rows += [''] * (9 - len(rows)) + [f'{n + 1}/{len(pages)}  >']
        for y, row in enumerate(rows):
            g = enc(row)
            assert len(g) < 32, row
            intro[n * 512 + y * 32:n * 512 + y * 32 + 32] = bytes(g + [255] * (32 - len(g)))


# ---------------------------------------------------------------- what the hero sees
def sight(n):
    """For each field of the square n+1 around him: the fields between, as src/entity.asm (los) goes."""
    out = []
    for ty in range(-n - 1, n + 2):
        for tx in range(-n - 1, n + 2):
            d = tx * tx + ty * ty
            if d > n * n:
                out.append(0x80 if d < (n + 2) ** 2 else 0xff)
                continue
            x = y = 0
            dx, dy, sx, sy = abs(tx), abs(ty), 1 if tx >= 0 else -1, 1 if ty >= 0 else -1
            err, way = dx - dy, []
            while (x, y) != (tx, ty):
                if x or y:
                    way.append((y + n - 1) * (2 * n - 1) + x + n - 1)
                e2 = 2 * err
                if e2 > -dy:
                    err, x = err - dy, x + sx
                if e2 < dx:
                    err, y = err + dx, y + sy
            out += [len(way), *way]
    assert len(out) <= 256
    return f'SIGHT   = {n}\n' + dta('sight_tab', out)


# ---------------------------------------------------------------- the cartridge
def segments(xex):
    data, at, out = xex.read_bytes(), 0, []
    while at < len(data):
        lo, = struct.unpack_from('<H', data, at)
        at += 2
        if lo == 0xffff:
            continue
        hi, = struct.unpack_from('<H', data, at)
        at += 2
        out.append((lo, data[at:at + hi - lo + 1]))
        at += hi - lo + 1
    return out


def mads(source, *args):
    r = subprocess.run(['mads', source, *args], cwd=HERE, capture_output=True, text=True)
    if r.returncode:
        sys.exit('\n'.join((r.stdout + r.stderr).splitlines()[:60]))
    return r.stdout


def main():
    GEN.mkdir(exist_ok=True)
    game = json.loads((LICH / 'data/game.json').read_text())
    rom = bytearray(b'\xff' * (128 * BANK))

    def store(name, data, bank=0, limit=None):
        at = (AT[name] + bank) * BANK
        size = dict(PLAN)[name]
        assert bank * BANK + len(data) <= size * BANK, f'{name} overflows: {len(data)}'
        rom[at:at + len(data)] = data

    # ---- texts: 4K banks of the VBXE version
    intro = bytearray((LICH / 'data/intro.bin').read_bytes())
    story(intro)
    vram = epilogue.victory(bytes(0x34000) + bytes(intro) + bytes(0x40000 - 0x34000 - len(intro)))
    parts = [(0x34, vram[0x34000:0x35000]), (0x35, vram[0x35000:0x36000]), (0x36, vram[0x36000:0x37000]),
             (0x2a, (LICH / 'data/visitors.bin').read_bytes()[:4096]),
             (0x24, bytes(0x800) + (LICH / 'data/verses.bin').read_bytes())]
    store('TEXT', b''.join(p for _, p in parts))
    # ---- pictures
    pages = art.sheet()
    lairs = LR.drawn()
    for floor in range(1, 13):
        store('LAIR', art.lair_bank(lairs[floor], pages), floor - 1)
    for p, cells in enumerate(pages):
        block = []
        for n, one in enumerate(cells):
            four = [c for c in cells[n // 4 * 4:n // 4 * 4 + 4] for c in c] if p == 1 or p == 0 and n >= 192 else one
            block.append(art.sprite(one, art.levels(four)) if any(one) else bytes(64))
        store('SPR', b''.join(block), p * 2)
        store('SPRM', b''.join(map(art.mirrored, block)), p * 2)
    for n, data in enumerate(art.letters(GLYPHS)):
        store('GLYPH', data, n)
    # green body, brown and dark clothes, light in both; the weapon: metal, wood and gold
    hero = [art.players(pages[0][HERO_FIRST + n], {3, 11, 13}, {4, 2, 8, 9, 1, 5})
            for n in range(HERO_N)]
    wpn = [art.players(pages[0][WPN_FIRST + n], {6, 7, 13, 12, 5}, {4, 2, 8, 9, 3}) for n in range(WPN_N)]
    store('HERO', b''.join(hero + [art.players_mirrored(d) for d in hero] + wpn + [art.players_mirrored(d) for d in wpn]))
    store('SHAD', art.ground())
    for floor in range(1, 13):                          # fields that look the same share a slot
        at = (AT['LAIR'] + floor - 1) * BANK
        lit = [bytes(rom[at + n * 32:at + n * 32 + 32]) for n in range(64)]
        seen, same = {bytes(32): 0}, []
        for dim in (0, 128):
            for n in range(64):
                same.append(seen.setdefault(bytes(c >> 1 & 0x55 for c in lit[n]) if dim else lit[n], n + dim))
        at = AT['SHAD'] * BANK + 0x800 + (floor - 1) * 128
        rom[at:at + 128] = bytes(same)
    with Pool() as pool:
        full = pool.map_async(art._screen, art.screens(), 1)
        small = pool.map_async(art._window, sorted(art.small_pictures().items()), 4)
        small, full = small.get(), full.get()
    for (n, _), data in zip(sorted(art.small_pictures().items()), small):
        at = (AT['PICS'] + n // 8) * BANK + n % 8 * 1024
        assert n != 64
        data = bytearray(data)
        for c in data[512:520]:                         # the colours come a little late in the first line
            data[(c & 63) * 8] = 0
        rom[at:at + len(data)] = data
    at = (AT['PICS'] + 8) * BANK                        # picture 64: nothing
    rom[at:at + 1024] = bytes(1024)
    shades = b''
    for k in range(8):
        shades += bytes((y & 0xf0 | (y & 15) - 2 * k) if (y & 15) >= 2 * k and k < 6 else 0 for y in range(256))
    for b in range(3):
        rom[(AT['PALS'] + b) * BANK + 0x1800:(AT['PALS'] + b + 1) * BANK] = shades
    for n, (data, cols) in enumerate(full):
        store('FULL', data[:102 * 40].ljust(4096, b'\0') + data[102 * 40:], n)
        cols = cols + [[0, 0, 0]] * (192 - len(cols))
        at = (AT['PALS'] + n // 6) * BANK + n % 6 * 1024
        rom[at:at + 576] = bytes(c[i] for i in range(3) for c in cols)
    a, n = AT['PALS'] * BANK, 3 * BANK                  # NTSC shows each hue one step further
    rom[a + n:a + 2 * n] = rom[a:a + n]
    ntsc = bytes(v if v < 16 else v & 15 | max(16, v + 16 & 0xf0) for v in shades)
    for b in range(3):
        rom[(AT['PALN'] + b) * BANK + 0x1800:(AT['PALN'] + b + 1) * BANK] = ntsc
    # ---- the program
    (GEN / 'layout.asm').write_text('; generated by tools/build.py\n' + ''.join(f'BANK_{n} = {b}\n' for n, b in AT.items())
                                    + f'HERO_FIRST = {HERO_FIRST}\nHERO_N = {HERO_N}\nWPN_FIRST = {WPN_FIRST}\nWPN_N = {WPN_N}\n'
                                    + f'TEXT_N = {len(parts)}\n')
    gone = tables(game)
    strings()
    with (GEN / 'tables.asm').open('a') as f:
        f.write(dta('text_id', [i for i, _ in parts]) + dta('text_hi', [0xa0 + n % 2 * 16 for n in range(len(parts))])
                + dta('text_bk', [AT['TEXT'] + n // 2 for n in range(len(parts))]))
    (GEN / 'sightdata.asm').write_text(sight(4))
    (GEN / 'titledata.asm').write_text(title_data())
    player()
    subprocess.run([sys.executable, 'tools/port.py'], cwd=HERE, check=True)
    print('\n'.join(l for l in mads('dusiolek.asm', '-o:gen/dusiolek.xex', '-t:gen/dusiolek.lab', '-l:gen/dusiolek.lst').splitlines()
                    if 'end' in l))
    ram, bank = {}, None
    for lo, data in segments(GEN / 'dusiolek.xex'):
        if lo == 0x100:
            bank = data[0]
        elif lo == 0x2e0:
            run, = struct.unpack('<H', data)
        elif bank is None:
            ram[lo] = data
        else:
            assert lo >= 0xa000, hex(lo)
            at = bank * BANK + lo - 0xa000
            rom[at:at + len(data)] = data
    assert list(ram) == [0x2000], [hex(a) for a in ram]
    code = ram[0x2000]
    store('RAM', code)
    assert len(code) <= 3 * BANK
    sfx = (LICH / 'data/sfx.bin').read_bytes()
    first = int(re.search(r'SFX_LEN1 = (\d+)', (LICH / 'gen/tables.asm').read_text())[1])
    store('RAM', sfx[:first].ljust(0x1000, b'\0') + sfx[first:].ljust(0x300, b'\0'), 3)    # (zeros: variables of the music)
    (GEN / 'boot.asm').write_text(f'CODE_PAGES = {(len(code) + 255) // 256}\nRUN = {run}\nBANK_RAM = {AT["RAM"]}\n')
    mads('src/cart.asm', '-o:gen/boot.bin', '-l:gen/boot.lst')
    boot = (GEN / 'boot.bin').read_bytes()
    assert boot[0] == 0x60 and len(boot) < BANK - 6
    boot = boot.ljust(BANK - 6, b'\xff') + struct.pack('<HBBH', 0xa001, 0, 4, 0xa000)
    for b in (0, 127):
        rom[b * BANK:(b + 1) * BANK] = boot
    data = bytes(rom)
    assert len(data) == 1 << 20
    (HERE / 'Dusiolek-standard.car').write_bytes(struct.pack('>4sIII', b'CART', 42, sum(data) & 0xffffffff, 0) + data)
    print(f'Dusiolek-standard.car: {USED + 1} of 128 banks used; tables left out: {len(gone)}')


if __name__ == '__main__':
    main()

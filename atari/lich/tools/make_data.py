#!/usr/bin/env python3
"""Build the data of the Lich King VBXE port from a game description.

The game description is data/game.json (the editor's export format, see
tools/lichdata.py).  When it is missing, the default is built from the
cartridge (pico/cart.bin, pico/lich.lua) and written there first; that
default produces exactly the original game.

Writes:
  data/gfx.bin      8192 bytes  sprite sheet (sprites 0..255), 4 bpp
  data/gfx2.bin     4096 bytes  second sprite page (sprites 256..383), 4 bpp
  data/stage.bin              font masks and the three XDLs (VRAM $0C000)
  data/floors.bin             hand-made floors, RLE (VRAM $3E000)
  data/sfx.bin                sound effects (see src/sound.asm)
  data/faces.bin              portraits of the speaking characters (VRAM $2E000)
  gen/quests.asm              missions: rules and verses for src/quest.asm
  gen/params.asm              rule constants (P_...)
  gen/tables.asm              game tables, palettes, glyph widths
  gen/strings.asm             every text, as glyph strings

    python3 tools/make_data.py [game.json]
"""
from pathlib import Path
import math
import json
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
import lichdata as LD
import lairs as LR

HERE = LD.HERE
cart = LD.cart_bytes()
lua = LD.lua_source()
game = LD.load_game(sys.argv[1] if len(sys.argv) > 1 else None)
P = game['params']
(HERE / 'data').mkdir(exist_ok=True)
(HERE / 'gen').mkdir(exist_ok=True)


def dta(name, values, width=16):
    lines = [f'{name}']
    for i in range(0, len(values), width):
        lines.append('        dta ' + ','.join(str(v & 255) for v in values[i:i + width]))
    return '\n'.join(lines) + '\n'


def fail(msg):
    raise SystemExit('game.json: ' + msg)


# ---------------------------------------------------------------- font
GLYPHS = LD.parse_font(lua)
GIDX = {key: i for i, (key, _, _) in enumerate(GLYPHS)}


def enc(s, what=''):
    out = []
    i = 0
    while i < len(s):
        ch = s[i]
        if ch == '^':
            key = s[i:i + 2]
            i += 1
        else:
            key = ch + ' '
        if key not in GIDX:
            fail(f'character {key.strip()!r} has no glyph ({what}: {s!r})')
        out.append(GIDX[key])
        i += 1
    return out


# ---------------------------------------------------------------- graphics
sheet = game['sheet']
sheet2 = list(game['sheet2'])
wall_decor = game.get('wall_decorations', True)
if wall_decor:
    art=json.loads((HERE/'data/wall-decorations.json').read_text())
    occupied={n for m in game['monsters'] for n in range(m['anim'],m['anim']+4)} | {p['top'] for p in game.get('overhangs',{}).values()}
    for k,kind in enumerate(['torch','banner']):
        rows=art[kind]+['00000000']*4
        for part in range(2):
            n=380+2*k+part;x=(n&15)*8;y=((n-256)//16)*8
            if n in occupied or any(int(row[x:x+8],16) for row in sheet2[y:y+8]):fail('wall decorations need free sprites 380..383; disable wall_decorations or free those slots')
            for dy,row in enumerate(rows[part*8:part*8+8]):sheet2[y+dy]=sheet2[y+dy][:x]+row+sheet2[y+dy][x+8:]
if len(sheet) != 128 or len(sheet2) != LD.SHEET2_ROWS:
    fail('sheet must have 128 rows, sheet2 64 rows')
for n, who in ((171, 'npcs:9'), (176, 'visitors:3'), (177, 'visitors:4')):     # three of the later characters
    kind, i = who.split(':')
    if len(game.get(kind, [])) > int(i):
        sheet = list(sheet)
        for y, row in enumerate(game[kind][int(i)]['sprite']):
            at = n // 16 * 8 + y
            sheet[at] = sheet[at][:n % 16 * 8] + row + sheet[at][n % 16 * 8 + 8:]
(HERE / 'data' / 'gfx.bin').write_bytes(LD.rows_to_packed(sheet))
(HERE / 'data' / 'gfx2.bin').write_bytes(LD.rows_to_packed(sheet2))

stage = bytearray(0x1000)       # VRAM $0C000: font masks, glyph g at g*4, stride 512
for g, (key, px, k) in enumerate(GLYPHS):
    for y in range(6):
        for x in range(3):
            if px[y * 3 + x]:
                stage[y * 512 + g * 4 + x] = 0xff


# XDL: 24 blank lines, then 128 rows in LR/narrow mode.  Even rows are
# shown on two TV lines and odd rows on one (192 lines in total).
def xdl(base):
    out = bytearray([0x24, 0x08, 23, 0x10, 0xff])   # OVOFF|RPTL, ATT narrow
    for r in range(128):
        addr = base + r * 128
        last = r == 127
        if r % 2 == 0:
            out += bytes([0x62, 0x20, 1])           # GMON|RPTL|OVADR, LR
        else:
            out += bytes([0x42, 0x20 | (0x80 if last else 0)])
        out += bytes([addr & 255, (addr >> 8) & 255, addr >> 16, 0, 0])
    return out


for base in (0x00000, 0x04000, 0x30000):    # three framebuffers
    x = xdl(base)
    stage += x + bytes(0x400 - len(x))

# ---------------------------------------------------------------- params
mons = game['monsters']
items = game['items']
NENT = len(mons)
NITEM = len(items)
if not 25 <= NENT <= LD.MAXENT_IDS:
    fail(f'{NENT} entity types (25..{LD.MAXENT_IDS})')
if not 1 <= NITEM <= LD.MAXITEMS:
    fail(f'{NITEM} items (1..{LD.MAXITEMS})')
if not 1 <= P['last_floor'] <= LD.MAXFLOORS:
    fail(f'last_floor must be 1..{LD.MAXFLOORS}')
prm = ['; generated by tools/make_data.py - do not edit\n']
for key, default, kind, desc in LD.PARAMS:
    v = P[key]
    name = 'P_' + key.upper()
    if kind == 'chance':
        prm.append(f'{name} = {LD.chance16(v)}        ; {desc} ({v})')
    else:
        prm.append(f'{name} = {int(v)}        ; {desc}')
prm.append(f'WALL_DECOR = {int(wall_decor)}')
prm.append(f'NENT = {NENT}')
ID_NPC = next((i for i, m in enumerate(mons, 1) if m.get('role') == 'npc'), 0)
prm.append(f'ID_NPC = {ID_NPC or 255}')
prm.append(f'NITEM = {NITEM}')
# the monster that has swallowed what a character misses, and that thing
ID_FETCH = next((i for i, m in enumerate(mons, 1) if m.get('role') == 'fetch'), 0)
ITEM_FETCH = next((i for i, it in enumerate(items, 1) if it['found'] == 'fetch'), 0)
prm.append(f'ID_FETCH = {ID_FETCH or 255}\nITEM_FETCH = {ITEM_FETCH or 255}')
ID_THIEF, ID_GRAVE = (next((i for i, m in enumerate(mons, 1) if m.get('role') == role), 0) for role in ('thief', 'grave'))
prm.append(f'ID_THIEF = {ID_THIEF or 255}\nID_GRAVE = {ID_GRAVE or 255}')
# room drift: rnd_hi thresholds for left / right / up / down
mw = game['move_weights']
tot = sum(mw)
cum = 0
thr = []
for w in mw[:3]:
    cum += w
    thr.append(min(255, round(256 * cum / tot)))
prm += [f'P_MOVE_T1 = {thr[0]}', f'P_MOVE_T2 = {thr[1]}', f'P_MOVE_T3 = {thr[2]}']
prm.append(f'P_NPIECES = {len(game["pieces"])}')
prm.append(f'P_NFLOORW = {len(game["floor_weights"])}')
(HERE / 'gen' / 'params.asm').write_text('\n'.join(prm) + '\n')

# ---------------------------------------------------------------- tables
out = ['; generated by tools/make_data.py - do not edit\n']
out.append(dta('tile_flags', game['flags']))
# Optional visual overhangs: only the existing base tile owns collision.
tall_base=[];tall_top=[];tall_page=[]
for key,prop in game.get('overhangs',{}).items():
    n=int(key);top=prop.get('top')
    if not 0<=n<256 or not isinstance(top,int) or not 0<=top<384:
        fail('overhang base/top sprite is out of range')
    if prop.get('enabled',False):
        tall_base.append(n);tall_top.append(top&255);tall_page.append((top>>8)+1)
out.append('NTALL = '+str(len(tall_base))+'\n')
out.append(dta('tall_base',tall_base or [0]))
out.append(dta('tall_top',tall_top or [0]))
out.append(dta('tall_page',tall_page or [0]))


AB = {a: 1 << i for i, a in enumerate(LD.ABILITIES)}


def col(key, f=lambda v: v):
    return [0] + [f(m[key]) for m in mons]


anim = col('anim')
for i, a in enumerate(anim[1:], 1):
    if not 0 <= a < 256 + 128:
        fail(f'monster {i}: sprite {a} out of range')
    if a >= 256 and (a & 255) > 124:
        fail(f'monster {i}: second-page sprite {a} leaves no room for 4 frames')
# (the thief's four frames stand beside the visitors)
out.append(dta('m_anim', [4 if i and i == ID_THIEF else a & 255 for i, a in enumerate(anim)]))
out.append(dta('m_page', [3 if i and i == ID_THIEF else a >> 8 for i, a in enumerate(anim)]))
out.append(dta('m_col', col('col')))
# m_prop: 0 monster, 1 prop, 2 container with food, 3 container with drinks.
# Breaking a container steps its sprite back by one, so that must be the wreck.
boxes = [m.get('container') or ('pot' if i in (4, 18, 21) else None) for i, m in enumerate(mons, 1)]
if any(b not in (None, 'pot', 'shelves') or (b and not m['prop']) for b, m in zip(boxes, mons)):
    fail("container must be 'pot' or 'shelves', on a prop")
out.append(dta('m_prop', [0] + [{'pot': 2, 'shelves': 3}.get(b, int(m['prop'])) for b, m in zip(boxes, mons)]))
decor = [m['code'] for i, m in enumerate(mons, 1) if m.get('decor', i in (4, 18)) and boxes[i - 1]]
if not decor:
    fail('at least one container needs decor: true')
out.append(f'pots_n = {len(decor)}')
out.append(dta('pots', decor))
out.append(dta('m_hp', col('hp')))
out.append(dta('m_atk', col('atk')))
out.append(dta('m_range', col('range')))
out.append(dta('m_sight', col('sight')))
out.append(dta('m_depth', col('depth')))
out.append(dta('m_enabled', [0]+[int(m.get('enabled', True) or i+1==P['boss_id'] or m['prop'] or i==0) for i,m in enumerate(mons)]))
out.append(dta('m_itemchance', col('itemchance')))
abil = col('abilities', lambda l: sum(AB[a] for a in l))
for k, lab in enumerate(('m_abil', 'm_abil2', 'm_abil3')):
    out.append(dta(lab, [(v >> (8 * k)) & 255 for v in abil]))
ic = col('itemchance')
out.append(dta('m_item_lo', [min(65535, round(v / 10 * 65536)) & 255 for v in ic]))
out.append(dta('m_item_hi', [min(65535, round(v / 10 * 65536)) >> 8 for v in ic]))
codes = col('code')
out.append(dta('m_code', codes))

for k in ('type', 'spr', 'atk', 'heal', 'hpmax', 'depth'):
    out.append(dta('i_' + k, [0] + [it[k] for it in items]))
# junk items: four equally likely effects each, and the line shown for 'nothing'
fx_tab = [0] * 4
i_line = [0]
fluff = [game['texts'].get(f'fx_{k}_{n}', '') for k in LD.JUNK_EFFECTS[1:] for n in (1, 2)]
for i, it in enumerate(items, 1):
    fx = it.get('fx') or ['nothing']
    if it['type'] == 2 and (len(fx) not in (1, 2, 4) or set(fx) - set(LD.JUNK_EFFECTS)):
        fail(f'item {i}: fx needs 1, 2 or 4 of {", ".join(LD.JUNK_EFFECTS)}')
    fx_tab += [LD.JUNK_EFFECTS.index(f) for f in (fx * 4)[:4]] if it['type'] == 2 else [0] * 4
    i_line.append(len(fluff) if it['type'] == 2 else 0)
    if it['type'] == 2:
        fluff.append(it.get('line', ''))
out.append(dta('fx_tab', fx_tab))
out.append(dta('i_line', i_line))
for src, lab in (('chest', 'list_weapons'), ('shelves', 'list_drinks'), ('pot', 'list_food'), ('junk', 'list_junk')):
    ids = [i + 1 for i, it in enumerate(items) if it['found'] == src]
    out.append(f'{lab}_n = {len(ids)}')
    out.append(dta(lab, ids or [0]))
out.append(dta('start_items', list(game['start_items']) + [0]))

out.append(dta('mul07', [(a * 0xb333) >> 16 for a in range(64)]))
xr = list(game['xp_req'])[:64] + [65535] * max(0, 64 - len(game['xp_req']))
out.append(dta('xpreq_lo', [v & 255 for v in xr]))
out.append(dta('xpreq_hi', [v >> 8 for v in xr]))


def per_floor(key):
    v = list(game[key])[:LD.MAXFLOORS]
    return [0] + v + [0] * (LD.MAXFLOORS - len(v))


# easy, medium, hard: the changed numbers of game['difficulties'] (see difficulty() in editor/play-engine.js)
levels = (game.get('difficulties') or [{}, {}, {}])[:3]
P_ = game['params']
out.append(dta('fl_budget', [(b * (100 + d.get('crowd', 0)) + 50) // 100 for d in levels for b in per_floor('budget')]))
out.append(dta('df_boss', [d.get('boss_hp', mons[P_['boss_id'] - 1]['hp']) for d in levels]))
out.append(dta('df_near', [d.get('boss_near_atk', P_['boss_near_atk']) for d in levels]))
out.append(dta('df_heal', [d.get('boss_heal', P_['boss_heal']) for d in levels]))
out.append(dta('df_rest', [{0: 0, 2: 1, 4: 2, 8: 3}[d.get('rest', 0)] for d in levels]))
out.append(dta('fl_level', [1] + (list(game.get('floor_level', [])) + list(range(1, 16))[len(game.get('floor_level', [])):])[:LD.MAXFLOORS]))
out.append(dta('fl_mimic', per_floor('mimic_offset')))
out.append(dta('fl_treasure', per_floor('treasure_rooms')))
out.append(dta('floor_weights', game['floor_weights']))
out.append(dta('pieces', [v for p in game['pieces'] for v in p], 9))


dpal = LD.explodeval("0,0,1,5,1,1,13,6,4,4,9,3,13,5,1,1")
lpal = LD.explodeval("1,5,4,11,9,13,7,7,14,10,7,7,7,6,15,7")
fade = LD.explodeval("0,0,1,5,1,1,13,6,4,4,9,3,13,5,4,4")
lit = list(range(16))
lit[14] = 1
sheet_maps = []
for p in (list(range(16)), lit, dpal, lpal):
    sheet_maps += [0] + [c if c else 16 for c in p[1:]]
(HERE / 'gen/sheetmaps.asm').write_text('; generated by tools/make_data.py - only needed while loading\n' + dta('sheet_maps', sheet_maps))
fk = []
for k in range(7):
    for c in range(16):
        v = c
        for _ in range(k):
            v = fade[v]
        fk.append(v)
out.append(dta('fade_tab', fk))
PAL = [(0, 0, 0), (29, 43, 83), (126, 37, 83), (0, 135, 81), (171, 82, 54),
       (95, 87, 79), (194, 195, 199), (255, 241, 232), (255, 0, 77),
       (255, 163, 0), (255, 255, 39), (0, 231, 88), (41, 173, 255),
       (131, 118, 156), (255, 119, 168), (255, 204, 170), (0, 0, 0)]
out.append(dta('pal_r', [p[0] for p in PAL]))
out.append(dta('pal_g', [p[1] for p in PAL]))
out.append(dta('pal_b', [p[2] for p in PAL]))

cap = list(range(128))
for g, (key, _, _) in enumerate(GLYPHS):
    if key[1] == ' ' and key[0].isalpha() and ('^' + key[0]) in GIDX:
        cap[g] = GIDX['^' + key[0]]
out.append(dta('cap_glyph', cap))
out.append(dta('glyph_k', [k for _, _, k in GLYPHS] + [4] * (128 - len(GLYPHS))))


def psin(t):
    return -math.sin(2 * math.pi * t)


s88 = [int(math.floor(psin(i / 256) * 256 + 0.5)) for i in range(256)]
out.append(dta('sin_lo', [v & 255 for v in s88]))
out.append(dta('bob_tab', [int(math.floor(7 + psin(t / 30))) for t in range(30)]))

consts = {
    'G_SPACE': ' ', 'G_0': '0', 'G_PLUS': '+', 'G_MINUS': '-', 'G_SLASH': '/',
    'G_LPAR': '(', 'G_RPAR': ')', 'G_DOT': '.', 'G_QUEST': '?', 'G_EXCL': '!',
}
for k, v in consts.items():
    out.insert(1, f'{k} = {GIDX[v + " "]}')

# ---------------------------------------------------------------- floors
# Hand-made floors: 128x32 map codes, RLE ($fe count value), VRAM $3E000.
fl = bytearray()
offs = []
for f in game['floors']:
    rows = f['tiles']
    if len(rows) != 32 or any(len(r) != 256 for r in rows):
        fail(f'floor {f.get("name")}: 32 rows of 128 tiles expected')
    raw = bytes(int(r[i:i + 2], 16) for r in rows for i in range(0, 256, 2))
    offs.append(len(fl))
    i = 0
    while i < len(raw):
        v = raw[i]
        n = 1
        while i + n < len(raw) and raw[i + n] == v and n < 255:
            n += 1
        if n >= 4 or v == 0xfe:
            fl += bytes([0xfe, n, v])
        else:
            fl += bytes([v] * n)
        i += n
if len(fl) > LD.FLOOR_BYTES:
    fail(f'hand-made floors use {len(fl)} bytes after compression (max {LD.FLOOR_BYTES})')
PAL16 = [(0, 0, 0), (29, 43, 83), (126, 37, 83), (0, 135, 81), (171, 82, 54), (95, 87, 79), (194, 195, 199),
         (255, 241, 232), (255, 0, 77), (255, 163, 0), (255, 255, 39), (0, 231, 88), (41, 173, 255),
         (131, 118, 156), (255, 119, 168), (255, 204, 170)]
# Lairs: tile sets of single floors.  VRAM: colours $0DC00 (96 bytes each), tiles
# $36800 (the first set), then from the end of the hand-made floors downwards.
lairs = LR.drawn() if P['lair_art'] else {}
sets = [LR.standard(game, PAL16, lit, dpal)]
lair_of = [0] * (LD.MAXFLOORS + 1)
# Eight sets fit into VRAM.  Those of the later floors (but the last) wait in the cartridge
# (data/lairs.bin); without it these floors borrow the lair of an earlier one.
early = sorted(f for f in lairs if f <= 7 or f == P['last_floor'])
late = sorted(f for f in lairs if f not in early and f < P['last_floor'])
for floor in early:
    lair_of[floor] = len(sets)
    sets.append(lairs[floor])
if all(lair_of[f] or f in late for f in range(1, P['last_floor'] + 1)):      # nobody needs the standard set
    sets.pop(0)
    lair_of = [max(0, v - 1) for v in lair_of]
if len(sets) > 8 or len(late) > 4:
    fail('at most 8 different lairs in memory and 4 in the cartridge')
lair_alt = list(lair_of)
for n, floor in enumerate(late):
    lair_of[floor], lair_alt[floor] = 8 + n, lair_of[(4, 7, 2, 6)[n]]
fl += bytes(LD.FLOOR_BYTES - len(fl))
# free places: $36800 (window pages), the floors area from its end, half a page of
# character sprites, and walls 48..63 of the plain and flash sheets, which nobody shows
room = {0x36800: bytearray(1536), 0x3e000: fl, 0x37400: bytearray(1024),
        0x10c00: bytearray(1024), 0x1cc00: bytearray(1024)}


def put(where, at, data):
    area = room[where]
    if at < 0 or any(area[at:at + len(data)]):
        fail('the hand-made floors and the lairs do not fit together')
    area[at:at + len(data)] = data
    return where + at


X, B = LR.EXTRA_BYTES, LR.BYTES
main_at = [(0x36800, 0)] + [(0x3e000, LD.FLOOR_BYTES - i * B) for i in range(1, 8)]
extra_at = [(0x36800, B), (0x37400, 0), (0x37400, X), (0x10c00, 0), (0x10c00, X), (0x1cc00, 0), (0x1cc00, X),
            (0x3e000, LD.FLOOR_BYTES - 7 * B - X)]
lair_at, lair2_at = [], []
for i, lair in enumerate(sets):
    lair_at.append(put(*main_at[i], LR.packed(lair, LR.TILES)))
    lair2_at.append(put(*extra_at[i], LR.packed(lair, LR.EXTRAS)))
    stage += bytes(p[c] for c in range(3) for p in lair['lit'][1:] + lair['dark'][1:]) + bytes(6)
if len(stage) > 0x1f00:
    fail('font, display lists and lair colours exceed 7.75K')
(HERE / 'data' / 'floors.bin').write_bytes(bytes(fl))
# a set in the cartridge: 2K with tiles, decorations and props, colours; copied to VRAM $40000
rom_sets = b''
for floor in late:
    lair = lairs[floor]
    one = LR.packed(lair, LR.TILES) + LR.packed(lair, LR.EXTRAS) + bytes(p[c] for c in range(3) for p in lair['lit'][1:] + lair['dark'][1:])
    rom_sets += one + bytes(2048 - len(one))
(HERE / 'data' / 'lairs.bin').write_bytes(rom_sets + bytes(8192 - len(rom_sets)))
lair_at += [0x40000] * (8 - len(lair_at) + 4)
lair2_at += [0x40000 + B] * (8 - len(lair2_at) + 4)
out.append(f"STORY_LINES = {len(game['windows']['ml_story'])}")
(HERE / 'data' / 'lair2.bin').write_bytes(bytes(room[0x10c00] + room[0x1cc00]))
spots = LR.targets()
out.append(f'LAIR_SPOTS = {len(spots)}')
out.append(f'LAIR_MAIN = {len(LR.TILES)}')
out.append(dta('lair_tile', [n & 255 for n, _ in spots]))
out.append(dta('lair_page', [(n >> 8) + (128 if again else 0) for n, again in spots]))
out.append(dta('lair_of', lair_of))
out.append(dta('lair_alt', lair_alt))
for name, at in (('lair', lair_at), ('lair2', lair2_at)):
    out.append(dta(name + '_lo', [a & 255 for a in at]))
    out.append(dta(name + '_hi', [0x90 + (a >> 8 & 15) for a in at]))
    out.append(dta(name + '_bank', [a >> 12 for a in at]))
out.append(dta('lair_pal_lo', [i * 96 & 255 for i in range(8)] + [B + X & 255] * 4))
out.append(dta('lair_pal_hi', [0x9c + (i * 96 >> 8) for i in range(8)] + [0x90 + (B + X >> 8)] * 4))
out.append(dta('floor_lo', [o & 255 for o in offs] or [0]))
out.append(dta('floor_hi', [o >> 8 for o in offs] or [0]))
plan = list(game['floor_plan'])[:LD.MAXFLOORS]
plan += [-1] * (LD.MAXFLOORS - len(plan))
for i, v in enumerate(plan):
    if v >= len(game['floors']):
        fail(f'floor {i + 1} uses map {v}, which does not exist')
out.append(dta('floor_plan', [0xff] + [v if v >= 0 else 0xff for v in plan]))

# ---------------------------------------------------------------- strings
so = ['; generated by tools/make_data.py - do not edit\n']


def emit(label, text):
    g = enc(text, label)
    if len(g) > 46:
        fail(f'text too long ({len(g)} glyphs, max 46): {text!r}')
    so.append(f'{label} dta ' + ','.join(str(v) for v in g + [255]))


for i, m in enumerate(mons):
    emit(f'mn_{i + 1}', m['name'])
for i, it in enumerate(items):
    emit(f'itn_{i + 1}', it['name'])
def prompt(k):
    """The title's prompt for difficulty k: left and right change it."""
    return f"< {game['texts']['s_embark']}: {game['texts'].get(f's_diff{k}', ('easy', 'medium', 'hard')[k])} >"


for label, text in game['texts'].items():
    if not label.startswith(('fx_', 'ab_', 's_diff')) and label != 's_embark':     # (the first are in VRAM, see below)
        emit(label, text)
for k in range(3):
    emit(f's_diff{k}', prompt(k))
# Intro pages live in unused VRAM $34000, leaving main RAM for the game.
intro = game['windows']['ml_intro']
if len(intro) > 54:
    fail('ml_intro: at most 54 lines (6 pages)')
intro_pages = [intro[i:i+9] for i in range(0, len(intro), 9)] or [[]]
intro_bin = bytearray([255] * 14336)


def put_text(at, text, what, width):
    glyphs = enc(text, what)
    if len(glyphs) > 31 or sum(GLYPHS[n][2] for n in glyphs) > width:
        fail(f'{what}: line exceeds {width} pixels or 31 letters: {text!r}')
    intro_bin[at:at + len(glyphs)] = bytes(glyphs)


for page, lines in enumerate(intro_pages):
    rows = lines + [''] * (9-len(lines)) + [f'{page+1}/{len(intro_pages)}  >']
    for row, line in enumerate(rows):
        put_text(page*512+row*32, line, 'ml_intro', 100)
    intro_bin[page*512+384] = len(rows)
# VRAM $34C00: what each ability does, one row each, and the row for none (src/look.asm)
for row, ability in enumerate(LD.ABILITIES + ['none']):
    put_text(0xc00 + row * 32, game['texts'][f'ab_{ability}'], f'ab_{ability}', 116)
out.append(f'ABILITIES = {len(LD.ABILITIES)}')
# VRAM $35000: junk item lines, 64 bytes each ("first|second" row)
if len(fluff) > 40:
    fail('at most 40 junk lines')       # (the visitors' verses follow)
for i, text in enumerate(fluff):
    rows = text.split('|')
    if len(rows) > 2:
        fail(f'junk line has more than two rows: {text!r}')
    for row, line in enumerate(rows):
        put_text(0x1000 + i * 64 + row * 32, line, 'junk line', 112)
# VRAM $36000: the other windows, one 512-byte page each like the intro
PAGES = {'ml_anvil': 0, 'ml_well': 1, 'ml_altar': 2, 'ml_win': 3, 'ml_story': 7}     # 4 to 6: a lair
intro_bin[0x2800:0x2e00] = room[0x36800]
for label, page in PAGES.items():
    lines = game['windows'][label]
    if len(lines) > 12:
        fail(f'window {label}: at most 12 lines')
    for row, line in enumerate(lines):
        put_text(0x2000 + page * 512 + row * 32, line, label, 120)
    intro_bin[0x2000 + page * 512 + 384] = len(lines)

# ---------------------------------------------------------------- missions
# gen/quests.asm: rules and packed verses for the RAM under the VBXE window;
# VRAM $37000 the map sprites, data/faces.bin the portraits (VRAM $2e000).
npcs = game.get('npcs', []) if ID_NPC else []
if len(npcs) > 12:
    fail('at most 12 speaking characters')
KINDS = ['', 'smash', 'slay', 'junk', 'food', 'rhyme', 'fetch', 'race', 'heads', 'thief', 'names']
qo = ['; generated by tools/make_data.py - do not edit\n']
floor_of = [0] * (LD.MAXFLOORS + 1)
for i, c in enumerate(npcs, 1):
    if c['wants'] not in KINDS or (c['gift'] and c['gift'] not in LD.JUNK_EFFECTS[1:]):
        fail(f'character {i}: unknown wish or gift')
    if c['wants'] == 'fetch' and not (ID_FETCH and ITEM_FETCH):
        fail(f'character {i}: needs a monster and an item for fetch')
    if not 1 <= c['floor'] <= LD.MAXFLOORS or floor_of[c['floor']]:
        fail(f'character {i}: each needs a floor of its own')
    floor_of[c['floor']] = i
po = list(qo)          # gen/people.asm: the tables of src/people.asm
qo.append(dta('npc_of', floor_of))
qo.append(dta('npc_kind', [0] + [KINDS.index(c['wants']) for c in npcs]))
qo.append(dta('npc_goal', [0] + [c['count'] for c in npcs]))
po.append(dta('npc_gift', [0] + [LD.JUNK_EFFECTS.index(c['gift']) if c['gift'] else 0 for c in npcs]))
po.append(dta('npc_ans', [0] + [c.get('answer', 0) for c in npcs]))
po.append(f"NPC_MAGE = {next((i for i, c in enumerate(npcs, 1) if not c['wants']), 0)}")
po.append(f"RACE_STEPS = {next((c['count'] for c in npcs if c['wants'] == 'race'), 20)}")
po.append(dta('rid_ans', [v for kind in ('heads', 'names') for v in next((c['riddles'] for c in npcs if c['wants'] == kind), [1, 1, 1])]))
qo.append(dta('v2_of', [0] + [int(f in game.get('second_vaults', [])) for f in range(1, LD.MAXFLOORS + 1)]))
# where their map sprites are: 1 to 12 characters, 13 to 17 visitors
SPRITE_AT = [(2, i) for i in range(8)] + [(2, 7), (0, 171), (3, 4), (3, 3), (3, 0), (3, 1), (3, 2), (0, 176), (0, 177)]
qo.append(dta('who_pg', [0] + [p for p, _ in SPRITE_AT]))
qo.append(dta('who_fb', [0] + [f for _, f in SPRITE_AT]))
# Verses: VRAM $2a000, $35a00 and $24800 (src/fluff.asm, verse_page): page 2n of character n
# asks, 2n + 1 thanks, then the visitors'.
pages = [bytes([0, 255])] * 2


def verse(lines, what, more=()):
    page = [len(lines) | (128 if more else 0)]
    if len(lines) > (5 if more else 8):
        fail(f'{what}: too many lines')
    for line in [*lines, *more]:
        glyphs = enc(line, what)
        if len(glyphs) > 45 or sum(GLYPHS[n][2] for n in glyphs) > 113:
            fail(f'{what}: line too long: {line!r}')
        page += glyphs + [255]
    if len(page) > 256:
        fail(f'{what}: verse too long')
    pages.append(bytes(page))


for i, c in enumerate(npcs, 1):
    for part in ('ask', 'thx'):
        more = game['windows'].get(f'ml_npc{i}_opt', []) if part == 'ask' and c['wants'] == 'rhyme' else []
        if c['wants'] == 'rhyme' and part == 'ask' and (len(more) != 3 or not 1 <= c['answer'] <= 3):
            fail(f'character {i}: a rhyme needs three answers')
        verse(game['windows'].get(f'ml_npc{i}_{part}', []), f'ml_npc{i}_{part}', more)
# Visitors trade once: pictures at VRAM $2b000 (tools/make_visitors.py)
visitors = game.get('visitors', []) if npcs else []
if len(visitors) > 5:
    fail('at most 5 visitors')
vis_of = [0] * (LD.MAXFLOORS + 1)
vis_pic = bytearray(4096)
po.append(f'VP_VISITORS = {len(pages)}')
for i, c in enumerate(visitors, 1):
    if not 1 <= c['floor'] <= LD.MAXFLOORS or not floor_of[c['floor']] or npcs[floor_of[c['floor']] - 1]['wants'] == '':
        fail(f'visitor {i}: comes only to a floor with a mission')
    if c['gives'] and not 1 <= c['gives'] <= NITEM:
        fail(f'visitor {i}: gives an unknown item')
    vis_of[c['floor']] = i
    for part in ('ask', 'thx'):
        if len(game['windows'][f'ml_vis{i}_{part}']) > 5:
            fail(f'visitor {i}: verse too long')
        verse(game['windows'][f'ml_vis{i}_{part}'], f'ml_vis{i}_{part}')
qo.append(dta('vis_of', vis_of))
po.append(dta('vis_gift', [0] + [c['gives'] for c in visitors] + [0] * (5 - len(visitors))))
po.append('VIS_PAN = 15\n')
for label, name in (('VP_HEADS', 'heads'), ('VP_NAMES', 'names'), ('VP_GRAVES', 'grave')):
    po.append(f'{label} = {len(pages)}')
    more = game['windows'].get(f'ml_{name}_opt', [])
    for k in (1, 2, 3):
        verse(game['windows'].get(f'ml_{name}{k}', []), f'ml_{name}{k}', more)
po.append(f'VP_STAIRS = {len(pages)}')
verse(game['windows'].get('ml_stairs', []), 'ml_stairs', game['windows'].get('ml_stairs_opt', []))
table, verses, more_verses = bytearray(), bytearray(2 * len(pages)), bytearray()
rest = bytearray()
for page in pages:
    for area, base, size in ((verses, 0x9000, 4096), (more_verses, 0xaa00, 1536), (rest, 0xb800, 2048)):
        if len(area) + len(page) <= size:
            at = base + len(area)
            area += page
            break
    else:
        fail('the verses exceed 7.5K')
    table += bytes([at & 255, at >> 8])
verses[:len(table)] = table
verses += bytes(4096 - len(verses))
intro_bin[0x1a00:0x1a00 + len(more_verses)] = more_verses
DARK = LD.explodeval("0,0,1,5,1,1,13,6,4,4,9,3,13,5,1,1")
faces = bytearray(8192)
face_pal = PAL16 + [(0, 0, 0)] * 16
art = HERE / 'art-exchange/portraits/portraits.png'
def pixels(sprite):
    return ((x, y, int(ch, 16)) for y, row in enumerate(sprite) for x, ch in enumerate(row))


for i, c in enumerate(npcs[:8]):
    for y, row in enumerate(c['sprite']):
        for x, ch in enumerate(row):
            v = int(ch, 16)
            at = 0x3000 + y * 128 + i * 8 + x
            intro_bin[at] = v
            intro_bin[at + 64] = (DARK[v] or 16) if v else 0
            for k in range(16):         # stand-in portrait: the sprite, enlarged
                faces[(y * 4 + k // 4) * 256 + i * 32 + x * 4 + k % 4] = 32 + (v or 1)
if art.exists():
    from PIL import Image
    im = Image.open(art).convert('RGB')
    if im.size != (256, 32):
        fail('portraits.png must be 256x32')
    face_pal = sorted(set(im.getdata()))
    if len(face_pal) > 32:
        fail(f'portraits.png has {len(face_pal)} colours, at most 32')
    faces = bytes(32 + face_pal.index(p) for p in im.getdata())
    face_pal += [(0, 0, 0)] * (32 - len(face_pal))
elif game.get('npcs') and len(npcs) >= 8 and not any(int(c, 16) for r in npcs[7]['sprite'] for c in r):
    n = 248                             # the wizard borrows his monster sprite
    for y in range(32):
        for x in range(32):
            v = int(game['sheet'][n // 16 * 8 + y // 4][n % 16 * 8 + x // 4], 16)
            faces[y * 256 + 224 + x] = 32 + (v or 2)
# the visitors share the colours of the portraits; the event pictures have their own
if visitors:
    from PIL import Image
    im = Image.open(HERE / 'art-exchange/portraits/portraits2.png').convert('RGB')
    if im.size != (96, 32) or not set(im.getdata()) <= set(face_pal):
        fail('portraits2.png must be 96x32 in the colours of portraits.png')
    for y in range(32):
        for x in range(96):
            vis_pic[y * 128 + x] = 32 + face_pal.index(im.getpixel((x, y)))
    for i, c in enumerate(visitors[:3]):
        for y, row in enumerate(c['sprite']):
            for x, ch in enumerate(row):
                v = int(ch, 16)
                vis_pic[y * 128 + 96 + i * 8 + x] = v
                vis_pic[(y + 8) * 128 + 96 + i * 8 + x] = (DARK[v] or 16) if v else 0
if len(npcs) == 12:                     # the later characters, in what was left free
    for x, y, v in pixels(npcs[8]['sprite']):
        intro_bin[0x3000 + y * 128 + 56 + x], intro_bin[0x3040 + y * 128 + 56 + x] = v, (DARK[v] or 16) if v else 0
    where = [(3, 0, npcs[11]['sprite'])] + [(n, 16, f) for n, f in enumerate(mons[ID_THIEF - 1]['sprites'] if ID_THIEF else [])]
    for n, top, sprite in where:
        for x, y, v in pixels(sprite):
            vis_pic[(top + y) * 128 + 96 + n * 8 + x] = v
            vis_pic[(top + 8 + y) * 128 + 96 + n * 8 + x] = (DARK[v] or 16) if v else 0
(HERE / 'data/visitors.bin').write_bytes(verses + vis_pic)
(HERE / 'data/verses.bin').write_bytes(rest + bytes(2048 - len(rest)))
from PIL import Image
im = Image.open(HERE / 'art-exchange/events/events.png').convert('RGB')
event_pal = sorted(set(im.getdata()))
if im.size != (256, 32) or len(event_pal) > 32:
    fail('events.png must be 256x32 with at most 32 colours')
events = bytes(event_pal.index(p) for p in im.getdata())
(HERE / 'data/events.bin').write_bytes(bytes(176 + v for v in events))
event_pal += [(0, 0, 0)] * (32 - len(event_pal))
stage += bytes(0x1f00 - len(stage)) + bytes(v for p in face_pal + event_pal for v in p)      # VRAM $0DF00
(HERE / 'data/stage.bin').write_bytes(stage + bytes(0x2000 - len(stage)))                    # VRAM $0C000..$0DFFF
(HERE / 'gen/faces.json').write_text(json.dumps({     # for the browser version
    'palette': ['%02x%02x%02x' % p for p in face_pal],
    'pictures': [''.join('%02x' % (faces[y * 256 + n * 32 + x] & 31) for y in range(32) for x in range(32)) for n in range(8)]
    + [''.join('%02x' % (vis_pic[y * 128 + n * 32 + x] & 31) for y in range(32) for x in range(32)) for n in range(3)],
    'event_palette': ['%02x%02x%02x' % p for p in event_pal],
    'events': [''.join('%02x' % events[y * 256 + n * 32 + x] for y in range(32) for x in range(32)) for n in range(8)]}))
(HERE / 'gen/quests.asm').write_text('\n'.join(qo))
(HERE / 'gen/people.asm').write_text('\n'.join(po) + '\n')
print(f'verses: {len(verses.rstrip(bytes(1)))} + {len(more_verses)} + {len(rest)} bytes')
(HERE / 'data/faces.bin').write_bytes(bytes(faces))
if set(intro_bin[0x3400:0x3800]) != {255}:
    fail('the character sprites need their second half page')
intro_bin[0x3400:0x3800] = room[0x37400]
(HERE / 'data/intro.bin').write_bytes(intro_bin)
(HERE / 'gen/intro.asm').write_text(
    f'INTRO_PAGES = {len(intro_pages)}\n' + ''.join(f'PG_{l[3:].upper()} = {i}\n' for l, i in PAGES.items()))
for label, lines in game['windows'].items():
    if label == 'ml_intro' or label in PAGES or label.startswith(('ml_npc', 'ml_vis', 'ml_heads', 'ml_names', 'ml_grave', 'ml_stairs')):
        continue
    if len(lines) > 12:
        fail(f'window {label}: at most 12 lines')
    for i, t in enumerate(lines):
        emit(f'{label}_{i}', t)
    so.append(f'{label} dta {len(lines)}')
    so.append('        dta a(' + ','.join(f'{label}_{i}' for i in range(len(lines))) + ')')
so.append('mname_lo dta 0,' + ','.join(f'<mn_{i}' for i in range(1, NENT + 1)))
so.append('mname_hi dta 0,' + ','.join(f'>mn_{i}' for i in range(1, NENT + 1)))
so.append('iname_lo dta 0,' + ','.join(f'<itn_{i}' for i in range(1, NITEM + 1)))
so.append('iname_hi dta 0,' + ','.join(f'>itn_{i}' for i in range(1, NITEM + 1)))
so.append('trait_lo dta 0,' + ','.join(f'<tr_{i}' for i in range(1, 4)))
so.append('trait_hi dta 0,' + ','.join(f'>tr_{i}' for i in range(1, 4)))
so.append('status_lo dta 0,' + ','.join(f'<st_{i}' for i in range(1, 6)))
so.append('status_hi dta 0,' + ','.join(f'>st_{i}' for i in range(1, 6)))
(HERE / 'gen' / 'strings.asm').write_text('\n'.join(so) + '\n')

# ---------------------------------------------------------------- sound
SFX_USED = [6] + list(range(32, 64))
snd = bytearray()
for sid in SFX_USED:
    b = 0x3200 + sid * 68
    for n in range(32):
        lo, hi = cart[b + n * 2], cart[b + n * 2 + 1]
        pitch = lo & 0x3f
        wave = ((lo >> 6) & 3) | ((hi & 1) << 2)
        vol = (hi >> 1) & 7
        eff = (hi >> 4) & 7
        snd += bytes([pitch | (0x40 if wave == 6 else 0), vol | (eff << 4)])
    snd += bytes([max(1, cart[b + 65]), cart[b + 66], cart[b + 67], 0])
# The effects live in RAM under the OS ROM (copied there while loading):
# $c900-$cfff and $fd00-$fff9, 68 bytes each.
REGIONS = [(0xc900, 0xd000), (0xfd00, 0xfff8)]
addr = {}
reg = 0
cur = REGIONS[0][0]
for i, sid in enumerate(SFX_USED):
    if cur + 68 > REGIONS[reg][1]:
        reg += 1
        if reg == len(REGIONS):
            fail('sound effects do not fit')
        cur = REGIONS[reg][0]
    addr[sid] = cur
    cur += 68
(HERE / 'data' / 'sfx.bin').write_bytes(snd)
n1 = sum(1 for a in addr.values() if a < 0xd000)
out.insert(1, f'SFX_LEN1 = {n1 * 68}\nSFX_LEN2 = {(len(SFX_USED) - n1) * 68}')
out.append('sfx_ptr_lo\n' + '\n'.join(f'        dta <${addr.get(i, addr[6]):04x}' for i in range(64)) + '\n')
out.append('sfx_ptr_hi\n' + '\n'.join(f'        dta >${addr.get(i, addr[6]):04x}' for i in range(64)) + '\n')
out.append(dta('music_data', [0x40] * 4))     # (music is not played)
audf = []
for p in range(64):
    f = 65.406 * 2 ** (p / 12)
    while 63921 / (2 * f) - 1 > 255:
        f *= 2
    audf.append(max(1, min(255, round(63921 / (2 * f) - 1))))
out.append(dta('pitch_audf', audf))

# ---------------------------------------------------------------- title
# data/title.png (tools/make_title.py) in palette entries 64.., VRAM $08000
from PIL import Image
pic = Image.open(HERE / 'data/title.png').convert('RGB')
if pic.size != (128, 128):
    fail('title.png must be 128x128')
pic = list(pic.getdata())
pic_pal = sorted(set(pic))
if len(pic_pal) > 96:
    fail(f'title.png has {len(pic_pal)} colours, at most 96')
where = {p: 64 + i for i, p in enumerate(pic_pal)}
(HERE / 'data/title.bin').write_bytes(bytes(where[p] for p in pic))
pic_pal += [(0, 0, 0)] * (96 - len(pic_pal))
out.append(dta('title_pal', [p[c] for c in range(3) for p in pic_pal]))
wide = [sum(GLYPHS[n][2] for n in enc(prompt(k), 's_embark')) for k in range(3)]
if max(wide) > 124:
    fail('s_embark with s_diff0..2 is too wide for the title screen')
out.append(dta('df_text_x', [(128 - w) // 2 for w in wide]))
out.append('df_text_lo dta <s_diff0,<s_diff1,<s_diff2\ndf_text_hi dta >s_diff0,>s_diff1,>s_diff2')
for name, key in (('CREDIT_X', 's_credit1'),):
    wide = sum(GLYPHS[n][2] for n in enc(game['texts'][key], key))
    if wide > 124:
        fail(f'{key} is too wide for the title screen')
    out.append(f'{name} = {(128 - wide) // 2}')
(HERE / 'gen' / 'tables.asm').write_text('\n'.join(out))
print(f'{game["name"]}: {NENT} entity types, {NITEM} items, {len(game["floors"])} hand-made floors '
      f'({len(fl)} bytes)')

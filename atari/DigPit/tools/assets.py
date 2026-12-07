#!/usr/bin/env python3
"""Convert the Playdate game's data into the Atari/VBXE build inputs.

Every picture (tiles, decor pieces, sprite frames, text glyphs) becomes an
"image": a 1-bit bitmap with transparency.  Images are stored in VRAM
*bit-sliced*: four atlases share one byte region, atlas s using bit s for
black pixels and bit 4+s for white pixels.  The 6502 draws an image with two
blitter passes in mode 1 (skip zero): AND = 1<<s writes palette index 1<<s
on the black pixels, AND = 16<<s writes 16<<s on the white ones.  So an
atlas costs 2 bits per pixel and the slot picks the colours (tint per layer).

Outputs (gen/):
  assets.asm   equates and the tables that live in Atari RAM
  vram.bin     upload stream for VRAM (see tools/build.py)
  preview/     PNG previews of each level as the Atari will draw it
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
GEN = ROOT / 'gen'
sys.path.insert(0, str(HERE))
import pdx                                       # noqa: E402

LV = pdx.PDX / 'Assets' / 'levels'
CELL = 32
AW = 256                                         # atlas width in bytes

# ------------------------------------------------------------------ layout
# VRAM map (512 KB).  FB = playfield framebuffers, CACHE = ring of tiles.
PFW, PFH = 320, 216                              # playfield (HUD drawn in it)
HUDH = 0
CW, CH = 352, 256                                # cache (11 x 8 cells)
V_FB0 = 0x00000
V_FB1 = V_FB0 + PFW * PFH
V_HUD = V_FB1 + PFW * PFH
V_CACHE = V_HUD + PFW * HUDH
V_ATL = V_CACHE + CW * CH
V_TOP = 0x7F000                                  # XDLs and blitter lists
IMGTAB = 0xD800                                  # RAM copy of the image tables
TEXTH = 56                                       # text strip lines
IMGMAX = 1280                                    # entries per table (7 tables)

# Atlas slots.  Classes: far / mid layers get their own tint; everything else
# (near layer, front, sprites, glyphs) is plain black and white in slots 2-3.
SLOT_OF = {'pic': [0], 'far': [0], 'mid': [1, 2, 3], 'near': [1, 2, 3], 'spr': [1, 2, 3], 'ui': [1, 2, 3]}

LEVELS = ['Level1', 'Level1b', 'Level2', 'Level3', 'Level10']
FAR_LAYERS = {'dec-bg2', 'clouds2', 'far-bg', 'Bg-cave', 'decBg-px', 'Bg'}
MID_LAYERS = {'dec-bg', 'decObjsBg'}
NEAR_LAYERS = {'dec', 'Titles'}
SKIP_LAYERS = {'clouds'}                         # parallax 1.25 foreground clouds

# Level palettes: index 0 (empty), then (black, white) for slots 0-3.
PALETTES = {
    'outdoor': {'bg': (196, 214, 236),
                'slots': [((54, 62, 86), (226, 234, 246)),
                          ((0, 0, 0), (255, 255, 248)),
                          ((0, 0, 0), (255, 255, 248)),
                          ((0, 0, 0), (255, 255, 248))]},
    'cave': {'bg': (0, 0, 0),
             'slots': [((0, 0, 0), (92, 84, 96)),
                       ((0, 0, 0), (250, 246, 236)),
                       ((0, 0, 0), (250, 246, 236)),
                       ((0, 0, 0), (250, 246, 236))]},
}
LEVEL_PAL = {'Level1': 'outdoor'}
PALETTES['title'] = {'bg': (0, 0, 0), 'slots': [((0, 0, 0), (255, 255, 248))] * 4}

# Sprite animations: name -> (pdt file, anchor x, anchor y) in canvas pixels.
# The Playdate draws sprites with setCenter(0.5, 1): bottom centre.
ANIMS = [
    ('pl_idle', 'pl-idle'), ('pl_run', 'pl-run'), ('pl_climb', 'pl-climb-up'),
    ('pl_hand', 'pl-hand-walk'), ('pl_fall', 'pl-fall'), ('pl_land', 'pl-landing'),
    ('pl_slides', 'pl-slide-s'), ('pl_slidel', 'pl-slide-l'), ('pl_slidee', 'pl-slide-e'),
    ('pl_shotp', 'pl-shot-pistol'), ('pl_shots', 'pl-shot-shotgun'),
    ('pl_die', 'pl-die'), ('pl_trig', 'pl-trigger'),
    ('sp_idle', 'spider-idle'), ('sp_walk', 'spider-walk'), ('sp_attack', 'spider-attack'),
    ('sp_die', 'spider-die'), ('sp_explode', 'spider-explode'),
    ('sp_ontops', 'spider-ontop-start'), ('sp_ontopl', 'spider-ontop-loop'),
    ('sp_ontope', 'spider-ontop-end'),
    ('sn_idle', 'snake-idle'), ('sn_attack', 'snake-attack'), ('sn_die', 'snake-die'),
    ('sn_ready', 'snake-ready'), ('sn_shake', 'snake-shake'),
    ('goldbox', 'gold-box'), ('boxopen', 'box-open'),
    ('bul_p', 'pistolBullet'), ('bul_s', 'shotgunBullet'),
    ('lift', 'lift'), ('htrig_on', 'hand-trigger-on'), ('htrig_off', 'hand-trigger-off'),
    ('rtrig_on', 'r-wtrig-on'), ('rtrig_off', 'r-wtrig-off'),
    ('fire_idle', 'fireplace-idle'), ('fire_burn', 'fireplace-burn'),
    ('tstand_idle', 'torchstand-idle'), ('tstand_burn', 'torchstand-burn'),
    ('it_torch', 'firetorch'), ('it_pistol', 'pistol'), ('it_shotgun', 'shotgun'),
    ('hud_energy', '../hud/energy'), ('hud_torch', '../hud/firetorch'),
    ('hud_pistol', '../hud/pistol'), ('hud_shotgun', '../hud/shotgun'),
    # SimpleChaser skins: idle, run, attack (in this order)
    ('wolf_idle', 'wolf-idle'), ('wolf_run', 'wolf-run'), ('wolf_attack', 'wolf-attack'),
    ('etti_idle', 'etti-idle'), ('etti_run', 'etti-run'), ('etti_attack', 'etti-attack'),
    ('bigsp_idle', 'bigspider-idle'), ('bigsp_run', 'bigspider-run'),
    ('bigsp_attack', 'bigspider-attack'),
    ('ded_dig', 'ded-dig'), ('ded_dnsh', 'ded-dnsh'), ('ded_getsit', 'ded-getsit'),
    ('ded_getstand', 'ded-getstand'), ('ded_sitidle', 'ded-sitidle'),
    ('ded_standidle', 'ded-standidle'), ('ded_standtalk', 'ded-standtalk'),
    ('door_off', 'stonedoor-off'), ('door_on', 'stonedoor-on'),
    ('stairs', 'stairs-lru'), ('stairs_l', 'stairs-rlu'),
    ('tnt_idle', 'tnt-idle'), ('tnt_fired', 'tnt-fired'), ('explode', 'explode', 2),
    ('wood', 'wood-v-breakable'),
    ('en_idle', 'en1-idle'), ('en_run', 'en1-run'), ('en_climb', 'en1-climb-up'),
    ('en_hand', 'en1-hand-walk'), ('en_fall', 'en1-fall'), ('en_attack', 'en1-attack'),
    ('en_gotshot', 'en1-gotshot'), ('en_knockout', 'en1-knockout'), ('en_die', 'en1-die'),
]
UI_TEXT = {'TITLE': 'DIG-PIT RUNNER', 'PRESS': 'PRESS FIRE TO START',
           'CREDIT': 'VBXE VERSION BY ASTROFOR', 'ORIG': 'ORIGINAL GAME BY CRANKWORK GAMES',
           'FAILED': 'MISSION FAILED', 'GOLD': 'GOLD', 'END': 'THE END - THANKS FOR PLAYING!'}
SKINS = {'wolf': 'WOLF_IDLE', 'etti': 'ETTI_IDLE', 'bigspider': 'BIGSP_IDLE'}


def load_frames(name):
    """Frames of an animation table (.pdt) or a single image (.pdi)."""
    p = LV / (name + '.pdt')
    if p.exists():
        return pdx.read_pdt(p)[0]
    return [pdx.read_pdi(LV / (name + '.pdi'))]


def log(*a):
    print(*a, file=sys.stderr)


# ------------------------------------------------------------------ images
class Image:
    __slots__ = ('pix', 'cls', 'dx', 'dy', 'slot', 'x', 'y', 'id', 'black', 'white')

    def __init__(self, pix, cls, dx=0, dy=0):
        self.pix = pix                           # 0 black, 1 white, 2 clear
        self.cls = cls
        self.dx, self.dy = dx, dy
        self.black = bool((pix == 0).any())
        self.white = bool((pix == 1).any())


class Registry:
    def __init__(self):
        self.images = []
        self.index = {}

    def add(self, pix, cls, dx=0, dy=0, crop=True, unique=False):
        """Register (deduplicated) and return the image id, or None if empty."""
        if crop:
            m = pix != 2
            if not m.any():
                return None
            ys, xs = np.where(m)
            y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
            pix = pix[y0:y1, x0:x1]
            dx += int(x0)
            dy += int(y0)
        key = (cls, dx, dy, pix.shape, pix.tobytes())
        if cls == 'spr' or unique:               # animation frames stay in order
            key = len(self.images)
        if key in self.index:
            return self.index[key]
        im = Image(np.ascontiguousarray(pix), cls, dx, dy)
        im.id = len(self.images)
        self.images.append(im)
        self.index[key] = im.id
        return im.id


def pack(reg):
    """Shelf-pack every image into its slot's atlas; return the region bytes."""
    shelves = {s: [] for s in range(4)}          # per slot: [y, height, x]
    heights = {s: 0 for s in range(4)}

    def place(s, w, h):
        for sh in shelves[s]:
            if sh[1] >= h and sh[2] + w <= AW and sh[1] - h <= 6:
                x = sh[2]
                sh[2] += w
                return x, sh[0]
        y = heights[s]
        shelves[s].append([y, h, w])
        heights[s] += h
        return 0, y

    order = sorted(reg.images, key=lambda im: (-im.pix.shape[0], -im.pix.shape[1]))
    for im in order:
        h, w = im.pix.shape
        assert w <= AW and h <= 256, (im.cls, w, h)
        slots = SLOT_OF[im.cls]
        s = min(slots, key=lambda q: heights[q]) if len(slots) > 1 else slots[0]
        im.slot = s
        im.x, im.y = place(s, w, h)
    rows = max(heights.values())
    region = np.zeros((rows, AW), np.uint8)
    for im in reg.images:
        h, w = im.pix.shape
        r = region[im.y:im.y + h, im.x:im.x + w]
        r |= ((im.pix == 0) << im.slot).astype(np.uint8)
        r |= ((im.pix == 1) << (im.slot + 4)).astype(np.uint8)
    log('atlas heights', heights, '-> %d KB' % (rows * AW // 1024))
    return region


# ------------------------------------------------------------------ sources
_tiles = {}


def tileset_frames(name):
    if name not in _tiles:
        fr, _ = pdx.read_pdt(LV / (name + '.pdt'))
        _tiles[name] = fr
    return _tiles[name]


_imgs = {}


def load_image(rel):
    """Image file referenced by a Tiled tileset (png path) -> 1-bit array."""
    if rel not in _imgs:
        stem = rel.rsplit('.', 1)[0]
        p = LV / (stem + '.pdi')
        if p.exists():
            _imgs[rel] = pdx.read_pdi(p)
        else:
            fr, _ = pdx.read_pdt(LV / (stem + '.pdt'))
            _imgs[rel] = fr[0]
    return _imgs[rel]


def gid_image(d, gid):
    gid &= 0x0FFFFFFF
    ts = [t for t in d['tilesets'] if t['firstgid'] <= gid][-1]
    idx = gid - ts['firstgid']
    if 'image' in ts:                            # tile sheet
        name = 'skytiles' if 'sky' in ts['image'] else 'leveltiles'
        return tileset_frames(name)[idx]
    for t in ts.get('tiles', []):
        if t['id'] == idx:
            return load_image(t['image'])
    raise KeyError(gid)


def props(o):
    return {p['name']: p['value'] for p in o.get('properties', [])}


# ------------------------------------------------------------------ levels
TAG_PRI = {1: 9, 17: 8, 15: 7, 6: 6}             # priority when tags overlap


def convert_level(name, reg):
    d = json.load(open(LV / (name + '.tmj')))
    W, H = d['width'], d['height']
    tagdef = {}
    for t in d['tilesets']:
        for tt in t.get('tiles', []):
            p = props(tt)
            if p.get('collider'):
                tagdef[t['firstgid'] + tt['id']] = p['tag']
    cells = [[[] for _ in range(W)] for _ in range(H)]   # (layer order, piece)
    front = [[[] for _ in range(W)] for _ in range(H)]
    tags = np.zeros((H, W), np.uint8)
    conflicts = 0

    def put(target, pix, px, py, cls):
        h, w = pix.shape
        for cy in range(max(0, py // CELL), min(H, (py + h - 1) // CELL + 1)):
            for cx in range(max(0, px // CELL), min(W, (px + w - 1) // CELL + 1)):
                x0, y0 = cx * CELL, cy * CELL
                sub = np.full((CELL, CELL), 2, np.uint8)
                sx0, sy0 = max(px, x0), max(py, y0)
                sx1, sy1 = min(px + w, x0 + CELL), min(py + h, y0 + CELL)
                sub[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] = pix[sy0 - py:sy1 - py, sx0 - px:sx1 - px]
                if (sub != 2).any():
                    target[cy][cx].append((cls, sub))

    for l in d['layers']:
        lname = l['name']
        if not l.get('visible', True) or lname in SKIP_LAYERS:
            continue
        if l['type'] == 'tilelayer':
            ox = int(round(l.get('offsetx', 0) / CELL)) * CELL
            oy = int(round(l.get('offsety', 0) / CELL)) * CELL
            for i, g in enumerate(l['data']):
                g &= 0x0FFFFFFF
                if not g:
                    continue
                cy, cx = divmod(i, W)
                if g in tagdef:
                    t = tagdef[g]
                    old = tags[cy, cx]
                    if old and old != t:
                        conflicts += 1
                    if TAG_PRI.get(t, 1) >= TAG_PRI.get(old, 1) or not old:
                        tags[cy, cx] = t
                pix = gid_image(d, g)
                if lname == 'front':
                    put(front, pix, cx * CELL + ox, cy * CELL + oy, 'near')
                else:
                    cls = 'far' if lname in FAR_LAYERS else 'mid' if lname in MID_LAYERS else 'near'
                    put(cells, pix, cx * CELL + ox, cy * CELL + oy, cls)
        elif l['type'] == 'objectgroup' and lname in ('decObjsBg', 'Titles', 'Objects'):
            for o in l['objects']:
                if 'gid' not in o or not o.get('visible', True):
                    continue
                if lname == 'Objects' and o.get('type'):
                    continue                     # game objects are sprites
                pix = gid_image(d, o['gid'])
                px, py = int(round(o['x'])), int(round(o['y'] - o['height']))
                cls = 'mid' if lname == 'decObjsBg' else 'near'
                put(cells, pix, px, py, cls)
    # collision rectangles (tag 1 = solid unless given)
    zones = []
    for l in d['layers']:
        if l['name'] != 'collisions':
            continue
        for o in l['objects']:
            if o.get('type') == 'EnterPoint':
                continue
            t = props(o).get('tag', 1)
            zones.append((int(o['x']), int(o['y']), int(o['width']), int(o['height']), t))
    if conflicts:
        log(name, 'tag conflicts', conflicts)

    def recipe(stack):
        # drop pieces fully hidden by the opaque pixels of later ones
        covered = np.zeros((CELL, CELL), bool)
        keep = []
        for cls, sub in reversed(stack):
            m = sub != 2
            if (m & ~covered).any():
                keep.append((cls, sub))
                covered |= m
        keep.reverse()
        full = bool(covered.all())
        ids = [reg.add(sub, cls) for cls, sub in keep]
        return full, tuple(ids)

    cellrec = [[recipe(cells[y][x]) for x in range(W)] for y in range(H)]
    frontrec = [[recipe(front[y][x])[1] for x in range(W)] for y in range(H)]
    return dict(name=name, d=d, W=W, H=H, cells=cellrec, front=frontrec, tags=tags,
                zones=zones)


def level_objects(lv):
    d = lv['d']
    out = []
    for l in d['layers']:
        if l['type'] != 'objectgroup':
            continue
        for o in l['objects']:
            t = o.get('type') or ''
            if t:
                out.append(dict(type=t, name=o.get('name', ''), x=o['x'], y=o['y'],
                                w=o.get('width', 0), h=o.get('height', 0),
                                gid=o.get('gid'), p=props(o), layer=l['name']))
    return out


# ------------------------------------------------------------------ objects
OT = {'Loot': 1, 'ExitPoint': 2, 'SmallAttacker': 3, 'StandingAttacker': 4,
      'CheckPoint': 5, 'SaveGamePoint': 6, 'Trigger': 7, 'Lift': 8,
      'TriggeredWall': 9, 'LiftStairs': 10, 'PickableItem': 11,
      'TorchLightStand': 12, 'Dark': 13, 'DarkPortal': 14, 'ScriptableAnimObj': 15,
      'SimpleChaser': 16, 'Chaser': 17, 'MusCP': 18, 'NpcCheckPoint': 19,
      'Destroyable': 20, 'Explodable': 21}
ITEMS = {'torch': 1, 'pistol': 2, 'shotgun': 3}


class Signals:
    def __init__(self):
        self.ids = {'': 0}

    def __call__(self, name):
        if not name:
            return 0
        if name not in self.ids:
            self.ids[name] = len(self.ids)
        return self.ids[name]


def export_objects(levels):
    """Global object tables: every level's objects, in level order."""
    sig = Signals()
    eps = []                                     # (level, name, x, y)
    for li, lv in enumerate(levels):
        for o in level_objects(lv):
            if o['type'] == 'EnterPoint':
                eps.append((li, o['name'], int(o['x']), int(o['y'])))
    names = [lv['name'] for lv in levels]

    def ep_id(level, name):
        for i, e in enumerate(eps):
            if e[0] == level and e[1] == name:
                return i
        raise KeyError((level, name))

    rows = []
    first = []
    start_ep = []
    for li, lv in enumerate(levels):
        first.append(len(rows))
        objs = level_objects(lv)
        st = [i for i, e in enumerate(eps) if e[0] == li and
              any(o['type'] == 'EnterPoint' and o['name'] == e[1] and o['p'].get('onStart') for o in objs)]
        if not st:                               # the Hero object's position
            h = [o for o in objs if o['type'] == 'Hero'][0]
            eps.append((li, '(hero)', int(h['x'] + h['w'] / 2), int(h['y'])))
            st = [len(eps) - 1]
        start_ep.append(st[0])
        for o in objs:
            t = o['type']
            if t not in OT:
                continue
            p = o['p']
            x, y, w, h = o['x'], o['y'], o['w'], o['h']
            if o['gid'] is not None:             # tile object: anchor bottom centre
                ax, ay = x + w / 2, y
            else:                                # rectangle: same convention
                ax, ay = x + w / 2, y + h
            par = [0, 0, 0, 0]
            if t == 'ExitPoint':
                par[0] = names.index(p['ExitToLevel'])
                par[1] = ep_id(par[0], p['toEnterPoint'])
            elif t in ('SmallAttacker', 'StandingAttacker', 'SimpleChaser', 'Chaser'):
                zx0, zx1 = int(ax) - 8, int(ax) + 8
                for zx, zy, zw, zh, tag in lv['zones']:
                    if tag == 30 and zx <= ax <= zx + zw and zy <= ay <= zy + zh + 4:
                        zx0, zx1 = zx, zx + zw
                par = [zx0 & 255, zx0 >> 8, zx1 & 255, zx1 >> 8]
            elif t == 'Trigger':
                par[0] = sig(p.get('signal'))
                par[1] = sig(p.get('offSignal'))
                par[2] = (1 if p.get('bulletTrig') else 0) | (2 if p.get('skin') == 'r-wtrig' else 0) \
                    | (4 if p.get('isOn') else 0)
            elif t == 'Lift':
                par[0] = sig(p.get('signal'))
                par[1] = int(p.get('Hdist', 0))
                par[2] = int(p.get('Vdist', 0))
                par[3] = (1 if p.get('atBottom') else 0) | (2 if p.get('atRight') else 0)
            elif t == 'TriggeredWall':
                par[0] = sig(p.get('onSignal'))
                par[1] = sig(p.get('offSignal'))
                par[2] = 1 if p.get('on') else 0
                par[3] = p.get('tag', 1)
            elif t == 'LiftStairs':
                par[0] = sig(p.get('signal'))
                par[1] = 1 if p.get('toRight') else 0
            elif t == 'PickableItem':
                par[0] = ITEMS[p['name']]
                par[1] = int(p.get('bullets', 0))
                par[2] = sig(p.get('addOnSignal'))
                par[3] = 1 if p.get('hidden') else 0
            elif t in ('CheckPoint', 'NpcCheckPoint'):
                par[0] = sig(p.get('signal'))
                par[1] = (1 if p.get('oneTime') else 0) | (2 if p.get('restartOnDie') else 0)
            elif t == 'ScriptableAnimObj':
                par[0] = 1 if 'stonedoor' in str(o.get('img', '')) or o['name'].startswith('wl') else 0
            elif t in ('Dark', 'DarkPortal'):
                par[0] = 1 if p.get('toRightDown') else 0
                par[1] = int(round(float(p.get('minLight', 0.1)) * 16))
            rows.append(dict(t=OT[t], x=int(round(ax)), y=int(round(ay)), w=int(w), h=int(h),
                             p=par, level=li, name=o['name'], type=t, skin=p.get('skin') if t == 'SimpleChaser' else None))
    assert len(rows) < 256, len(rows)
    return rows, first, eps, start_ep, sig


# ------------------------------------------------------------------ sprites
def convert_anims(reg):
    anims = []
    for entry in ANIMS:
        name, pdt = entry[:2]
        frames = load_frames(pdt)[::entry[2] if len(entry) > 2 else 1]
        h, w = frames[0].shape
        ax, ay = w // 2, h
        m = np.zeros((h, w), bool)
        for f in frames:
            m |= f != 2
        ys, xs = np.where(m)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        ids = []
        for f in frames:
            ids.append(reg.add(f[y0:y1, x0:x1], 'spr', int(x0) - ax, int(y0) - ay, crop=False))
        anims.append(dict(name=name, ids=ids, w=int(x1 - x0), h=int(y1 - y0)))
    return anims


# ------------------------------------------------------------------ text
FONTS = [('F_SMALL', 'Legend-bold')]


def convert_fonts(reg):
    """Outlined glyphs (white letter, black 1-px outline) for chars 32..126."""
    out = {}
    for key, name in FONTS:
        g = pdx.read_pft(pdx.PDX / 'Assets' / 'fonts' / (name + '.pft'))
        first = None
        adv = []
        for ch in range(32, 127):
            a, im = g.get(ch, g[ord('?')])
            m = np.pad(im != 2, 1)
            d = m.copy()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    d |= np.roll(np.roll(m, dy, 0), dx, 1)
            pix = np.full(m.shape, 2, np.uint8)
            pix[d] = 0
            pix[m] = 1
            if not m.any():
                pix[0, 0] = 2
                pix = np.full((1, 1), 2, np.uint8)
            i = reg.add(pix, 'ui', -1, -1, crop=bool(m.any()), unique=True)
            if i is None:                        # space: an empty 1x1 image
                i = reg.add(np.zeros((1, 1), np.uint8) + 2, 'ui', 0, 0, crop=False, unique=True)
            if first is None:
                first = i
            assert i == first + ch - 32
            adv.append(a)
        out[key] = (first, adv, max(im.shape[0] for _, im in g.values()))
    return out


def wrap(text, adv, width):
    """Word wrap with the font's advances; lines joined by \\n."""
    def w(t):
        return sum(adv[ord(c) - 32] if 32 <= ord(c) < 127 else 6 for c in t)
    lines, cur = [], ''
    for word in text.split(' '):
        t = (cur + ' ' + word).strip()
        if cur and w(t) > width:
            lines.append(cur)
            cur = word
        else:
            cur = t
    lines.append(cur)
    return '\n'.join(lines)


class Strings:
    def __init__(self):
        self.items = []
        self.index = {}

    def __call__(self, text):
        if text not in self.index:
            self.index[text] = len(self.items)
            self.items.append(text)
        return self.index[text]


# ------------------------------------------------------------------ scripts
SC = {'end': 0, 'wait': 1, 'dialog': 2, 'hidedlg': 3, 'go_left': 4, 'go_right': 5,
      'idle': 6, 'frame': 7, 'signal': 8, 'set': 9, 'anim': 10, 'animloop': 11,
      'sound': 12, 'add': 13, 'remove': 14, 'cam': 15, 'shoot': 16, 'weapon': 17}
SETV = {'active': 1, 'chasing': 2, 'maxSpeed': 3, 'forceAnim': 4}
LEVEL_SCRIPT = {'Level1': 'cutScene1', 'Level1b': 'cutScene2', 'Level2': 'cutScene3',
                'Level3': None, 'Level10': 'cutScene10'}


def compile_scripts(levels, rows, sig, strs, adv, anim_ids):
    """Bytecode tracks: one per (segment, actor).  Segments start on the
    signal of the same name (onInit: at level start)."""
    code = bytearray()
    tracks = []                                  # (level, signal, actor, offset)
    for li, lv in enumerate(levels):
        name = LEVEL_SCRIPT[lv['name']]
        if not name:
            continue
        d = json.load(open(LV / 'cutscenes' / (name + '.json')))
        objs = {r['name']: i for i, r in enumerate(rows) if r['level'] == li and r['name']}
        for seg, actors in d.items():
            sid = 255 if seg == 'onInit' else sig(seg)
            for actor, acts in actors.items():
                if actor == 'pl':
                    aid = 255
                elif actor in objs:
                    aid = objs[actor]
                else:
                    log('script %s/%s: actor %s not in level' % (seg, actor, actor))
                    continue
                tracks.append((li, sid, aid, len(code)))
                for a in acts:
                    op = a['act']
                    v = a.get('val')
                    if op == 'wait':
                        code += bytes([SC['wait'], max(1, min(255, int(round(v * 25))))])
                    elif op == 'showDialog':
                        code += bytes([SC['dialog'], strs(wrap(v.strip(), adv, 290))])
                    elif op == 'hideDialog':
                        code.append(SC['hidedlg'])
                    elif op in ('go_left', 'go_right', 'idle'):
                        code.append(SC[op])
                    elif op in ('showFrame', 'hideFrame'):
                        code += bytes([SC['frame'], 1 if op == 'showFrame' else 0])
                    elif op == 'signal':
                        code += bytes([SC['signal'], sig(v)])
                    elif op == 'setValue':
                        prm = a['param']
                        if prm == 'actA':
                            code.append(SC['shoot'])
                        elif prm == 'actB':
                            code.append(SC['weapon'])
                        elif prm in SETV:
                            if prm == 'forceAnim':
                                val = 1
                            elif prm == 'maxSpeed':
                                val = int(v * 16)
                            else:
                                val = 1 if v else 0
                            code += bytes([SC['set'], SETV[prm], val])
                    elif op in ('anim', 'animLoop'):
                        key = v.replace('-', '_').upper()
                        key = {'STONEDOOR_OFF': 'DOOR_OFF'}.get(key, key)
                        if key in anim_ids:
                            code += bytes([SC['anim' if op == 'anim' else 'animloop'], anim_ids[key]])
                    elif op == 'addSprite':
                        code.append(SC['add'])
                    elif op in ('removeSprite', 'destroySprite'):
                        code.append(SC['remove'])
                    elif op == 'takeCamFocus':
                        code += bytes([SC['cam'], max(1, min(255, int(v * 25 / 30)))])
                    elif op == 'exit':
                        break
                code.append(SC['end'])
    return code, tracks


# ------------------------------------------------------------------ output
class Stream:
    """VRAM upload stream: 1 dest(3) | 2 raw len(2) data | 3 rle len(2) mark data | 0 end."""

    def __init__(self):
        self.parts = []
        self.top = V_ATL

    def put(self, addr, data):
        data = bytes(data)
        assert addr + len(data) <= V_TOP, hex(addr + len(data))
        self.parts.append((addr, data))

    def alloc(self, data):
        a = self.top
        self.put(a, data)
        self.top += len(data)
        return a

    def segments(self, limit=0xF00):
        """Split into XEX segments (each decoded on its own)."""
        segs = []
        for addr, data in self.parts:
            p = 0
            while p < len(data):
                body = bytearray()
                a = addr + p
                body += bytes([1, a & 255, (a >> 8) & 255, a >> 16])
                # pick the RLE or raw encoding of as much data as fits
                chunk, used = rle(data[p:], limit - 8)
                body += chunk
                body.append(0)
                segs.append(bytes(body))
                p += used
        return segs


def rle(data, room):
    """Encode a prefix of data in <= room bytes; return (bytes, consumed)."""
    counts = [0] * 256
    for b in data[:4096]:
        counts[b] += 1
    mark = counts.index(min(counts))
    out = bytearray()
    i = 0
    n = len(data)
    while i < n and len(out) < room - 4:
        b = data[i]
        j = i
        while j < n and j - i < 255 and data[j] == b:
            j += 1
        run = j - i
        if run >= 4 or b == mark:
            out += bytes([mark, run, b]) if run else b''
            i = j
        else:
            out.append(b)
            i += 1
    raw_len = i
    hdr = bytes([3, raw_len & 255, raw_len >> 8, mark])
    if len(out) >= raw_len:                      # raw is no worse
        return bytes([2, raw_len & 255, raw_len >> 8]) + bytes(data[:raw_len]), raw_len
    return hdr + bytes(out), raw_len


def asm_bytes(label, data, per=24):
    lines = ['%s' % label]
    data = list(data)
    for i in range(0, len(data), per):
        lines.append('        dta ' + ','.join('$%02x' % b for b in data[i:i + per]))
    if not data:
        lines.append('        ; empty')
    return '\n'.join(lines)


def palette_bytes(name):
    p = PALETTES[name]
    pal = np.zeros((256, 3), np.uint8)
    pal[0] = p['bg']
    pal[3] = (14, 14, 22)                        # dialog box
    for s, (blk, wht) in enumerate(p['slots']):
        pal[1 << s] = blk
        pal[16 << s] = wht
    # UI colours 2.. used by text and HUD (not powers of two): set later
    return pal


def preview(lv, reg, pal, path):
    from PIL import Image as PI
    W, H = lv['W'], lv['H']
    img = np.zeros((H * CELL, W * CELL), np.uint8)
    for y in range(H):
        for x in range(W):
            for layer in (lv['cells'][y][x][1], lv['front'][y][x]):
                for i in layer:
                    im = reg.images[i]
                    h, w = im.pix.shape
                    r = img[y * CELL + im.dy:y * CELL + im.dy + h, x * CELL + im.dx:x * CELL + im.dx + w]
                    r[im.pix == 0] = 1 << im.slot
                    r[im.pix == 1] = 16 << im.slot
    PI.fromarray(pal[img], 'RGB').save(path)


def main():
    GEN.mkdir(exist_ok=True)
    (GEN / 'preview').mkdir(exist_ok=True)
    reg = Registry()
    levels = [convert_level(n, reg) for n in LEVELS]
    ntile = len(reg.images)
    anims = convert_anims(reg)
    fonts = convert_fonts(reg)
    # title picture: the menu art cropped to the playfield, in two halves
    # (the atlas is 256 wide), and the game's logo
    bg = pdx.read_pdi(pdx.PDX / 'Assets' / 'menu-bg1.pdi')
    x0, y0 = (400 - PFW) // 2 + 30, (240 - PFH) // 2
    pic_ids = [reg.add(bg[y0:y0 + PFH, x0 + i * 160:x0 + (i + 1) * 160], 'pic', 0, 0,
                       crop=False, unique=True) for i in range(2)]
    logo = pdx.read_pdi(pdx.PDX / 'Assets' / 'game-title.pdi')
    pic_ids.append(reg.add(logo, 'pic', 0, 0, unique=True))
    log('images: %d level pieces, %d total' % (ntile, len(reg.images)))
    region = pack(reg)
    st = Stream()
    st.put(V_ATL, region.tobytes())
    st.top = V_ATL + region.size
    asm = ['; generated by tools/assets.py - do not edit', '']
    eq = dict(V_FB0=V_FB0, V_FB1=V_FB1, V_HUD=V_HUD, V_CACHE=V_CACHE, V_ATL=V_ATL,
              PFW=PFW, PFH=PFH, HUDH=HUDH, CW=CW, CACHEH=CH, AW=AW, NIMG=len(reg.images),
              NLEVELS=len(levels))
    # image table (RAM): address, size, slot, offsets
    imgs = reg.images
    addr = [V_ATL + im.y * AW + im.x for im in imgs]
    tabs = {
        'img_a0': [a & 255 for a in addr], 'img_a1': [(a >> 8) & 255 for a in addr],
        'img_w': [im.pix.shape[1] - 1 for im in imgs], 'img_h': [im.pix.shape[0] - 1 for im in imgs],
        # bits 0-1 slot, 2-4 VRAM address bits 16-18, 6 has white, 7 has black
        'img_f': [im.slot | ((a >> 16) << 2) | (im.white << 6) | (im.black << 7)
                  for im, a in zip(imgs, addr)],
        'img_dx': [im.dx & 255 for im in imgs], 'img_dy': [im.dy & 255 for im in imgs],
    }
    # the image tables go to VRAM and are copied to RAM under the OS ROM
    # ($D800, 1 KB per table) when the program starts
    assert len(imgs) <= IMGMAX, len(imgs)
    blob = bytearray()
    for k, v in tabs.items():
        eq[k] = IMGTAB + len(blob)
        blob += bytes(v) + bytes(IMGMAX - len(v))
    eq['IMGTAB_END'] = IMGTAB + len(blob)
    eq['V_IMGTAB'] = st.alloc(blob)
    # animations
    asm.append('; animations: first image, frame count, width, height')
    for i, a in enumerate(anims):
        eq['A_' + a['name'].upper()] = i
        assert a['ids'] == list(range(a['ids'][0], a['ids'][0] + len(a['ids'])))
    asm.append(asm_bytes('anim_lo', [a['ids'][0] & 255 for a in anims]))
    asm.append(asm_bytes('anim_hi', [a['ids'][0] >> 8 for a in anims]))
    asm.append(asm_bytes('anim_n', [len(a['ids']) for a in anims]))
    # levels
    lvtab = {k: [] for k in ('lv_w', 'lv_h', 'lv_map0', 'lv_map1', 'lv_map2', 'lv_rec0',
                             'lv_rec1', 'lv_rec2', 'lv_tag0', 'lv_tag1', 'lv_tag2',
                             'lv_frm0', 'lv_frm1', 'lv_frm2', 'lv_fid0', 'lv_fid1', 'lv_fid2',
                             'lv_nf', 'lv_pal')}
    palnames = sorted(PALETTES)
    pal_addr = {}
    for pn in palnames:
        pal_addr[pn] = st.alloc(palette_bytes(pn).tobytes())
    for lv in levels:
        W, H = lv['W'], lv['H']
        blob = bytearray()
        offs = {}
        cmap = bytearray()
        for y in range(H):
            for x in range(W):
                full, ids = lv['cells'][y][x]
                assert len(ids) <= 8, (lv['name'], x, y, len(ids))
                key = (full, ids)
                if key not in offs:
                    offs[key] = len(blob)
                    blob.append(len(ids) | (0x80 if full else 0))
                    for i in ids:
                        blob += struct.pack('<H', i)
                cmap += struct.pack('<H', offs[key])
        assert len(blob) < 65536
        fids = {}
        fmap = bytearray()
        for y in range(H):
            for x in range(W):
                ids = lv['front'][y][x]
                if not ids:
                    fmap.append(0)
                    continue
                assert len(ids) == 1, ids
                if ids[0] not in fids:
                    fids[ids[0]] = len(fids) + 1
                fmap.append(fids[ids[0]])
        assert len(fids) < 128
        flist = bytearray()
        for i in sorted(fids, key=fids.get):
            flist += struct.pack('<H', i)
        a_rec = st.alloc(blob)
        a_map = st.alloc(cmap)
        a_tag = st.alloc(lv['tags'].tobytes())
        a_frm = st.alloc(fmap)
        a_fid = st.alloc(flist or b'\0\0')
        for k, v in (('lv_w', W), ('lv_h', H), ('lv_nf', len(fids)),
                     ('lv_pal', palnames.index(LEVEL_PAL.get(lv['name'], 'cave')))):
            lvtab[k].append(v)
        for base, a in (('lv_map', a_map), ('lv_rec', a_rec), ('lv_tag', a_tag),
                        ('lv_frm', a_frm), ('lv_fid', a_fid)):
            lvtab[base + '0'].append(a & 255)
            lvtab[base + '1'].append((a >> 8) & 255)
            lvtab[base + '2'].append(a >> 16)
        log('%-8s %dx%d cells, %d recipes (%d bytes), front %d' % (
            lv['name'], W, H, len(offs), len(blob), len(fids)))
        preview(lv, reg, palette_bytes(LEVEL_PAL.get(lv['name'], 'cave')),
                GEN / 'preview' / (lv['name'] + '.png'))
    for k, v in lvtab.items():
        asm.append(asm_bytes(k, v))
    # dimmed copies of the colours that pictures use, light 0..16 (darkness)
    DIMIDX = [0, 1, 2, 4, 8, 16, 32, 64, 128]
    eq['NDIM'] = len(DIMIDX)
    asm.append(asm_bytes('dim_idx', DIMIDX))
    for pn in palnames:
        full = palette_bytes(pn)
        rows_ = []
        for lt in range(17):
            f = 0.08 + 0.92 * lt / 16
            for i in DIMIDX:
                rows_ += [int(c * f) for c in full[i]]
        asm.append(asm_bytes('dim_' + pn, rows_))
    asm.append('dim_lo dta ' + ','.join('<dim_' + p for p in palnames))
    asm.append('dim_hi dta ' + ','.join('>dim_' + p for p in palnames))
    asm.append(asm_bytes('pal_lo', [pal_addr[p] & 255 for p in palnames]))
    asm.append(asm_bytes('pal_mi', [(pal_addr[p] >> 8) & 255 for p in palnames]))
    asm.append(asm_bytes('pal_hi', [pal_addr[p] >> 16 for p in palnames]))
    rows, first, eps, start_ep, sig = export_objects(levels)
    log('objects: %d, enter points: %d, signals: %d' % (len(rows), len(eps), len(sig.ids)))
    ot = {
        'ob_t': [r['t'] for r in rows],
        'ob_x0': [r['x'] & 255 for r in rows], 'ob_x1': [(r['x'] >> 8) & 255 for r in rows],
        'ob_y0': [r['y'] & 255 for r in rows], 'ob_y1': [(r['y'] >> 8) & 255 for r in rows],
        'ob_w': [min(r['w'], 255) for r in rows], 'ob_h': [min(r['h'], 255) for r in rows],
        'ob_p0': [r['p'][0] for r in rows], 'ob_p1': [r['p'][1] for r in rows],
        'ob_p2': [r['p'][2] for r in rows], 'ob_p3': [r['p'][3] for r in rows],
    }
    for k, v in ot.items():
        asm.append(asm_bytes(k, v))
    asm.append(asm_bytes('lv_o0', first))
    asm.append(asm_bytes('lv_o1', first[1:] + [len(rows)]))
    asm.append(asm_bytes('lv_ep', start_ep))
    asm.append(asm_bytes('ep_lv', [e[0] for e in eps]))
    asm.append(asm_bytes('ep_x0', [e[2] & 255 for e in eps]))
    asm.append(asm_bytes('ep_x1', [e[2] >> 8 for e in eps]))
    asm.append(asm_bytes('ep_y0', [e[3] & 255 for e in eps]))
    asm.append(asm_bytes('ep_y1', [e[3] >> 8 for e in eps]))
    eq['NOBJ'] = len(rows)
    eq['I_TITLE0'], eq['I_TITLE1'], eq['I_LOGO'] = pic_ids
    eq['PAL_TITLE'] = palnames.index('title')
    # chaser skins: first animation of each SimpleChaser
    anim_ids = {a['name'].upper(): i for i, a in enumerate(anims)}
    asm.append(asm_bytes('ob_skin', [anim_ids[SKINS[r['skin']]] if r.get('skin') else 0 for r in rows]))
    # text
    strs = Strings()
    for k, (first, adv, h) in fonts.items():
        eq[k] = first
        eq[k + '_H'] = h
        asm.append(asm_bytes(k.lower() + '_adv', adv))
    small_adv = fonts['F_SMALL'][1]
    code, tracks = compile_scripts(levels, rows, sig, strs, small_adv, anim_ids)
    log('scripts: %d tracks, %d bytes; %d strings' % (len(tracks), len(code), len(strs.items)))
    for li, sid in ((t[0], t[1]) for t in tracks):
        pass
    asm.append(asm_bytes('sc_lv', [t[0] for t in tracks]))
    asm.append(asm_bytes('sc_sig', [t[1] for t in tracks]))
    asm.append(asm_bytes('sc_act', [t[2] for t in tracks]))
    asm.append(asm_bytes('sc_lo', [t[3] & 255 for t in tracks]))
    asm.append(asm_bytes('sc_hi', [t[3] >> 8 for t in tracks]))
    asm.append(asm_bytes('sc_code', code))
    eq['NTRACKS'] = len(tracks)
    eq['SIG_EPILOGUE'] = sig('cutScene10')
    eq['LV_LAST'] = LEVELS.index('Level10')
    for nm, txt in UI_TEXT.items():
        eq['S_' + nm] = strs(txt)
    blob = bytearray()
    offs = []
    for t in strs.items:
        offs.append(len(blob))
        blob += t.encode('ascii', 'replace').replace(b'\n', b'\x0a') + b'\0'
    asm.append(asm_bytes('str_lo', [(o + 0) & 255 for o in offs]))
    asm.append(asm_bytes('str_hi', [o >> 8 for o in offs]))
    asm.append(asm_bytes('str_data', blob))
    for k, v in SC.items():
        eq['SC_' + k.upper()] = v
    eq['NSTR'] = len(strs.items)
    for k, v in OT.items():
        eq['OT_' + {'SmallAttacker': 'SPIDER', 'StandingAttacker': 'SNAKE',
                    'TriggeredWall': 'TWALL', 'PickableItem': 'ITEM', 'TorchLightStand': 'TSTAND',
                    'ScriptableAnimObj': 'NPC', 'SimpleChaser': 'SCHASE', 'NpcCheckPoint': 'NPCCP',
                    'SaveGamePoint': 'SAVE', 'CheckPoint': 'CHECK', 'ExitPoint': 'EXIT',
                    'LiftStairs': 'STAIRS', 'DarkPortal': 'PORTAL', 'Destroyable': 'DESTR',
                    'Explodable': 'EXPL', 'MusCP': 'MUSIC'}.get(k, k.upper())] = v
    with open(GEN / 'objects.txt', 'w') as f:
        for i, r in enumerate(rows):
            f.write('%3d L%d %-17s %-12s x=%5d y=%4d w=%3d h=%3d p=%s\n' % (
                i, r['level'], r['type'], r['name'], r['x'], r['y'], r['w'], r['h'], r['p']))
        for name, i in sig.ids.items():
            f.write('signal %d %s\n' % (i, name))
    eq['V_TEXT'] = st.top                       # text strip: HUD and dialog (not uploaded)
    eq['TEXTH'] = TEXTH
    st.top += PFW * TEXTH
    assert st.top <= V_TOP, hex(st.top)
    eq['V_END'] = st.top
    head = ['%-12s = $%05x' % (k, v) for k, v in eq.items()]
    (GEN / 'equ.asm').write_text('; generated by tools/assets.py\n' + '\n'.join(head) + '\n')
    (GEN / 'assets.asm').write_text('\n'.join(asm) + '\n')
    tl = ['; generated by tools/assets.py']
    for name, base, step, n in (('mul320', 0, PFW, PFH), ('mul352', 0, CW, CH),
                                ('cellrow', V_CACHE, CW * CELL, 8)):
        vals = [base + i * step for i in range(n)]
        for k in range(3):
            tl.append(asm_bytes('%s_%d' % (name, k), [(v >> (8 * k)) & 255 for v in vals]))
    (GEN / 'tables.asm').write_text('\n'.join(tl) + '\n')
    segs = st.segments()
    with open(GEN / 'vram.bin', 'wb') as f:
        for s in segs:
            f.write(struct.pack('<H', len(s)) + s)
    log('VRAM used up to $%05x of $%05x; %d upload segments, %d KB' % (
        st.top, V_TOP, len(segs), sum(len(s) for s in segs) // 1024))


if __name__ == '__main__':
    main()

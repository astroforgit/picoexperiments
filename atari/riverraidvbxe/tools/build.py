#!/usr/bin/env python3
"""Build bikini-ace.xex: pictures to one palette and VBXE memory, MADS, then the
XEX with the upload segments (staged at $8000, decoded by UPLOAD)."""
import struct
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / 'gen'
sys.path.insert(0, str(ROOT / 'tools'))
import standin  # noqa: E402

V_LAND, V_WATER, V_TITLE, V_HUD, V_SPR, V_FONT, V_PAL = (
    0x33400, 0x47400, 0x4C400, 0x5BE00, 0x5DC00, 0x7C000, 0x7E000)
FIRST = 16                      # colours 0-15 have fixed jobs
FIXED = {9: (255, 220, 96), 10: (255, 255, 255), 11: (96, 232, 160), 12: (248, 72, 56),
         13: (16, 20, 34), 14: (255, 240, 204), 15: (22, 18, 28)}
# deep and light water of the four regions
WATER = [((14, 74, 120), (62, 160, 176)), ((8, 96, 104), (96, 200, 176)),
         ((40, 70, 150), (140, 190, 236)), ((58, 26, 92), (168, 72, 128))]
# name: sheet size, frame size
SPRITES = {
    'kestrel': (96, 64, 32, 32), 'strider': (160, 24, 40, 24), 'moth': (128, 24, 32, 24),
    'wasp': (128, 16, 32, 16), 'nectar': (96, 40, 24, 40), 'gate': (192, 32, 96, 32),
    'burst': (256, 32, 32, 32), 'shot': (4, 12, 4, 12),
    'decor1': (128, 32, 32, 32), 'decor2': (128, 32, 32, 32),
    'decor3': (128, 32, 32, 32), 'decor4': (128, 32, 32, 32), 'logo': (256, 64, 128, 64),
    'sub': (320, 24, 40, 24), 'tank': (128, 32, 32, 32), 'shell': (8, 5, 8, 5)}
MADE = ('tank', 'shell')         # made from other pictures
SHADOWS = ('kestrel', 'moth', 'wasp')


def picture(name, w, h, fw=0, fh=0):
    path = ROOT / 'art' / f'{name}.png'
    if not path.exists():
        path = ROOT / 'art-interim' / f'{name}.png'
    if not path.exists():
        print('  stand-in for', path.name)
        return standin.make(name, w, h, fw or w, fh or h)
    im = Image.open(path).convert('RGBA')
    if name == 'title' and im.size == (640, 400):
        im = im.resize((320, 200), Image.LANCZOS)
    if im.size != (w, h):
        sys.exit(f'{path.name} is {im.size}, must be {(w, h)}')
    return im


def center_bank(im):
    """Shift every bank so that its water line lies on column 8 on average."""
    a = np.array(im)
    edge = (a[..., 3] >= 128).sum(1).mean()
    n = int(round(8 - edge))
    if n > 0:
        a = np.concatenate([a[:, :1].repeat(n, 1), a[:, :-n]], 1)
    elif n < 0:
        clear = np.zeros_like(a[:, :-n])
        a = np.concatenate([a[:, -n:], clear], 1)
    return Image.fromarray(a, 'RGBA')


def main():
    GEN.mkdir(exist_ok=True)
    art = {n: picture(n, *v) for n, v in SPRITES.items() if n not in MADE}
    for i in '1234':
        art['land' + i] = picture('land' + i, 320, 64)
        art['bank' + i] = center_bank(picture('bank' + i, 16, 64))
    # the tanks of the four regions, turned so that the gun points right
    tanks = Image.new('RGBA', (128, 32))
    for i in range(4):
        tanks.paste(art[f'decor{i + 1}'].crop((0, 0, 32, 32)).rotate(-90), (i * 32, 0))
    art['tank'] = tanks
    shell = Image.new('RGBA', (8, 5), (255, 96, 40, 255))
    shell.paste((255, 250, 200, 255), (1, 1, 7, 4))
    art['shell'] = shell
    art['title'] = picture('title', 320, 200)
    art['hud'] = picture('hud', 320, 24)
    water = np.array(picture('water', 320, 64).convert('L')).astype(int)

    # one palette of 240 colours, every picture with a fair share
    rng = np.random.default_rng(7)
    share = {'title': 40000, 'kestrel': 16000, 'logo': 8000}
    px = []
    for n, im in art.items():
        a = np.array(im).reshape(-1, 4)
        a = a[a[:, 3] >= 128][:, :3]
        px.append(a[rng.integers(0, len(a), share.get(n, 10000))])
    px = np.concatenate(px)
    px = px[:len(px) // 400 * 400].reshape(-1, 400, 3)
    q = Image.fromarray(px.astype(np.uint8), 'RGB').quantize(256 - FIRST, Image.MEDIANCUT, kmeans=3)
    cols = np.array(q.getpalette()[:768] + [0] * 768)[:(256 - FIRST) * 3].reshape(-1, 3)
    pal = np.zeros((256, 3), int)
    for i, c in FIXED.items():
        pal[i] = c
    pal[FIRST:] = cols
    pal &= 0xFE

    def index(im, dither=False):
        a = np.array(im).astype(int)
        rgb = a[..., :3].copy()
        out = np.zeros(rgb.shape[:2], np.uint8)
        if dither:
            bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47
            h, w = out.shape
            rgb = rgb + (np.tile(bayer, (h // 4 + 1, w // 4 + 1))[:h, :w, None] * 8)
        for y in range(rgb.shape[0]):
            d = ((rgb[y][:, None] - pal[None, FIRST:]) ** 2 * [3, 5, 2]).sum(-1)
            out[y] = d.argmin(1) + FIRST
        out[a[..., 3] < 128] = 0
        return out

    vram = []                                   # (address, bytes)
    for i in range(4):
        vram.append((V_LAND + i * 0x5000, index(art[f'land{i + 1}']).tobytes()))
    vram.append((V_WATER, (1 + np.clip(np.round(water * 7 / 255), 0, 7)).astype(np.uint8).tobytes()))
    vram.append((V_TITLE, index(art['title'], True).tobytes()))
    vram.append((V_HUD, index(art['hud']).tobytes()))
    vram.append((V_PAL, pal.astype(np.uint8).tobytes()))

    at = V_SPR
    imgs, first, spr = [], {}, bytearray()
    shadow_of = {}

    def add(a):
        nonlocal at
        imgs.append((at, a.shape[1], a.shape[0]))
        spr.extend(a.tobytes())
        at += a.size
        return len(imgs) - 1

    for n, (w, h, fw, fh) in SPRITES.items():
        a = index(art[n])
        if n == 'sub':                          # half transparent = under water: every second pixel
            alpha = np.array(art[n])[..., 3]
            a[(alpha < 192) & (np.indices(a.shape).sum(0) & 1 == 1)] = 0
        for y in range(0, h, fh):
            for x in range(0, w, fw):
                k = add(a[y:y + fh, x:x + fw])
                first.setdefault(n, k)
                if n in SHADOWS:
                    shadow_of[k] = a[y:y + fh, x:x + fw]
    shadow = [0] * 256
    for k, a in shadow_of.items():
        chk = np.indices(a.shape).sum(0) & 1
        shadow[k] = add(np.where((a > 0) & (chk == 0), 13, 0).astype(np.uint8))
    banks = []
    for i in range(4):
        banks.append(at)
        a = index(art[f'bank{i + 1}'])
        spr.extend(a.tobytes())
        at += a.size
    assert at <= V_FONT, f'sprites end at ${at:05x}'
    vram.append((V_SPR, bytes(spr)))

    names = {'KESTREL': 'kestrel', 'STRIDER': 'strider', 'MOTH': 'moth', 'WASP': 'wasp', 'NECTAR': 'nectar',
             'GATE': 'gate', 'BURST': 'burst', 'SHOT': 'shot', 'DECOR': 'decor1', 'LOGO0': 'logo',
             'TANK': 'tank', 'SUB': 'sub', 'SHELL': 'shell'}
    (GEN / 'assets.inc').write_text(''.join(f'I_{k} = {first[v]}\n' for k, v in names.items()))
    ramps = []
    for deep, light in WATER:
        for i in range(8):
            f = [0, .12, .3, .6, 1, .6, .3, .12][i]
            ramps += [int(a + (b - a) * f) & 0xFE for a, b in zip(deep, light)]

    def tab(name, v):
        return name + '\n' + ''.join('        dta ' + ','.join(map(str, v[i:i + 16])) + '\n' for i in range(0, len(v), 16))
    (GEN / 'tables.asm').write_text(
        tab('im_lo', [i[0] & 255 for i in imgs]) + tab('im_mi', [i[0] >> 8 & 255 for i in imgs]) +
        tab('im_hi', [i[0] >> 16 for i in imgs]) + tab('im_w', [i[1] for i in imgs]) +
        tab('im_h', [i[2] for i in imgs]) + tab('im_shadow', shadow[:len(imgs)]) +
        tab('bank_lo', [b & 255 for b in banks]) + tab('bank_mi', [b >> 8 & 255 for b in banks]) +
        tab('bank_hi', [b >> 16 for b in banks]) + tab('ramps', ramps))

    r = subprocess.run(['mads', 'kestrel.asm', '-o:gen/main.xex', '-t:gen/kestrel.lab', '-l:gen/kestrel.lst'],
                       cwd=ROOT, capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stdout + r.stderr)
    from atari_emu import load_labels
    lab = load_labels(GEN / 'kestrel.lab')
    xex = bytearray((GEN / 'main.xex').read_bytes())
    for addr, data in vram:
        p = 0
        while p < len(data):
            part = data[p:p + 0xF00]
            seg = bytes([1]) + (addr + p).to_bytes(3, 'little') + pack(part) + b'\0'
            assert len(seg) <= 0x1000
            xex += struct.pack('<HH', 0x8000, 0x8000 + len(seg) - 1) + seg
            xex += struct.pack('<HHH', 0x2E2, 0x2E3, lab['UPLOAD'])
            p += len(part)
    xex += struct.pack('<HHH', 0x2E0, 0x2E1, lab['START'])
    (ROOT / 'bikini-ace.xex').write_bytes(xex)
    print(f"bikini-ace.xex: {len(xex)} bytes, code end ${lab['CODE_END']:04x}, sprites end ${at:05x}")


def pack(d):
    """Command 2 (raw) or 3 (runs: marker, count, value), whichever is shorter."""
    raw = bytes([2]) + struct.pack('<H', len(d)) + d
    count = np.bincount(np.frombuffer(d, np.uint8), minlength=256)
    m = int(count.argmin())
    out, i = bytearray([3]) + struct.pack('<H', len(d)) + bytes([m]), 0
    while i < len(d):
        n = 1
        while n < 255 and i + n < len(d) and d[i + n] == d[i]:
            n += 1
        if n > 3 or d[i] == m:
            out += bytes([m, n, d[i]])
            i += n
        else:
            out.append(d[i])
            i += 1
    return raw if len(raw) <= len(out) else bytes(out)


if __name__ == '__main__':
    main()

"""gen/player.asm for src/music.asm; the VBXE version uses it too (../cartridge/make_cart.py)."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parents[1]


def player():
    """makeatarimusic's player, whose variables must leave the cartridge, and both voices of the effects."""
    s = (HERE.parents[2] / 'makeatarimusic/player/player.asm').read_text()
    at = s.index('mus_on    dta 0')
    lines, off = [], 0
    for name, values in re.findall(r'^(mus_\w+) +dta ([\d,]+)', s[at:], re.M):
        lines.append(f'{name} = MUSRAM+{off}' if off else '; mus_on = MUSRAM')
        off += values.count(',') + 1
    s = s[:at] + '\n'.join(lines) + f'\nmus_vars_end = MUSRAM+{off}\n'
    for a, b in (('mus_w   cpx #3\n        bne mus_w1\n        ldy mus_sfx\n', 'mus_w   ldy lent,x\n'),):
        assert s.count(a) == 1
        s = s.replace(a, b)
    (HERE / 'gen').mkdir(exist_ok=True)
    (HERE / 'gen/player.asm').write_text(s)

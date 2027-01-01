"""The maps of duplicator.txt.  levels() -> list of (base, objects), each 187 fields, row by row.
base:    0 floor, 1 wall, 2-4 wall with cable (vertical, horizontal, crossing), 5 pad A, 6 pad B, 7 plate A, 8 plate B, 9 gate A, 10 gate B,
         11 exit up, 12 exit right, 13 exit left, 14-21 cable on the floor (line_A to line_H)
objects: 0 nothing, 1 hero, 2 crate, 3 key, 4 enemy, 5 door; + 8 = the pad under it starts switched off"""
from pathlib import Path
W, H = 17, 11
BASE = {'#': 1, '$': 2, '%': 3, '&': 4, '?': 5, '!': 6, 'z': 5, 'y': 6, 'b': 7, 'c': 8, 'g': 9, 'h': 10, ':': 11, '@': 12, ';': 13}
BASE.update({str(i): 13 + i for i in range(1, 9)})
OBJ = {'p': 1, '*': 2, 'k': 3, 'e': 4, 'd': 5, 'z': 1, 'y': 4 + 8}


def levels():
    text = (Path(__file__).resolve().parent.parent / 'duplicator.txt').read_text().split('\nLEVELS\n')[1]
    out = []
    for block in text.split('\n\n'):
        rows = [r for r in block.strip().lower().split('\n') if r and not r.startswith(('=', 'message'))]
        if rows:
            assert len(rows) == H and {len(r) for r in rows} == {W}, rows
            s = ''.join(rows)
            out.append(([BASE.get(c, 0) for c in s], [OBJ.get(c, 0) for c in s]))
    return out


if __name__ == '__main__':          # for tests/model.c
    print('#define LEVELS %d\nstatic const unsigned char BASE[LEVELS][187] = {' % len(levels()))
    for k in (0, 1):
        for lv in levels():
            print('{' + ','.join(map(str, lv[k])) + '},')
        print('};' + ('\nstatic const unsigned char OBJ[LEVELS][187] = {' if k == 0 else ''))

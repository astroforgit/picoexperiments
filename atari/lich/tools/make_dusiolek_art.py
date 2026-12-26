#!/usr/bin/env python3
"""Draw Dusiolek (the hero's walk and death frames) and the title logo into
data/game.json.  Digits are PICO-8 colours, dots are transparent.

    python3 tools/make_dusiolek_art.py
"""
import json
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent / 'data/game.json'
FRAMES = {
    240: '''........|..c.c...|.ccccc..|.cbbbb..|bbbabb..|3.3bbb3.|334444..|..3..3..''',
    241: '''..c.c...|.ccccc..|.cbbbb..|bbbabb..|..3bbb3.|3.444b..|334443..|.3...3..''',
    242: '''..c.c...|.ccccc..|bcbbbb..|.bbabb..|..3bbb3.|..444b..|3.4443..|.33.3...''',
    243: '''..c.c...|.ccccc..|.cbbbb..|bbbabb..|3.3bbb3.|3.444b..|.34443..|...3.3..''',
    232: '''........|c.c.....|cccbb...|ccbb8b..|.bb3bb.b|..44443.|3344....|3...33..''',
    233: '''........|........|........|.c.c....|ccccb...|cbb8bb..|b34444.3|33444333''',
    234: '''........|........|........|........|c.c.....|cccbb...|cbb8b443|.b344433''',
    235: '''........|........|........|........|........|c.c.....|ccbb3443|cbb84433''',
}
LETTERS = {     # ascenders above the x-height row; white body, red drips below
    'D': '###.|#..#|#..#|#..#|#..#|#..#|#..#|#..#|###.',
    'u': '....|....|....|#..#|#..#|#..#|#..#|#..#|.##.',
    's': '....|....|....|.###|#...|##..|..##|...#|###.',
    'i': '#|.|.|#|#|#|#|#|#',
    'o': '....|....|....|.##.|#..#|#..#|#..#|#..#|.##.',
    'ł': '.#.|.#.|.#.|.##|##.|.#.|.#.|.#.|.##',
    'e': '....|....|....|.##.|#..#|####|#...|#...|.###',
    'k': '#...|#...|#...|#..#|#.#.|##..|##..|#.#.|#..#',
}


def put(sheet, x, y, rows):
    for dy, row in enumerate(rows):
        line = sheet[y + dy]
        sheet[y + dy] = line[:x] + row.replace('.', '0') + line[x + len(row):]


def logo():
    """40x16 pixels: sprites 139-143 and 155-159."""
    grid = [['0'] * 40 for _ in range(16)]
    x = 1
    for n, ch in enumerate('Dusiołek'):
        glyph = LETTERS[ch].split('|')
        top = 2 + (n % 3 == 1)              # the letters dance a little
        for y, row in enumerate(glyph):
            for k, c in enumerate(row):
                if c == '#':
                    grid[top + y][x + k] = '7'
        x += len(glyph[0]) + 1
    assert x <= 41, x
    for c in range(40):                     # blood under every foot
        low = [y for y in range(16) if grid[y][c] == '7']
        if low:
            for d in range(1, 2 + (c % 4 == 1) + (c % 7 == 3)):
                grid[low[-1] + d][c] = '8'
        for y in low[:-1]:
            if grid[y + 1][c] == '0':
                grid[y + 1][c] = '8'
    return [''.join(r) for r in grid]


if __name__ == '__main__':
    game = json.loads(GAME.read_text())
    for n, art in FRAMES.items():
        rows = art.split('|')
        assert len(rows) == 8 and all(len(r) == 8 for r in rows), n
        put(game['sheet'], n % 16 * 8, n // 16 * 8, rows)
    put(game['sheet'], 11 * 8, 8 * 8, logo())
    GAME.write_text(json.dumps(game, indent=2, ensure_ascii=False) + '\n')
    print('Dusiolek and the title logo drawn')

#!/usr/bin/env python3
"""Draw Dusiolek (the hero's walk and death frames), the title logo, the banners
and the containers with their broken versions into data/game.json and the two
bundled environment packs of the editor.  Digits are PICO-8 colours, dots are transparent.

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
# intact sprite n, broken sprite n-1 (the game steps back one sprite)
CONTAINERS = {
    29: '..9999..|...42...|.499442.|4999442.|a4a4a42.|4444422.|.44422..|..222...',      # clay pot
    28: '........|........|........|9.......|49..9.4.|4494422.|.444422.|4.222.42',
    27: '..cccc..|...11...|.cccccd.|cc7cccd1|c7ccccd1|cccccdd1|.ccddd1.|..1111..',      # blue jar
    26: '........|........|........|c.......|cc..c...|ccd1cd.c|.ccdd1..|c.111.d1',
    113: '..2222..|.499442.|.666666.|49944442|49944442|.666666.|.499442.|..2222..',     # barrel
    112: '........|........|4.....4.|49..4.42|494.492.|.666666.|.494442.|4.2222.4',
    115: '99999994|94222244|92422424|92244224|92244224|92422424|94222244|44444442',     # crate
    114: '........|........|9....4..|94..9.4.|92494.24|92242424|94222244|44.44492',
    117: '..4444..|.4....4.|.4.8b.4.|9b88b8b4|4a9a9a92|49a9a9a2|.4a9a92.|..4442..',     # basket
    116: '........|........|........|..44....|.4..4..8|4a.9.a..|49a9a92.|b.4442.8',
    187: '..f..f..|...ff...|...88...|..fff4..|.fff7f4.|ffffff44|fffffff4|.f44444.',     # sack
    186: '........|........|........|........|..f.....|.ff4.8..|fff1f4aa|.f44aaaa',
    179: '...44...|...33...|..3bb3..|.3b7bb3.|3b7bbbb3|3a9a9a93|.9a9a94.|..4444..',     # demijohn
    178: '........|........|........|3.......|3b..b..b|3bb.3b..|.9a9a94b|b.4444.3',
    13: '........|.444444.|49999942|49999942|222aa222|444aa442|44444442|22222222',      # chest
    12: '.444444.|42222224|42222224|a111111a|22222222|444aa442|44444442|22222222',
}
BANNER = {      # 7 rows: accents, then the letter
    'Z': '....|####|...#|..#.|.#..|#...|####', 'n': '....|....|....|###.|#..#|#..#|#..#',
    'i': '.|#|.|#|#|#|#', 'k': '....|#...|#.#.|##..|##..|#.#.|#..#', 'ł': '...|.#.|.##|##.|.#.|.#.|.##',
    'e': '....|....|.##.|#..#|####|#...|.###', 'ś': '..#.|....|.###|#...|.##.|...#|###.',
    'ć': '..#.|....|.##.|#..#|#...|#..#|.##.', '!': '#|#|#|#|#|.|#', 'l': '#|#|#|#|#|#|#',
    'W': '.....|#...#|#...#|#.#.#|#.#.#|##.##|#...#', 'o': '....|....|.##.|#..#|#..#|#..#|.##.',
}
TINY = {'M': '6.6|666|6.6', 'A': '.6.|666|6.6', 'S': '.66|.6.|66.', 'Z': '66.|.6.|.66', 'U': '6.6|6.6|666',
        'R': '666|66.|6.6', 'O': '666|6.6|666', 'K': '6.6|66.|6.6', 'N': '666|6.6|6.6', 'W': '6.6|666|666',
        'E': '666|66.|666'}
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


def banner(word):
    """40x8 pixels over the death / victory box."""
    grid = [['0'] * 40 for _ in range(8)]
    x = (40 - sum(len(BANNER[c].split('|')[0]) + 1 for c in word) + 1) // 2
    for ch in word:
        rows = BANNER[ch].split('|')
        for y, row in enumerate(rows):
            for k, c in enumerate(row):
                if c == '#':
                    grid[y][x + k] = '7'
        x += len(rows[0]) + 1
    for y in range(7):
        for c in range(40):
            if grid[y][c] == '7' and grid[y + 1][c] == '0':
                grid[y + 1][c] = '8'
    return [''.join(r) for r in grid]


def tiny(word, width):
    """Header tag of an alert: 3x3 letters on navy."""
    rows = ['1' + ''.join(TINY[c].split('|')[y].replace('.', '1') + '1' for c in word) for y in range(3)]
    return [r.ljust(width, '0') for r in rows] + ['0' * width] * 5


if __name__ == '__main__':
    game = json.loads(GAME.read_text())
    for n, art in CONTAINERS.items():
        rows = art.split('|')
        assert len(rows) == 8 and all(len(r) == 8 for r in rows), n
        put(game['sheet'], n % 16 * 8, n // 16 * 8, rows)
    for n, rows in ((144, banner('Znikłeś!')), (160, banner('Wolność!')),
                    (151, tiny('UROK', 32)), (167, tiny('NAZWANE', 40)), (183, tiny('MASZ', 24))):
        put(game['sheet'], n % 16 * 8, n // 16 * 8, rows)
    for name in ('imported-dungeon-art.js', 'matched-masonry-art.js'):
        path = GAME.parent.parent / 'editor' / name
        head, sep, body = path.read_text().partition(' = ')
        pack, end = json.JSONDecoder().raw_decode(body)
        for n, art in CONTAINERS.items():
            if str(n) in pack['tiles']:
                pack['tiles'][str(n)] = art.replace('.', '0').split('|')
        path.write_text(head + sep + json.dumps(pack, separators=(',', ':')) + body[end:])
    for n, art in FRAMES.items():
        rows = art.split('|')
        assert len(rows) == 8 and all(len(r) == 8 for r in rows), n
        put(game['sheet'], n % 16 * 8, n // 16 * 8, rows)
    put(game['sheet'], 11 * 8, 8 * 8, logo())
    GAME.write_text(json.dumps(game, indent=2, ensure_ascii=False) + '\n')
    print('Dusiolek and the title logo drawn')

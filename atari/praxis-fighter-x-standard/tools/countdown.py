"""Generate the intermission cards as shaded ANTIC E scanlines."""
from pathlib import Path

glyphs = {
    "Y": (17, 17, 10, 4, 4, 4, 4),
    "E": (31, 16, 16, 30, 16, 16, 31),
    "A": (14, 17, 17, 31, 17, 17, 17),
    "B": (30, 17, 17, 30, 17, 17, 30),
    "O": (14, 17, 17, 17, 17, 17, 14),
    "S": (15, 16, 16, 14, 1, 1, 30),
    "F": (31, 16, 16, 30, 16, 16, 16),
    "I": (31, 4, 4, 4, 4, 4, 31),
    "M": (17, 27, 21, 21, 17, 17, 17),
    "V": (17, 17, 17, 17, 10, 10, 4),
    "R": (30, 17, 17, 30, 20, 18, 17),
    " ": (0,)*7,
    "G": (14, 17, 16, 23, 17, 17, 14),
    "H": (17, 17, 17, 31, 17, 17, 17),
    "T": (31, 4, 4, 4, 4, 4, 4),
    "!": (4, 4, 4, 4, 4, 0, 4),
}
root = Path(__file__).resolve().parents[1]

def write_cards(filename, cards):
    with (root/filename).open("w") as f:
        for name, word, scale in cards:
            left = (192 - (len(word)*6 - 1)*scale) // 2
            print(f"{name}_rows", file=f)
            for y, shade in enumerate((1, 1, 2, 2, 3, 3, 3)):
                row = [0]*48
                for j, letter in enumerate(word):
                    for x in range(5):
                        if glyphs[letter][y] & (16 >> x):
                            start = left + (6*j + x)*scale
                            for dot in range(start, start+scale):
                                row[dot//4] |= shade << (6-2*(dot%4))
                print(" dta " + ",".join(map(str, row)), file=f)
        for name, _, _ in cards:
            print(f"{name}_dl\n :12 dta $70", file=f)
            for y in range(7):
                print(f" :6 dta $5e,a({name}_rows+{48*y})", file=f)
            print(f" dta $41,a({name}_dl)", file=f)

write_cards("countdown-data.asm", [("fight", "FIGHT!", 4), ("boss", "BOSS!", 4)])
write_cards("cheer-data.asm", [("cheer", "YEAAHH!!", 3), ("loss", "GAME OVER", 3)])

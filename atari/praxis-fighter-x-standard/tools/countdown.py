"""Generate the FIGHT! card as shaded ANTIC E scanlines."""
from pathlib import Path

glyphs = {
    "B": (30, 17, 17, 30, 17, 17, 30),
    "O": (14, 17, 17, 17, 17, 17, 14),
    "S": (15, 16, 16, 14, 1, 1, 30),
    "F": (31, 16, 16, 30, 16, 16, 16),
    "I": (31, 4, 4, 4, 4, 4, 31),
    "G": (14, 17, 16, 23, 17, 17, 14),
    "H": (17, 17, 17, 31, 17, 17, 17),
    "T": (31, 4, 4, 4, 4, 4, 4),
    "!": (4, 4, 4, 4, 4, 0, 4),
}
output = Path(__file__).resolve().parents[1] / "countdown-data.asm"
with output.open("w") as f:
    for name, word in (("fight", "FIGHT!"), ("boss", "BOSS!")):
        left = (48 - (len(word) * 6 - 1)) // 2
        print(f"{name}_rows", file=f)
        for y, shade in enumerate((0x55, 0x55, 0xaa, 0xaa, 0xff, 0xff, 0xff)):
            row = [0] * 48
            for j, letter in enumerate(word):
                for x in range(5):
                    if glyphs[letter][y] & (16 >> x):
                        row[left + 6*j + x] = shade
            print(" dta " + ",".join(map(str, row)), file=f)
    for name in ("fight", "boss"):
        print(f"{name}_dl\n :12 dta $70", file=f)
        for y in range(7):
            print(f" :6 dta $5e,a({name}_rows+{48*y})", file=f)
        print(f" dta $41,a({name}_dl)", file=f)

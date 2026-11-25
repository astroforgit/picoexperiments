"""Compile Grand Prix's CountScreens glyphs into repeated ANTIC E scanlines."""
from pathlib import Path
import re
root=Path(__file__).resolve().parents[1]
source=(root.parent/'speed/grandprix/grandprix.asm').read_text()
font=source.split('bigFont\tdta',1)[1].split('bigShade dta',1)[0]
bits=[int(v,2) for v in re.findall(r'%([01]{5})',font)]
assert len(bits)==49
with (root/'countdown-data.asm').open('w') as f:
    for i,word in enumerate(('3','2','1','START')):
        width=3 if i<3 else 1
        left=(48-(len(word)*6-1)*width)//2
        print(f'card_rows{i}',file=f)
        for y in range(7):
            row=[0]*48
            for j,c in enumerate(word):
                mask=bits['321STAR'.index(c)*7+y]
                for x in range(5):
                    if mask&(16>>x):
                        start=left+(6*j+x)*width
                        row[start:start+width]=[[0x55,0x55,0xaa,0xaa,0xff,0xff,0xff][y]]*width
            print(' dta '+','.join(map(str,row)),file=f)
    # Each block row uses the same six source scanlines as the reference.
    # A separate LMS per scanline lets all six share one copy of the pixels.
    for i in range(4):
        print(f'card_dl{i}',file=f)
        print(' :12 dta $70',file=f)
        for y in range(7):print(f' :6 dta $5e,a(card_rows{i}+{48*y})',file=f)
        print(f' dta $41,a(card_dl{i})',file=f)

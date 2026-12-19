"""22 by 16 rear views. All models share the outline and tyre mask."""
from PIL import Image
BASE = """
.....000000000000.....
....03333333333330....
...0330000000000330...
...0301100000111030...
.00030100000011003000.
.03030000000000003030.
..003333333333333300..
..033222222222222330..
.00301111111111110300.
.02003333333333330020.
.03333330000003333330.
.00000003333330000000.
..000000000000000000..
..010100..00..001010..
..000000......000000..
..000000......000000..
""".strip().splitlines()
def rear_view(model):
    rows=[list(r) for r in BASE]
    def stamp(x,y,pattern):
        for j,line in enumerate(pattern):
            rows[y+j][x:x+len(line)]=line
    if model==0:
        stamp(8,4,['000000','011110','010010','010010','011110','000000'])
    elif model==1:
        stamp(5,3,['011110011110','011110011110','000000000000'])
        stamp(5,7,['333333333333','222222222222'])
    elif model==2:
        stamp(6,1,['2020220202'])
        stamp(5,6,['000000000000','222222222222','200033330002'])
    elif model==3:
        stamp(5,6,['333333333333','330033003333','300330033333'])
    else:
        rows=[['2' if c=='3' else c for c in row] for row in rows]
    assert len(rows)==16 and all(len(r)==22 for r in rows)
    return Image.frombytes('L',(22,16),bytes('0123.'.index(c) for r in rows for c in r))

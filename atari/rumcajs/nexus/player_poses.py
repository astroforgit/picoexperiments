"""Additional poses on the game's 40x44 indexed sprite grid, facing right."""
from PIL import Image


def stamp(frame, x, y, rows):
    for dy, row in enumerate(rows):
        for dx, pixel in enumerate(row):
            if pixel != '.':
                frame.putpixel((x+dx,y+dy),int(pixel,16))


def standing(run, breath=0, blink=False):
    frame = Image.new('L',(40,44))
    # Keep both boots planted while the shoulders and hat rise.
    frame.paste(run.crop((12,9,29,32)),(12,9-breath))
    stamp(frame,13,31-breath,[
        '..12BB77818.',
        '..143333341.',
    ])
    stamp(frame,12,32,[
        '...143333341...',
        '...155435551...',
        '...155313551...',
        '...1541.1451...',
        '..14551.14551..',
        '..13531.13531..',
        '..11111.11111..',
        '..11111.11111..',
        '.111111.1111111',
        '.111111.1111111',
    ])
    if breath == 2:
        stamp(frame,14,31,['.143333341.'])
    if blink:
        stamp(frame,19,19-breath,['2AAC7','21112','CAA7C'])
    return frame


def kneeling(dodge, phase):
    frame = Image.new('L',(40,44))
    # Fold the hat forward and keep the beard above the supporting arm.
    lean = (0,1,2,1)[phase]
    lift = phase in (1,3)
    stamp(frame,10+lean,21-lift,[
        '...1111............',
        '..1455531..........',
        '...15555531........',
        '....155555531......',
        '.....1455555543111.',
        '.....155555554211..',
    ])
    frame.paste(dodge.crop((14,24,31,32)),(14+lean,27-lift))
    stamp(frame,12+lean,33-lift,[
        '...178C7111111111.',
        '..1CBBBC71111111..',
        '.1BBB7BBC711111...',
        '.1CB77BBBC17......',
        '..17777CC71.......',
        '..133333331.......',
    ])
    # The trailing boot drags behind while alternate knees come forward.
    knee = (0,2,3,1)[phase]
    stamp(frame,9+knee,37,[
        '.....13444431....',
        '11..14555545531..',
        '111145554135551..',
        '111133331113331..',
        '111111111.11111..',
    ])
    hand = (0,-1,1,2)[phase]
    stamp(frame,22+hand,35,[
        '1CB1....',
        '.1BB1...',
        '..1C71..',
        '...1A81.',
        '...1AA1.',
        '...19AA1',
        '....1111',
    ])
    return frame


def install(put_frame, player):
    poses = [standing(player[1]),standing(player[1],1),standing(player[1],2,True)]
    poses.extend(kneeling(player[8],phase) for phase in range(4))
    poses.append(standing(player[1],2))
    for index,frame in enumerate(poses,128):
        put_frame(index,frame)
        put_frame(index+16,frame)

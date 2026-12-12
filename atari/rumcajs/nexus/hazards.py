"""Hand-pixelled VBXE frames shared with the level editor."""
from PIL import Image

INK = {'.':0, 'x':16, 'b':17, 'v':228, 'w':233, 'y':234, 'r':4,
       'p':44, 'h':25, 's':26, 'd':241, 'g':244, 'a':246}


def frames():
    for wing in [
        ['...xxxx.........','...xbbxx........','....xvbbxx......','....xxvvbxx.....','.....xxvvbx.xxx.'],
        ['................','................','................','................','...........xxx..']
    ]:
        bird = wing + [
            '......xxxxxbyxx.',
            'xx..xxbbvxxxxwyy',
            '.xxxxbvvbbxxx...',
            '..xxbbbbbxxx....',
            '.xxx.xxxxx......',
            '......w.w.......']
        if wing[0][3] == '.':
            bird[7:10] = ['..xxbvvvbxxxx...', '...xbvvbbxxx....','....xbvbbxx.....']
            bird += ['....xbbx........','....xxx.........']
        yield bird
    yield ['......wwww......','.....xvbbvx.....','.....xvbbvx.....',
           '.....xbvvbx.....','.....xxbbxx.....','....pxrxxrxp....',
           '....pxxbbxxp....','.....x....x.....']
    for wing in [['x.....','px....','ppxx..','pvppxx','pvvvpp','vxvvvx','x.xx.x'],
                 ['......','......','......','....xx','..xxpp','xxppvv','pvvvxx','pvxx..','px....','x.....']]:
        face = ['....','x..x','pxxp','vbbv','ryyr','bbbb','xhhx','.xx.']
        yield [(wing[j] if j<len(wing) else '......') +
               (face[j] if j<len(face) else '....') +
               (wing[j][::-1] if j<len(wing) else '......') for j in range(max(len(wing),8))]
    for height in (0,3,11):
        rows = []
        for y in range(height):
            tooth = '..s..' if y<3 else '.hsg.' if y<7 else 'ahsgd'
            rows.append(tooth*3+'.')
        yield rows + ['yyyyyyyyyyyyyyyy' if height==3 else 'gggggggggggggggg',
                      'dwwddwwddwwddwwd','xxxxxxxxxxxxxxxx']


def install(put_frame, palette):
    sheet = Image.new('P',(128,16))
    sheet.putpalette(palette)
    for index,rows in enumerate(frames()):
        image = Image.frombytes('L',(16,len(rows)),bytes(INK[c] for row in rows for c in row))
        sheet.paste(image,(16*index,16-image.height))
        frame = Image.new('L',(40,44))
        frame.paste(image,(12,42-image.height))
        put_frame(104+index,frame)
        put_frame(120+index,frame)
    sheet.save('sprites/hazards.png',transparency=0)

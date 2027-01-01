"""Kwantowe Atari sprite sheets, two screen pixels per data pixel."""
from pathlib import Path
from PIL import Image
from spec import TILES,COLOURS
OUT=Path(__file__).parent
ink={c:COLOURS[k]+(255,) for c,k in zip('fbsago','floor black steel amber green orange'.split())}
ink['.']=(0,0,0,0)
def draw(name,frames):
    assert len(frames)==TILES[name][0]
    im=Image.new('RGBA',(8*len(frames),16))
    for i,fr in enumerate(frames):
        assert len(fr)==16,(name,len(fr))
        for y,row in enumerate(fr):
            assert len(row)==8,(name,row)
            for x,c in enumerate(row): im.putpixel((8*i+x,y),ink[c])
    im.save(OUT/'tiles'/(name+'.png'))
front='..oooo.. .ooaooo. .oobabo. .ooaaoo. ooobboo.'.split()
back='..oooo.. .oaoooo. .oooooo. .ooaooo. .oooooo.'.split()
right='..oooo.. .oooaao. .ooobbo. ooob.ao. ooobbo..'.split()
body=['.osbbso. osbsbbb. osbbbbbs .bbabb.b .bsbbbs.',
      '.osbbso. osbsbbs. osbbbs.. b.bbabb. ..sbbbs.',
      '.osbbso. osbbsbs. .bsbbbs. .sbabb.b ..sbbbs.',
      '.osbbso. .bsbbbs. ..sbbbs. .bbabbb. .bsbbs.b']
legs=['.sbbbsb. .sb..bb. .sb..bs. .bb..bs. .bb..bb. bbb..bbb',
      '..sbbbb. ..sb.bb. ..sb.bs. ..bb.bb. ..bb.... .bbb....',
      '..sbbbs. ..sbsb.. ..sbbb.. ..bbbs.. ..bb.b.. ..bb.bb.',
      '.sbbbb.. .sb.sb.. .bb.sb.. .bb.bb.. ....bb.. ....bbb.']
for name,face in [('hero_down',front),('hero_up',back)]:
    seq=[]
    for i in range(4):
        fr=face.copy()+body[i].split()+legs[i].split()
        if face==back:
            fr[5:8]=['.ooooos.','ooobobs.','oosbbbs.'] if i!=3 else ['.sooooo.','.sbooobo','.sbbbs.o']
            fr[8]=fr[8].replace('a','s')
        if i==1:fr[4]='ooobbo..'
        if i==3:fr[4]='.oobbooo'
        seq.append(fr)
    draw(name,seq)
side=[]
for i,walk in enumerate([
'.osbsb.. .osbsb.. o.sbbb.. ..sbab.. ..sbbb.. ..sbbb.. ..sbbs.. ..sbbs.. ..bb.b.. ..bb.b.. ..bbbbb.',
'oosbbb.. o.sbsb.b ..sbsbbb .bsbab.. b.sbbb.. ..sbbbb. ..bb.sb. .sb..sb. bb...bb. b....bb. .....bbb',
'.osbbb.. oosbsb.. o.bbsbb. ..sbab.. ..sbbb.. ..sbbb.. ..bsbb.. ..bbsb.. ..bbsb.. ..b.bbb. ..bbb...',
'..sbbb.. .bsbbs.. bsbbbs.. b.babbb. ..sbbb.b .sbbbb.. .sb..sb. .bb..sb. bb....bb ......bb .....bbb']):
    fr=right.copy()+walk.split()
    if i%2:fr[3:5]=['ooob.ao.','o.obb...']
    side.append(fr)
draw('hero_side',side)
still=front+body[0].split()+legs[0].split()
draw('hero_idle',[still,side[0],['.oooo...','oooaao..','ooaboo..','ooaoooo.','.obboooo']+still[5:],
    '..oooo.. .ooaooo. .oooooo. .oobbao. ooobbao. .osbbso. osbsbbb. osbbbas. .bbabs.. ..sbbbs.'.split()+legs[0].split()])
case='ffffffff ffffffff fffffffs fssssssf sfsfsfsf sfsfsfsf sffffffs ssssssss sbbbbbsb bssbssbs bbbbbbbb bsbsbsbs bbbbbbbb bssssbbs ssssssss ffffffff'.split()
draw('hole_off',[case])
pads=[]
for i in range(4):
    row=case.copy()
    row[:4]='ffggggff fggffggf ggffffgg gssssssg'.split()
    for x,y in [[(1,1),(2,0),(6,2)],[(4,0),(5,0),(7,3)],[(7,4),(7,5),(0,3)],[(0,5),(0,4),(1,2)]][i]:
        row[y]=row[y][:x]+'g'+row[y][x+1:]
    row[6]=['sggffffs','sfgggffs','sffgggfs','sffffggs'][i]
    row[15]='gggggggg'
    row[7]='gggggggg'
    row[4]='gfsfsfsg'
    row[5]='gfsfsfsg'
    row[1]=['gggffggf','fggggggf','fggffggg','gggfffgg'][i]
    row[2]=['ggffffgg','fggfffgg','gggfffgg','ggfffggf'][i]
    row[8:15]=[r.replace('b','f') for r in row[8:15]]
    row[13]=row[13].replace('s','g')
    pads.append(row)
draw('hole',pads)

arrows='fffggfff ffggggff fggggggf gggffggg ggffffgg gffffffg ffffffff ffffffff'.split()
draw('exit',[(arrows*3)[p:p+16] for p in (7,0,1,2)])
draw('plate_b',['ffffffff ffffffff fbbbbbbf baaaaaab babbbbab babbbbab bbabbabb bbabbabb bbabbabb bbabbabb bbabbabb babbbbab baaaaaab bffffffb bbbbbbbb ffffffff'.split(),
'ffffffff ffffffff ffffffff fbbbbbbf baaaaaab bffffffb bbbbbbbb bbabbabb bbabbabb bbabbabb bbabbabb bbabbabb bbbbbbbb baaaaaab bbbbbbbb ffffffff'.split()])
draw('gate_a',['bsbffbsb bsbffbsb bsbffbsb bssssssb bbbbbbbb bbbssbbb bbbssbbb bbbssbbb bbbssbbb bbbssbbb bbbssbbb bbbbbbbb bssssssb bsbffbsb bsbffbsb bsbffbsb'.split(),
'bffffffb sffffffs sffffffs bffffffb bffffffb ssffffss ssffffss bsffffsb bsffffsb ssffffss ssffffss bffffffb bffffffb sffffffs sffffffs bffffffb'.split()])

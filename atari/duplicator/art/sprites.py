"""Original wide-pixel Duplicators sprites. Run from art/ with python3 sprites.py."""
from pathlib import Path
from PIL import Image,ImageDraw
from spec import COLOURS,TILES
P={k:COLOURS[v]+(255,) for k,v in zip('fb sago'.replace(' ',''),'floor black steel amber green orange'.split())}
P['.']=(0,0,0,0)
def tile(c='.'):
    return Image.new('RGBA',(8,16),P[c])
def box(t,c,*xy):
    ImageDraw.Draw(t).rectangle(xy,fill=P[c])
def stamp(t,y,rows):
    for j,row in enumerate(rows.split()):
        assert len(row)==8,row
        for i,c in enumerate(row):
            if c!='.' and 0<=j+y<16:t.putpixel((i,j+y),P[c])
    return t
def sheet(name,fn):
    n=TILES[name][0]
    strip=Image.new('RGBA',(8*n,16))
    for f in range(n): strip.paste(fn(f),(8*f,0))
    strip.save(Path(__file__).parent/'tiles'/(name+'.png'))
def wall(n):
    t=tile('f')
    l,r=int(not n&2),7-int(not n&4)
    h=15 if n&8 else 11
    box(t,'s',l,1,r,h)
    box(t,'s',l,0,r,0)
    for y in range(2,h):
        for x in range(l+1,r):
            if (x+y)%2 and (x!=l+1 or y>4):box(t,'f',x,y,x,y)
        box(t,'f',r,y,r,y)
    box(t,'f',l,h,r,h)
    if n&1:box(t,'f',l,0,r,0)
    if not n&2:box(t,'b',0,0,0,15)
    if not n&4:box(t,'b',7,0,7,15)
    if not n&8:
        box(t,'b',0,12,7,15)
        box(t,'f',l,12,r-1,14)
        box(t,'s',l,12,r-1,12)
        for x in range(l+1,r,3):box(t,'b',x,13,x,14)
    if n!=15:
        box(t,'f',l+1,3,r-1,h-2)
        box(t,'s',l+2,4,r-1,h-3)
        for y in range(4,h-2):
            for x in range(l+2,r-1):
                if (x+y)%2:box(t,'f',x,y,x,y)
        box(t,'f',r-1,4,r-1,5)
        box(t,'f',l+1,3,l+1,4)
        box(t,'s',l+1,5,l+1,5)
    return t
sheet('wall',wall)
def floor(n):
    t=tile('f')
    box(t,'b',0,15,7,15)
    box(t,'b',7,0,7,14)
    for x,y in [[(1,2),(5,12)],[(1,2),(2,2),(1,4),(5,12),(4,9)],[(5,2),(5,4),(1,12),(2,11)],[(2,3),(3,3),(1,5),(5,9),(3,11),(4,11)]][n]:
        box(t,'b',x,y,x,y)
    return t
sheet('floor',floor)
def pad(n):
    t=stamp(tile('f'),0,"""ffssssff fssffssf ssffffss sffggffs ffggggff fggffggf fgffffgf fgfggfgf
    fgfggfgf fgffffgf fggffggf ffggggff sffggffs ssffffss fssffssf ffssssff""")
    if n==4:
        return stamp(tile('b'),0,'ffssssff fsbbbbsf'+' sbbffbbs sbffffbs bffffffb bffffffb bffffffb bffffffb bffffffb bffffffb bffffffb bffffffb sbffffbs sbbffbbs fsbbbbsf ffssssff')
    for x,y in [(3,1),(6,5),(6,10),(4,14),(1,10),(1,5)]:
        if (x+y+n)%3:box(t,'g',x,y,x,y)
    for y in range(4,12):
        if (y+n*2)%8<2:
            box(t,'s',2,y,5,y)
    return t
sheet('hole',pad)
sheet('hole_off',lambda _:pad(4))
heads=['''..bbbb.. .baooob. .aoaaao. .oooooo. .bssssb. .obbsbo. ..boob..''',
       '''..bbbb.. .baooob. .aoaaao. .oooooo. .booobo. .boooob. ..bbbb..''',
       '''..bbbb.. .baooob. .aoaaoo. .ooooooo .oobsss. .oobbbb. ..booo..''']
def man(n,d):
    t=tile()
    if d==3:
        t=man(0,0)
        box(t,'.',0,0,7,6)
        face=stamp(tile(),0,heads[2 if n%2 else 0])
        if n==3:face=face.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        t.alpha_composite(face)
        return t
    side=d==2
    dy=int(n%2==1)
    stamp(t,dy,heads[d])
    stamp(t,7+dy,['''baoaaoab aoobbooo aobooobo oobbbboo bbossobb''',
    '''baoooaob aobssboo oobssboo oobbbboo bboooobb''',
    '''.bbooob. .bsaooo. .bsaoob. .bboobb. .boobbb.'''][d])
    if n==2:
        stamp(t,12,'..oaao.. ..oooo.. ..oobo.. .bbb.bb.' if side else '.oo..oo. .oo..ao. .bo..oo. .bb..bb.')
        box(t,'a',6,8,6,9)
    elif not n:
        stamp(t,12,'.bo..ob. .ao..oo. .oo..oo. .bb..bb.' if not side else '..booob. ..aooob. ..oobo.. ..bb.bb.')
    else:
        legs=stamp(tile(),12,'..ooobb. .ao..oo. .oo..... bbb.....' if not side else '.booobo. .ao..oo. bo....bb .bb.....')
        if n==3: legs=legs.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        t.alpha_composite(legs)
        x=0 if n==1 else 7
        box(t,'b',x,10,x,12)
    return t
for i,k in enumerate(['down','up','side','idle']):sheet('hero_'+k,lambda n:man(n,i))
sheet('crate',lambda n:stamp(tile(),1,""" .bbbbbb. bssssssb bsaaaafb bbbbbbbb babbbbab baabbaab bfaaaafb
bfbaabfb bfbaabfb bfaaaafb baabbaab babbbbab bfaaaafb bbbbbbbb"""))
def alien(n,run):
    y=[1,0,1,2][n]
    t=stamp(tile(),y,""" .g....g. .gg..gg. gfggggfg gggssggg fggggggf .affffa. .gaffag. gggggggg
ggfggfgg gfgffgfg .faaaaf. """)
    stamp(t,y+11,['g.g..g.g g.g..g.g ..g..g..','gg....gg .gg..gg. g......g'][n%2 if run else int(n==2)])
    if run: stamp(t,y+7,["gggggggg .gfggfgg ..gffg.g .faaaaf.","gggggggg ggfggfg. g.gffg.. .faaaaf."][n])
    return t
sheet('enemy',lambda n:alien(n,False))
sheet('enemy_run',lambda n:alien(n,True))

def wire(n,w):
    t=tile()
    a,b=('s','a') if w else ('b','s')
    for d in (['ud','lr','lrud'] if w else ['ud','lr','ld','ul','ur','rd','lrud','lrd'])[n]:
        if d in 'ud':
            box(t,a,3,0 if d=='u' else 7,4,8 if d=='u' else 15)
            for y in ([0,1,6,7] if d=='u' else [8,9,14,15]):box(t,b,3,y,3,y)
        else:
            box(t,a,0 if d=='l' else 3,7,4 if d=='l' else 7,8)
            for x in ([0,3] if d=='l' else [4,7]):box(t,b,x,7,x,7)
    return t
for w in (0,1):sheet('wall_cable' if w else 'cable',lambda n:wire(n,w))
def switch(n,b,gate):
    c='a' if b else 's'
    t=tile('f')
    if gate:
        for x in (0,7):
            box(t,'b',x,0,x,15)
            for y in (1,5,9,13):box(t,c,x,y,x,y+1)
        if not n:
            for x in [2,3,4,5]:
                box(t,'b',x,0,x,15)
                if x%2:box(t,c,x-1,0,x-1,15)
            box(t,'b',1,4,6,11)
            box(t,c,1,3,6,3)
            box(t,c,1,12,6,12)
        else:
            for x in (1,6):
                box(t,c,x,5,x,10)
            return t
    else:
        stamp(t,n+2,'fbbbbbbf bccccccb bcffffcb bcfbbfcb bcbbbbcb bcbbbbcb bcbbbbcb bcbbbbcb bcfbbfcb bccccccb bffffffb bbbbbbbb'.replace('c',c))
    for x in ([2,5] if b else [3,4]):
        box(t,c,x,6+n,x,9+n)
    if n:
        box(t,'b',1,13,6,14)
        box(t,'f',1,4,6,5)
        box(t,c,2,12,5,12)
    return t
for b,k in enumerate('ab'):
    sheet('plate_'+k,lambda n:switch(n,b,False))
    sheet('gate_'+k,lambda n:switch(n,b,True))
sheet('door',lambda n:stamp(tile(),0,"""bssssssb bsffffsb bsffbfsb bsffbfsb bsaaaasb
baaaaaab baabbaab baabbaab babbbbab baaaaaab bsaaaasb bsffbfsb bsffbfsb bsffbfsb bffffffb bbbbbbbb"""))
def arrow(n):
    t=tile('f')
    for y in [4-n,10-n]:
        stamp(t,y,'fffssfff ffssssff fssffssf ssffffss sffffffs')
    box(t,'s',1,14,6,14)
    return t
sheet('exit',arrow)
def key(n):
    t=stamp(tile(),[1,0,1,2][n],'''....bbb. ...baaab ...asbba ...abbba ...aaaba ..baaaab ..aabbb. .baa.... .aab.... baaab... aab..... aaab.... bb......''')
    box(t,'s',4+n%3,[2,1,2,3][n],4+n%3,[2,1,2,3][n])
    return t
sheet('key',key)
def vanish(n):
    t=tile()
    for x in range(8):
        for y in range(16):
            if (2*x-7)**2+(y-8)**2<= (5+n*2)**2 and (x*7+y*13+x*y)%17<13-4*n:
                box(t,'gssa'[(x+y+n)%4],x,y,x,y)
    return t
sheet('vanish',vanish)

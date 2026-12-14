"""Native ANTIC E/D title illustration and lettering for the stock edition."""
from PIL import Image, ImageDraw

# Five scanlines per capital with a separate spacer column.
letters = {
    ' ': '00000', 'A':'25755','B':'65656','C':'34443','D':'65556',
    'E':'74647','F':'74644','G':'34553','H':'55755','I':'72227',
    'J':'11152','K':'55655','L':'44447','M':'57755','N':'57555',
    'O':'25552','P':'65644','Q':'25573','R':'65655','S':'34216',
    'T':'72222','U':'55557','V':'55552','W':'55775','X':'55255',
    'Y':'55222','Z':'71247',':':'02020','/':'11244','-':'00700',
    '.':'00002','<':'12421','>':'42124',
}

def glyph(c,y):
    return int(letters[c][y])

def caption(im,x,y,s,c):
    for j in range(5):
        for i,ch in enumerate(s):
            for k in range(3):
                if glyph(ch,j)&(4>>k):im.putpixel((x+4*i+k,y+j),c)

def cover():
    art=Image.new('L',(160,120))
    landscape(art)
    draw=ImageDraw.Draw(art)
    draw.rectangle((46,65,113,110),0)
    draw.rectangle((47,66,112,109),outline=1)
    for x in (47,112):
        for y in (66,109):
            draw.polygon([(x-1,y),(x,y-1),(x+1,y),(x,y+1)],2)
    draw.rectangle((0,112,159,119),0)
    draw.line((0,112,159,112),1)
    caption(art,3,114,'BY ASTROFOR',1)
    caption(art,101,114,'FIRE: SELECT',2)
    logo(art)
    figures(art)
    return list(art.getdata())

def font():
    return bytes(sum(2<<(6-2*x) for x in range(3) if glyph(c,y)&(4>>x))
                 for c in letters for y in range(5))

# Custom slab serifs. Double-height initials and a pale highlight at the
# top of each stem simulate polished metal without a fifth ink.
caps={
'P':['1111110','0110011','0110011','0111110','0110000','0110000','1111000'],
'R':['1111110','0110011','0110011','0111110','0110110','0110011','1110011'],
'I':['1111','0110','0110','0110','0110','0110','1111'],
'N':['11100111','01100010','01110010','01011010','01001110','01000110','11100010'],
'C':['0011111','0110011','1100001','1100000','1100001','0110011','0011110'],
'E':['1111111','0110001','0110100','0111100','0110100','0110001','1111111'],
'Y':['11100111','01100010','00110100','00011000','00011000','00011000','00111100'],
'M':['110000011','011000110','011101110','010111010','010010010','010000010','111000111'],
'H':['11100111','01100011','01100011','01111111','01100011','01100011','11100111'],
}

def logo(im):
    pen=ImageDraw.Draw(im)
    pen.rectangle((0,0,159,47),0)
    for x,y in [(4,25),(8,6),(38,4),(51,11),(90,6),(146,4),(154,19),(156,35),(16,44),(120,44)]:
        pen.point((x,y),1)
    for x,y in [(26,9),(129,7),(6,34),(151,40)]:
        pen.line((x-1,y,x+1,y),3)
        pen.line((x,y-3,x,y+3),3)
        pen.point((x,y),2)
    for x in (11,149):
        pen.polygon([(x-2,44),(x,42),(x+2,44),(x,46)],1)
    pen.line((14,44,146,44),1)
    pen.polygon([(75,44),(80,40),(85,44),(80,47)],1)
    pen.point((80,44),2)
    def word(s,x):
        for i,c in enumerate(s):
            big=i==0
            h=32 if big else 22
            for y in range(h):
                row=caps[c][y*7//h]
                for u,v in enumerate(row):
                    if v=='1':
                        im.putpixel((x+u,38-h+y),2 if y<h*.43 or y==h-2 else 1)
            x+=len(row)+1
        return x
    word('PRINCE',14)
    word('NYMPH',101)
    for j,wordmark in enumerate((
        ('01110010001011110','10001011001010001','10001010101010001',
         '11111010101010001','10001010011010001','10001010001011110'),
        ('11111010001011111','00100010001010000','00100011111011110',
         '00100010001010000','00100010001010000','00100010001011111'))):
        for v,line in enumerate(wordmark):
            for u,bit in enumerate(line):
                if bit=='1':
                    pen.line((72+u,12+v*2+j*14,72+u,13+v*2+j*14),2 if j==0 else 1)
    for x in (64,92):
        pen.line((x,25,x+4,25),1)
        pen.point((x+2,24),2)

def figures(im):
    pen=ImageDraw.Draw(im)
    # Backlit travellers on the ledge, facing the tower.
    def shape(c,*pts):pen.polygon(pts,c,0)
    shape(0,(6,103),(25,99),(44,104),(45,111),(6,111))
    pen.line([(9,105),(21,102),(33,102),(44,105)],1)
    shape(1,(26,83),(33,83),(32,100),(35,101),(29,102),(28,91),(26,100),(22,100))
    shape(3,(27,72),(34,73),(37,81),(33,85),(25,85))
    pen.line([(32,73),(35,75),(36,81)],2)
    pen.line([(26,84),(33,84)],1)
    pen.line([(28,85),(33,85)],0)
    pen.line([(27,92),(24,99)],0)
    pen.line([(32,90),(32,98)],0)
    pen.line([(29,77),(28,81),(31,82)],0)
    pen.point((32,84),2)
    shape(1,(27,72),(33,72),(28,77),(24,90),(20,96),(17,92),(9,93),(13,86),(20,81))
    pen.line([(12,90),(19,86),(25,79),(28,74)],0)
    pen.line([(20,92),(23,87),(24,84)],3)
    pen.line([(24,76),(29,72),(32,72)],2)
    shape(1,(27,70),(27,66),(32,65),(34,68),(33,71),(30,72))
    pen.line([(28,68),(32,67),(33,69)],0)
    pen.line([(28,66),(32,65)],2)
    pen.line([(38,95),(38,101),(37,102)],1)
    pen.line([(40,95),(42,101)],2)
    shape(3,(39,79),(42,80),(41,86),(45,98),(40,96),(36,98),(33,97),(37,86))
    pen.line([(40,86),(43,94),(42,94)],1)
    pen.line([(38,90),(36,95)],2)
    shape(1,(37,76),(40,73),(42,75),(42,81),(44,86),(40,83),(39,81),(36,84))
    pen.line([(39,75),(41,74),(42,77)],2)
    pen.line([(38,78),(37,81)],0)
    pen.line([(35,82),(36,83),(38,82)],1)
    pen.line([(39,83),(40,85),(38,89)],1)
    pen.line([(38,86),(41,86)],2)
    pen.point((40,90),1)
    pen.point((41,93),2)
    pen.line([(32,69),(32,71)],1)
    pen.line([(23,102),(34,103),(42,105)],1)
    pen.line([(15,105),(19,104),(21,105)],3)
    pen.line([(33,106),(38,107),(35,110)],3)

# Each menu row is fifteen four-pixel cells, rendered on a black ground.
def menu_data():
    rows=['START GAME','LEVEL: EASY','LEVEL: MEDIUM','LEVEL: HARD',
          'HOW TO PLAY','ENEMY INFO','SOUND: ON','SOUND: OFF',
          'BUILD AN ARMY','UP: WORLD MAP','STORM THE RUINS','SAVE THE NYMPH','FIRE: BACK',
          'IMP: HIT/RUN','OGRE: CHARGE','VAMPIRE: DRAIN','WARLOCK: RAISE']
    order=list(letters)
    # The 6502 renderer indexes the entire row bank with one byte.
    assert len(rows)==17 and all(len(s)<=15 for s in rows)
    return bytes(5*order.index(c) for s in rows for c in s.center(15))

def landscape(im):
    from random import Random
    rand=Random(353)
    d=ImageDraw.Draw(im)
    d.rectangle((0,48,159,111),1)
    # A low sun and broken horizontal bands of cloud over the pass.
    d.ellipse((54,50,68,64),2)
    for x,y,w in [(28,50,23),(33,51,10),(41,55,18),(65,53,11),(71,52,15),
                  (80,49,22),(88,50,9),(84,57,9),(31,58,14),(72,61,9)]:
        d.line((x,y,x+w,y),2)
    for x,y,w in [(5,48,25),(24,49,8),(108,48,52),(127,49,23),(111,50,9),
                  (132,51,16),(143,52,11),(150,53,9)]:
        d.line((x,y,x+w,y),3)
    for x,y,w in [(33,57,18),(96,55,20),(108,53,19),(91,58,15),(49,60,14),(76,59,17)]:
        d.polygon([(x-w,66),(x-4,y+2),(x-2,y+2),(x,y),(x+w,66)],3)
        d.line([(x-7,y+5),(x-4,y+2),(x-2,y+2),(x,y),(x+3,y+1)],2)
        d.line([(x+2,y+3),(x+5,y+5),(x+6,y+5)],0)
    d.polygon([(0,62),(18,58),(43,64),(64,68),(125,60),(159,62),(159,111),(0,111)],3)
    # A pale city across the valley, a dark citadel on the right.
    for x,y,h in [(4,64,7),(9,63,9),(23,63,7),(18,62,8),(13,62,11)]:
        d.rectangle((x-2,y-h+3,x+2,y),2)
        d.line((x+2,y-h+3,x+2,y),1)
        d.polygon([(x-2,y-h+3),(x,y-h-2),(x+2,y-h+3)],3)
        d.line((x,y-h+4,x,y-h+5),0)
    d.rectangle((9,60,18,63),2)
    d.rectangle((13,61,15,63),0)
    d.line([(0,65),(14,64),(29,65),(46,70)],1)
    for x,y,h,w in [(116,74,14,2),(124,73,21,3),(133,71,16,2),
                    (150,72,20,3),(158,74,12,2),(139,71,23,4)]:
        t=y-h
        d.rectangle((x-w,t+7,x+w,y),0)
        d.polygon([(x-w-1,t+8),(x,t),(x+w+1,t+8)],0)
        d.line([(x-w,t+7),(x-1,t+3)],3)
        d.line((x-w,t+9,x-w,y),3)
        for u in range(x-w+1,x+w,2):
            d.line((u,t+10,u,t+11),1 if u%3 else 3)
    d.rectangle((117,68,159,73),0)
    for x in range(117,160,3):
        d.rectangle((x,66,x+1,68),0)
        d.point((x,70),1)
    d.polygon([(132,74),(132,68),(138,63),(144,68),(144,74)],3)
    d.polygon([(134,75),(134,69),(138,65),(142,69),(142,75)],0)
    d.line([(137,73),(137,69),(138,68),(139,69),(139,73)],1)
    d.line([(137,74),(126,79),(136,81),(121,87),(125,91),(114,98)],1)
    # Dark pines frame the warm path and step back in scale toward the keep.
    for x in range(0,160,3):
        y=rand.randrange(76,85) if x<45 else rand.randrange(86,100)
        if 45<x<115 or 117<x<139: continue
        tree(d,x,y,rand.randrange(5,14))
    for x,y,h in [(2,99,31),(10,95,21),(16,94,12),(3,111,20),
                  (157,106,35),(149,101,21),(142,103,14),(131,107,13),
                  (118,108,11),(159,113,22),(144,114,17),(136,112,11)]:
        tree(d,x,y,h)
    d.line([(115,105),(120,103),(123,104),(130,100)],3)

def tree(d,x,y,h):
    d.line((x,y,x,y-h),0)
    for k in range(4):
        r=max(1,(k+2)*h//23)
        b=y-h+(k+2)*h//5
        d.polygon([(x-r,b),(x,b-h//3),(x+r,b)],0)
        if r>2:
            d.line((x-r,b,x-r+1,b-1),1)

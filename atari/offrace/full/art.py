from PIL import Image,ImageDraw
from zipfile import ZipFile
from pathlib import Path
archive=ZipFile(Path(__file__).resolve().parents[1]/'4X4OffRoad.zip')
def decode(name):
    d=archive.read('4X4OffRoad/'+name+'.PCK')
    b=b''.join(bytes([v])*l for v,l in zip(d[::2],d[1::2]))
    return bytes((v>>s)&3 for v in b for s in (6,4,2,0))
def picture(name):
    p=decode(name)
    return Image.frombytes('L',(320,200),b''.join(p[i:i+320] for y in range(200) for i in [32768*(y&1)+y//2*320]))
def rear(n):
    w=[44,48,44,40][n]
    p=decode(['HIGHLSPR','STORMSPR','TARANSPR','KATANSPR'][n])
    # Remove exterior pixels around the truck, retain black interior.
    im=Image.frombytes('L',(w,30),p[:w*30])
    for y in range(30):
        nonzero=[x for x in range(w) if im.getpixel((x,y))]
        for x in range(w):
            if not nonzero or x<min(nonzero) or x>max(nonzero):im.putpixel((x,y),4)
    im=im.crop(im.point(lambda v:0 if v==4 else 255).getbbox()).resize((40,20),Image.NEAREST)
    a=Image.new('L',(44,32),4)
    a.paste(im,(2,5))
    d=ImageDraw.Draw(a)
    for x in (4,32):d.rectangle((x,25,x+7,29),fill=0)
    return a
def banners():
    cards=[picture('TITLE').crop((0,21,320,186)),picture('STREET').crop((0,14,320,128)),picture('SHOP').crop((0,91,320,197)),picture('MART').crop((0,22,320,145))]
    maps=Image.frombytes('L',(320,240),decode('MAPS'))
    cards+=[maps.crop((0,i*60,320,i*60+60)) for i in range(4)]
    trucks=Image.frombytes('L',(176,400),decode('TRUCKS'))
    for i in [3,0,1,2]:
        im=Image.new('L',(320,58),0)
        im.paste(trucks.crop((0,i*100+50,176,i*100+100)),(72,3))
        d=ImageDraw.Draw(im)
        for x in (110,208):d.ellipse((x-8,43,x+8,57),fill=3);d.ellipse((x-6,45,x+6,56),fill=0)
        cards.append(im)
    return [c.resize((160,25),Image.NEAREST) for c in cards]
if __name__=='__main__':
    data=bytearray()
    for c in banners():
        p=c.tobytes()
        data+=bytes(a*64+b*16+d*4+e for a,b,d,e in zip(p[::4],p[1::4],p[2::4],p[3::4])).ljust(1024,b'\0')
    Path('build/cards').write_bytes(data)
if __name__=='__main__':
    text=[]
    def group(key,strings):
        print('s_'+key+' = '+str(len(text)),file=asm)
        text.extend(strings.split('|'))
    asm=open('build/words.asm','w')
    group('pages','4X4 OFF-ROAD RACING|AUTO PARTS ROW|CUSTOM SHOP|AUTO MART|FIELD SERVICE|HALL OF FAME|FINISH LINE|STUCK IN MUD|ROUTE MAP')
    group('terrain','BAJA|DEATH VALLEY|GEORGIA|MICHIGAN')
    group('level','BEGINNER|AMATEUR|SEMI-PRO|PROFESSIONAL')
    group('model','HIGHLANDER|STORMTROOPER|TARANTULA|KATANA')
    group('setup','COURSE|DIFFICULTY|TRUCK|ENTER TOWN|HALL OF FAME')
    group('town','CUSTOM SHOP|AUTO MART|START RACE|CHANGE TRUCK / RESET')
    group('custom','WINCH|SECOND TANK|CAMPER CAP|STANDARD TIRES|MUD TIRES|ALL-TERRAIN|BACK TO TOWN')
    group('mart','SPARE PARTS|SPARE TIRE|COOLANT|BATTERY|MOTOR OIL|TRANS. FLUID|GAS CAN|MECHANIC|MAP|FLASHLIGHT|TOOLS|WATER|BACK TO TOWN')
    group('service','ENGINE|TIRES|RADIATOR|ELECTRICS|OIL SYSTEM|GEARBOX|REFUEL|QUICK FIX|VIEW MAP|RESUME RACE|RETIRE')
    group('hall','BAJA|DEATH VALLEY|GEORGIA|MICHIGAN|RETURN')
    group('finish','RACE AGAIN|NEW GAME')
    group('rock','TAP FIRE TO ROCK FREE')
    group('map','RETURN TO SERVICE')
    group('tips','LEFT/RIGHT CHOOSE    FIRE CONFIRM|UP/DOWN MOVE   FIRE ENTER|FIRE BUY   LEFT REFUND|FIRE BUY   LEFT REFUND|UP/DOWN CHOOSE    FIRE SERVICE|BEST TIMES THIS SESSION|UP/DOWN CHOOSE    FIRE CONFIRM|HOLD FIRE IF WINCH FITTED|FIRE RETURN')
    group('info','CASH $       LOAD    /     WT|FUEL     POS     TIME   :    ROAD    %|MAX     TANK     LOAD     ARMOR|PRICE   SPACE  OWN|DAMAGE   SPARES|CHECKPOINT  -  FREE PARTS|BEST TIMES BY COURSE|NO TIME|BEGINNER - READY TO RACE|LOADOUT RESET ON TRUCK CHANGE|PUSH DOWN DURING RACE FOR SERVICE|PLACE     TIME   :|FIRE TO EXCHANGE TIRES|EQUIPPED|FUEL|FIRE TO RACE')
    group('feedback','|NOT ENOUGH CASH|NO CARGO SPACE|ALREADY FITTED|EMPTY|REMOVE CARGO FIRST|REPAIRED|NEED SUPPLIES OR QUICK FIX|TANK FILLED|TANK FULL|MAP NOT PACKED|REPAIR CRITICAL DAMAGE FIRST|OUT OF GAS - REQUEST TOW|EMERGENCY TOW +15 SEC|NO DAMAGE|QUICK FIX - LOWER ENDURANCE|BUILT IN|SPARE USED|FUEL NEEDED|RACE RETIRED|WINCH RECOVERY|NEW BEST TIME|GAME OVER - NO TRUCKS LEFT')
    group('extra','USED     SEC    PASSED|RECOVERY|CASH|4X4|STEER L/R    FIRE GAS    UP BRAKE|COST   VOL  QTY|CHECKPOINT|RACE SETUP|BACK|HOLD TRIGGER TO WINCH|FIRE SELECT|TRUCKS|KING OF THE ROAD|ENTER INITIALS - FIRE TO SAVE|REFUEL AT EACH CHECKPOINT')
    assert len(text)<256
    for part in ['<','>']:
        print('words'+('lo' if part=='<' else 'hi'),file=asm)
        for i in range(0,len(text),10):print(' dta '+','.join(part+'word'+str(n) for n in range(i,min(i+10,len(text)))),file=asm)
    for i,t in enumerate(text):print('word'+str(i)+' dta '+("d'"+t+"'," if t else '')+'$ff',file=asm)
    asm.close()

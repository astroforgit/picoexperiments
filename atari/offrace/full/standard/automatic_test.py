"""From full run python3 standard/automatic_test.py xl."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
run(15)
press('ddrrdfddf') # Tarantula, Baja, Amateur
assert v('vmax')==76
lastgear=0
lastspeed=0
lastrpm=0
splashed=False
peak=0
for frame in range(160):
    x=v('truckx')
    run(2,7 if x<191 else 11 if x>199 else 15,1)
    speed,gear,rpm=v('speed'),v('gear'),v('rpm')
    peak=max(peak,speed)
    if gear>lastgear:
        print('shift',gear+1,'mph',speed,'rpm index',lastrpm,'->',rpm,flush=True)
        assert speed==[0,18,34,54][gear] and rpm<lastrpm
    if v('splash') and not splashed:
        print('water',lastspeed,'->',speed,'gear',gear+1,flush=True)
        assert speed<lastspeed and not v('hurt') and not any(r[L['DAMAGE']:L['DAMAGE']+6])
        splashed=True
    if v('splash')==8:
        assert 'SPLASH!' in ''.join(chr(c+32) for c in r[L['TITLE']:L['TITLE']+40])
        capture().save(base/'build/splash.png')
    if speed==76:
        assert gear==3 and rpm==11 and a.pokey[1]&15==1 and a.pokey[3]&15==1
    if frame>3:append(capture().convert('RGB'),40)
    lastgear,lastspeed,lastrpm=gear,speed,rpm
pics[0].save(base/'build/gears.gif',save_all=True,append_images=pics[1:],duration=times,loop=0,optimize=False)
assert splashed and peak==76
run(44,14,0)
assert v('gear')==0 and v('speed')==0
def call(name):
    cpu=a.cpu
    cpu.pc=L[name]
    cpu.stPushWord(0x5ff)
    for _ in range(200):
        a.step()
        if cpu.pc==0x600:return
    raise AssertionError(name)
for g in range(4):
    for speed in range(77):
        poke('gear',g)
        poke('speed',speed)
        call('AUTOMATIC')
        n=v('gear')
        assert [0,14,28,46][n]<=speed<[18,34,54,77][n]
        assert v('rpm')==2+round(speed*[.7,.36,.22,.117][n])
for course in range(4):
    events=[r[L['EVENTS']+((i+r[L['OFFSETS']+course])&15)] for i in range(64)]
    assert [events.count(i) for i in (0,2,76,88)]==[32,12,8,12]
print('Shifts, cruise volume, splash, braking, 308 gear combinations and obstacle counts PASS')

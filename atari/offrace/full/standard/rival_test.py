"""From full run python3 standard/rival_test.py xe or xl."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
run(15)
press('dddfddf')
def call(label,y=0):
    a.cpu.y=y
    a.call(L[label])
def gap(value):
    r[L['LEAD']:L['LEAD']+2]=value.to_bytes(2,'little')
def position():
    return int.from_bytes(r[L['LEAD']:L['LEAD']+2],'little')
poke('back',64)
poke('bend',16)
if xe:
    call('XECALL',3)
    for place in (17,16,2):
        poke('place',place)
        for depth in range(64):
            poke('fine',depth)
            call('PACKCARS')
            assert v('fine')==(depth if place==17 else 38+26*depth//64)
            assert v('fine')<64 and r[L['BOTTOMS']+v('fine')]<42
            if v('farvisible'):
                assert v('farz')<=38
# All drivers use identical ink at equal depth, including blocking drivers.
def draw(blocker):
    r[16384:18064]=bytes([85])*1680
    for name,value in [('doom',blocker),('kind',18),('depth',13),('fine',52),('objx',128),('lane',32)]:
        poke(name,value)
    call('DRAWOBJ')
    return bytes(r[16384:18064])
normal=draw(0)
assert normal==draw(1) and len(set(normal))>5
# Hold throttle in the same lane for 3 seconds, then pull out on either side.
def step(stick=15,fire=1):
    a.set_input(stick=stick,trig=fire)
    poke('bend',16)
    call('DRIVE')
    poke('bend',16)
    call('DRIVE')
    poke('bend',16)
    if xe:
        poke('grade',6)
        poke('steerpower',5)
    call('WORLD')
for place in (17,16,15,2):
    for direction in (7,11):
        for name,value in [('place',place),('rivalid',place),('lastcar',0),('stalk',32),('rivalx',128),('truckx',128),('speed',64),('hurt',0),('following',0),('alongside',0),('doom',int(place==16))]:
            poke(name,value)
        contact=(18 if xe and place!=17 else 45)*128
        gap(contact-20)
        r[L['DIST']:L['DIST']+3]=(2048).to_bytes(3,'little')
        a.set_input(trig=1)
        call('WORLD')
        step()
        assert v('following') and v('truckx')==128 and position()>=contact
        locked=position()
        initial=v('speed')
        wear=bytes(r[L['DAMAGE']:L['DAMAGE']+6])
        for frame in range(75):
            # Leave scenery and road events out of the traffic test.
            r[L['DIST']:L['DIST']+3]=(2048).to_bytes(3,'little')
            previous=v('speed')
            step()
            assert v('truckx')==128 and v('place')==place and position()==locked
            assert previous-1<=v('speed')<=previous
            assert not v('hurt') and bytes(r[L['DAMAGE']:L['DAMAGE']+6])==wear
        assert v('speed')==initial-4
        for frame in range(14):
            previous=v('truckx')
            step(direction)
            assert abs(v('truckx')-previous)<=6
        assert not v('following') and v('alongside') and position()>locked
        for frame in range(210):
            r[L['DIST']:L['DIST']+3]=(2048).to_bytes(3,'little')
            step()
            if v('place')!=place:break
        assert v('place')==place-1 and v('speed')>initial-4
# Let the truck ahead pull away when braking. No kick or forced throttle.
poke('place',17)
poke('rivalid',17)
poke('alongside',0)
poke('following',0)
poke('stalk',32)
poke('rivalx',128)
poke('truckx',128)
poke('speed',64)
gap(45*128)
r[L['DIST']:L['DIST']+3]=(2048).to_bytes(3,'little')
call('WORLD')
assert v('following')==60
for _ in range(10):step(14,1)
assert position()<45*128 and not v('following') and v('speed')==24 and v('truckx')==128
print('PASS: smooth following, no rear wear, left/right passes and rank changes')
for sector in range(128):
    for offset in (0,2047):
        r[L['DIST']:L['DIST']+3]=(sector*2048+offset).to_bytes(3,'little')
        call('ROUTEPOS')
        assert a.cpu.a==sector
        call('ROUTEINDEX')
        assert a.cpu.a==sector//2
print('PASS: all 128 distance steps and 64 fuel sections')

# Compare actual back-buffer rows to the generated art, including both
# shoulders, across the 256-entry bend cycle and all scroll phases.
if xe:
    road=(base/'build/road').read_bytes()
    curves=(base/'build/curve').read_bytes()
    grades=(base/'build/grades').read_bytes()
    phases=(base/'build/phase').read_bytes()
    turns=(base/'build/turns').read_bytes()
    waves=(base/'build/terrainwave').read_bytes()
    for i,bend in enumerate(turns):
        phase=(i//2)%4
        poke('back',72 if i&1 else 64)
        poke('course',0)
        poke('bend',bend)
        d=256*i+64*(phase%4)
        r[L['DIST']:L['DIST']+3]=d.to_bytes(3,'little')
        call('XECALL',3)
        call('ROAD')
        for y in range(42):
            source=grades[106*waves[i]+y]
            offset=256*source+curves[42*bend+source]+phases[(d//64%8)*42+y]
            addr=v('back')*256+40*y
            assert r[addr:addr+40]==road[offset:offset+40],(i,y)
    print('PASS: 10752 road and shoulder rows')

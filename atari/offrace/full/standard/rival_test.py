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
# Run the world path at collision depth for the first, blocking and regular cars.
for place in (17,16,15,2):
    for name,value in [('place',place),('rivalid',place),('lastcar',0),('stalk',32),('rivalx',128),('truckx',128),('speed',64),('hurt',0),('doom',int(place==16))]:
        poke(name,value)
    contact=(35 if xe and place!=17 else 52)*64
    gap(contact)
    call('WORLD')
    assert v('speed')==56 and v('lastcar')==place and v('hurt')==12
    assert abs(v('truckx')-128)==32 and position()<contact and v('place')==place
    wear=bytes(r[L['DAMAGE']:L['DAMAGE']+6]),v('sidehits') if xe else 0
    poke('truckx',128)
    poke('hurt',0)
    gap(contact)
    call('WORLD')
    assert position()<contact and v('speed')==56 and v('truckx')!=128
    assert wear==(bytes(r[L['DAMAGE']:L['DAMAGE']+6]),v('sidehits') if xe else 0)
    poke('truckx',50)
    gap(4095)
    call('WORLD')
    assert position()==4095
    call('DRIVE')
    assert v('place')==place-1
print('PASS: full colour, projection bounds, rebound, wear lock and clean passes')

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

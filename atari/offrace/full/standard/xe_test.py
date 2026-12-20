"""From full run python3 standard/xe_test.py xe."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
assert xe
bank=a.mem.banks[0]
routes=(base/'build/routes').read_bytes()
assert bank[L['ROUTES']-16384:L['ROUTES']-16384+256]==routes
art=(base/'build/terrain').read_bytes()
assert bank[8192:8192+len(art)]==art
run(15)
press('ddrrdfddf')
assert v('state')==1
def action(y,x=0):
    a.cpu.y=y
    a.cpu.x=x
    a.call(L['XECALL'])
    assert r[0xd301]==255
for i,b in enumerate(routes):
    poke('course',i>>6)
    r[L['DIST']:L['DIST']+3]=((i%64)*2048).to_bytes(3,'little')
    action(0)
    assert v('surface')==b&7 and v('lane')==b&112,(i,b,v('surface'),v('lane'))
for i in range(48):
    poke('surface',4+i//12)
    action(2,16+i%12)
    assert r[0x1f50:0x1f90]+r[0x9550:0x9590]==art[i*128:i*128+128],i
for k in (4,5,6,7):
    poke('surface',k)
    poke('speed',60)
    action(1)
    if k==4:assert v('flight')==12
    if k==5:assert v('mire') and v('speed')==30
    if k==6:assert v('slide')
    if k==7:assert v('hurt')
    for _ in range(30):action(3)
    assert not (v('flight') or v('slide') or v('mire'))
print('PASS: 256 sections, 48 sprites, bank restoration, jumps, mud, ice and pits')
# Drive the actual road projection and collision routine at contact depth.
# Call from a fresh machine so no interrupted game stack is reused.
a=XE(base/'offrace-xe.xex')
boot_game(a)
r=a.mem.ram
run(15)
press('ddrrdfddf')
poke('place',1)
poke('truckx',128)
poke('bend',16)
for k in (4,5,6,7):
    section=next(i for i,b in enumerate(routes) if b&7==k and b>>4==2)
    poke('course',section>>6)
    r[L['DIST']:L['DIST']+3]=((section%64)*2048+1800).to_bytes(3,'little')
    a.call(L['XERESET'])
    poke('speed',60)
    poke('hurt',0)
    poke('passed',0)
    a.call(L['WORLD'])
    assert v('passed') and v({4:'flight',5:'mire',6:'slide',7:'hurt'}[k]),(k,v('objx'))
    old=v('speed')
    a.call(L['WORLD'])
    assert old==v('speed')
print('PASS: projected contact and single-hit lock')
assert v('lastpart')==5
for surface,kind,part in [(1,2,1),(2,76,2),(7,2,1)]:
    poke('surface',surface)
    poke('kind',kind)
    poke('speed',36)
    a.call(L['IMPACT'])
    assert v('lastpart')==part
poke('speed',23)
a.call(L['IMPACT'])
assert v('lastpart')==255
print('PASS: tyre, radiator and low-speed contact')

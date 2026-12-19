"""From full run python3 standard/effects_test.py xl. Seed race scenarios in RAM."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
run(15)
press('dddfddf')
run(6)
guard=bytes(r[L['WORKSHOP']:0x5000])
def setup(course,phase):
    poke('course',course)
    pos=phase*16384+240
    r[L['DIST']:L['DIST']+3]=pos.to_bytes(3,'little')
    poke('segment',pos//2048)
    poke('checkpoint',16*(1+pos//32768))
    poke('truckx',128)
    poke('speed',44)
    poke('fuel',45)
    poke('hurt',0)
    poke('rough',0)
    poke('lead',0)
    r[L['LEAD']+1]=5
    run(8,15,1)
    assert v('skyphase')==phase
    assert v('state')==1
    assert bytes(r[L['WORKSHOP']:0x5000])==guard
scene=Image.new('RGB',(1280,752))
for n,(course,phase) in enumerate([(0,0),(1,2),(2,3),(3,4)]):
    setup(course,phase)
    for k in range(25):
        x=v('truckx')
        run(2,7 if x<125 else 11 if x>131 else 15,1)
        if k==18:scene.paste(capture().convert('RGB'),(640*(n%2),376*(n//2)))
        frame=Image.new('RGB',(640,388))
        frame.paste(capture().convert('RGB'),(0,6))
        append(frame,40)
scene.save(base/'build/stages.png')
assert v('drops')!=0
assert a.pokey[1] and a.pokey[3]
poke('hurt',30)
poke('lastpart',5)
r[L['DAMAGE']:L['DAMAGE']+6]=bytes([1,0,3,2,1,7])
run(4,15,1)
assert a.pokey[5]
press('d')
check(4)
assert not any(a.pokey[1:6:2])
press('ddddd')
check(4,5)
menupic().save(base/'build/garage.png')
assert r[0x4400+32]==255
assert r[0x4400+800+32]==255
# The workshop writes its own immediate gauge offset and cursor ink.
changed={L['WORKSHOP']+i for i,(before,after) in enumerate(zip(guard,r[L['WORKSHOP']:0x5000])) if before!=after}
assert changed=={L['GAUGE']+1},changed
assert r[L['MARK']+1]==0x55 and r[L['GAUGE']+1]==5
append(menupic(),1500)
pics[0].save(base/'build/conditions.gif',save_all=True,append_images=pics[1:],duration=times,loop=0,optimize=False)
print('Daylight, sunset, wet and snowy courses, sound and service panel PASS')

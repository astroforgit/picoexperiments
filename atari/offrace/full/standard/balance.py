"""Run from full with python3 standard/balance.py xl."""
exec(open('drive.py').read().split('run(15)\npress')[0])
run(15)
# Select the Stormtrooper, buy a spare tank and a can, start.
press('ddrdffdfuufdfddddddf')
check(3,6)
assert r[L['ITEMS']+12]==1 and r[L['ITEMS']+1]==1
press('ddddddfddf')
assert v('state')==1 and v('fuel')==85
run(12,5,1) # diagonal down-right is not a request for field service
assert r[0x230:0x232]==L['DL'].to_bytes(2,'little')
def segment(n):
    r[L['DIST']:L['DIST']+3]=(n*4096).to_bytes(3,'little')
    run(8)
poke('fuel',1)
segment(1)
assert v('fuel')==85 and r[L['ITEMS']+12]==0 and v('canflash')
assert r[0x230:0x232]==L['DL'].to_bytes(2,'little')
segment(16)
run(10)
assert v('checkpoint')==32 and v('pitwindow')
press('d')
assert v('free')
assert v('fuel')==85
check(4,9)
press('f')
run(6)
assert r[0x230:0x232]==L['DL'].to_bytes(2,'little')
# Invoke assembled routines with a sentinel return PC.
def call(label,x=0):
    cpu=a.cpu
    cpu.pc=L[label]
    cpu.x=x
    cpu.stPushWord(0x5ff)
    for _ in range(500):
        a.step()
        if cpu.pc==0x600:return
    raise AssertionError(label)
def title():
    return ''.join(chr(32+x) for x in r[L['TITLE']+13:L['TITLE']+40]).strip()
poke('canflash',0)
poke('hurt',0)
poke('rough',0)
for i in range(1,5):
    poke('checkpoint',16*i)
    poke('segment',16*i-4)
    call('NAVIGATOR')
    assert title()==('NEXT CHECKPOINT '+str(25*i)+'%' if i<4 else 'FINAL STRETCH'),title()
    poke('segment',16*i-2)
    call('NAVIGATOR')
    assert title()==('CHECKPOINT AHEAD' if i<4 else 'FINISH AHEAD'),title()
poke('hurt',22)
for k,name in enumerate(['ENGINE','TIRES','RADIATOR','ELECTRICS','OIL SYSTEM','GEARBOX']):
    poke('lastpart',k)
    r[L['DAMAGE']+k]=9
    call('NAVIGATOR')
    assert title().split()==['HIT','-',*name.split(),'9/9'],title()
    call('FOCUSDAMAGE')
    assert v('choice')==k
    r[L['DAMAGE']+k]=0
print('All checkpoint signs, impact reports and service selections PASS')
for truck in range(4):
    poke('truck',truck)
    for level in range(4):
        poke('level',level)
        for part in range(6):
            for old in range(10):
                poke('critical',0)
                r[L['DAMAGE']+part]=old
                call('WEAR',part)
                delta=max(1,level-r[L['ARMOR']+truck]) if level else 0
                assert r[L['DAMAGE']+part]==min(9,old+delta)
    for mass in (0,30,60):
        for speed in (25,56,57,64):
            poke('speed',speed)
            poke('mass',mass)
            poke('fuel',r[L['TANK']+truck])
            for n in range(1,17):
                poke('segment',n)
                call('CONSUME')
                assert v('fuel')>0,(truck,mass,speed,n)
print('Fuel purchase, reserve, checkpoint, 960 damage cases and 48 fuel runs PASS')

# Separate run with a failed gearbox and no fluid in the inventory.
exec(open('drive.py').read().split('run(15)\npress')[0])
run(15)
press('dddfddf')
r[L['DAMAGE']+5]=9
poke('critical',9)
run(14)
check(4,5)
def hint():
    return ''.join(chr(32+x) for x in r[L['SCREEN']+575:L['SCREEN']+597]).strip()
assert hint()=='NO SPARE - QUICK FIX',hint()
press('ddf')
assert r[L['DAMAGE']+5]==0 and v('weakness')==1
press('ddf')
run(6)
assert r[0x230:0x232]==L['DL'].to_bytes(2,'little')
print('Gearbox failure, quick fix hint and return to driving PASS')

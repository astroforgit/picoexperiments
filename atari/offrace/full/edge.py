"""Directed tests with seeded race situations; controls use joystick only."""
exec(open('check.py').read().split('run(15)')[0])
run(15)
press('rrddrrr')
assert v('course')==2 and v('truck')==3
press('dff')
check(2)
press('uuu'+'f')
assert r[L['ITEMS']+4]==1 and v('cash')==160
press('df')
assert r[L['ITEMS']+5]==1 and v('cash')==150
press('dfdf')
check(3)
press('u'+'u'+'ffff')
assert v('cargo')==16
press('uuuu'+'f')
assert v('notice')==2
press('dddddfddf')
assert v('state')==1
poke('rough',1)
poke('truckx',18)
poke('speed',36)
r[L['DIST']:L['DIST']+3]=(4088 if xl else 2040).to_bytes(3,'little')
run(12)
check(7)
press('fffff')
run(6)
assert v('truckx')==128 and v('damage')==0
poke('critical',9)
poke('damage',9)
run(12)
check(4)
press('uuf')
assert v('notice')==11
press('uuf')
assert v('weakness')==1 and v('damage')==0
poke('fuel',0)
press('uf')
assert v('fuel')==v('fullfuel')
press('dddf')
run(6)
for n in [2,1,0]:
    poke('wreck',2)
    run(15)
    assert v('lives')==n
    if n:
        check(4)
        press('uuf')
        run(6)
check(6)
assert v('notice')==22
press('df')
check(0)
press('dlddf')
assert v('level')==0 and v('state')==1
print('edge tests PASS')

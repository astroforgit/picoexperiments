"""From full run python3 standard/service_test.py xl (or xe)."""
exec(open('drive.py').read().split('run(15)\npress')[0])
run(15)
press('dddfddf')
def racing():
    assert r[0x230:0x232]==L['DL'].to_bytes(2,'little') and v('state')==1
def key(code):
    a.set_input(trig=1)
    a.skstat=0xfb
    a.kbcode=code
    a.run_frames(8)
racing()
# Releasing the key must leave FIRE held safely through the menu transition.
key(0x20)
racing()
key(0x21)
run(12,fire=1)
assert v('page')==4 and not v('free') and not v('speed')
run(6)
check(4)
press('uuf')
run(6)
racing()
for n in [16,32,48]:
    poke('speed',55)
    poke('fuel',1)
    poke('segment',n-1)
    r[L['DIST']:L['DIST']+3]=(n*2048-10).to_bytes(3,'little')
    run(12,fire=1)
    racing()
    assert v('pitwindow') and v('speed')>=55 and v('fuel')==v('fullfuel')
    assert v('checkpoint')==n+16
    if n==16:
        poke('damage',4)
        press('d')
        check(4,9)
        assert v('free')
        press('ddf')
        assert v('damage')==0
        press('uuf')
        run(6)
        racing()
    elif n==32:
        poke('pitwindow',2)
        run(8,fire=1)
        key(0x21)
        run(8)
        check(4)
        assert not v('free')
        press('uuf')
        run(6)
        racing()
# Simulate critical failure and ensure holding the trigger cannot confirm.
poke('pitwindow',0)
poke('critical',9)
r[L['DAMAGE']+5]=9
run(15,fire=1)
assert v('page')==4 and v('choice')==5 and v('critical')==9
run(6)
check(4,5)
# Direct calls after the interactive test: no six-hit destruction.
poke('critical',0)
poke('level',1)
poke('kind',2)
if xe:
    a.call(L['XERESET'])
    poke('surface',1)
poke('speed',40 if xe else 55)
r[L['DAMAGE']:L['DAMAGE']+6]=bytes(6)
for i in range(6):a.call(L['IMPACT'])
assert not v('wreck') and not v('critical') and sum(r[L['DAMAGE']:L['DAMAGE']+6])==6
poke('kind',18)
poke('speed',64)
a.call(L['SCRAPE'])
assert v('speed')==56 and sum(r[L['DAMAGE']:L['DAMAGE']+6])==6
print('PASS: Space, Down, three automatic fills, optional free service, critical failure and six hits')

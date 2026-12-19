"""From full run python3 standard/wear_test.py xe."""
exec(open('drive.py').read().split('run(15)\npress')[0])
assert xe
run(15)
press('dddfddf')
def reset(level=1,truck=0):
    a.call(L['XERESET'])
    r[L['DAMAGE']:L['DAMAGE']+6]=bytes(6)
    for key in ('critical','wreck','rough','hurt','weakness'):poke(key,0)
    poke('level',level)
    poke('truck',truck)
def action(y):
    a.cpu.y=y
    a.call(L['XECALL'])
    assert r[0xd301]==255
def contact(k,speed):
    poke('surface',k)
    poke('kind',76 if k==2 else 2)
    poke('speed',speed)
    action(1)
def tick(n):
    for _ in range(n):action(3)
def verify(*damage):
    actual=tuple(r[L['DAMAGE']:L['DAMAGE']+6])
    assert actual==damage,(actual,damage)
    a.call(L['INSTRUMENTS'])
    for i,d in enumerate(actual):
        dst=r[L['SPOTLO']+i]+256*r[L['SPOTHI']+i]
        for j in range(5):assert r[dst+j*80]==r[L['FD'+str(j)]+d]
for level in range(4):
    for truck,armor in enumerate([1,2,1,0]):
        for speed in [23,24,35,36,49,50,55,56,64,65,72]:
            for hazard in [1,2,7]:
                reset(level,truck)
                contact(hazard,speed)
                d=[0]*6
                threshold=max(36 if level==1 else 24,32 if hazard==7 else 0)
                if level and speed>=threshold:
                    part=2 if hazard==2 else 5 if hazard==7 and speed>=56 else 1
                    d[part]=min(3,max(1,1+(speed>=50)+(speed>=65)+level-armor))
                verify(*d)
print('PASS: 528 solid contacts and dashboard digits')
for level in [0,1]:
    reset(level)
    for speed in [55,56,56]:
        contact(4,speed)
        tick(11)
        verify(0,0,0,0,0,0)
        tick(1)
    tick(10)
    verify(0,level,0,0,0,0)
    contact(5,49)
    contact(5,50)
    verify(0,level,0,level,0,0)
    poke('speed',20)
    poke('rough',1)
    tick(74)
    poke('rough',0)
    tick(1)
    poke('rough',1)
    tick(74)
    verify(0,level,0,level,0,0)
    tick(76)
    verify(level,level,0,level,level,0)
    poke('kind',18)
    for speed in [54,55,60,64]:
        poke('speed',speed)
        a.call(L['SCRAPE'])
    verify(2*level,level,0,level,level,0)
reset()
for i in range(3):
    contact(1,68)
    assert v('critical')==(9 if i==2 else 0)
    assert v('wreck')==(1 if i==2 else 0)
    verify(0,3*(i+1),0,0,0,0)
print('PASS: landing, deep mud, sustained verge, rivals, Beginner and genuine failure')

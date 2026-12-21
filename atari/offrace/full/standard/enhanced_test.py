"""From full: python3 standard/enhanced_test.py xe. No ANTIC emulation."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
assert xe
run(15)
press('dddfddf')
assert v('state')==1
def runsub(name,y=0):
    a.cpu.y=y
    if name=="LIGHTING":a.cpu.x=v("course")
    start=a.cpu.processorCycles
    a.call(L[name])
    assert r[0xd301]==255
    return a.cpu.processorCycles-start
for bank in (1,2):
    assert a.mem.banks[bank][:16000]==(base/f'build/poses{bank-1}').read_bytes()
for m in range(4):
    poke('truck',m)
    runsub('XERESET')
    for num in range(40):
        poke('frameid',num+40*(m%2))
        source=(m%2)*8000+num//4*800+num%4*192
        poke('artread',source&255)
        r[L['ARTREAD']+1]=64+source//256
        runsub('PREPAREPOSE')
        n=112 if num%4==3 else 96
        assert r[0x8600:0x8600+n]+r[0x8700:0x8700+n]==a.mem.banks[1+m//2][source:source+2*n]
print('PASS: all 160 truck poses and masks')
poke('truck',0)
runsub('XERESET')
poke('speed',55)
a.set_input(stick=7,trig=1)
cycles=[]
pics=[]
def frame(section,fraction,lead,place,course):
    distance=section*4096+fraction
    r[L['DIST']:L['DIST']+3]=distance.to_bytes(3,'little')
    r[L['LEAD']:L['LEAD']+2]=(lead*128).to_bytes(2,'little')
    for name,value in [('place',place),('speed',55),('course',course),('segment',section),('truckx',128),('tick',fraction//8%256),('hurt',0),('passed',0),('oldframe',255),('oldcurve',255),('grade',255)]:
        poke(name,value)
    poke('checkpoint',(section//16+1)*16)
    poke('fuel',55)
    poke('state',1)
    cost=[runsub('MANAGER'),runsub('DRIVE')+runsub('DRIVE'),runsub('XECALL',3),runsub('ENGINE'),runsub('ROAD'),runsub('WEATHER'),runsub('WORLD'),runsub('LIGHTING'),runsub('HUD')]
    assert v('state')==1 and 0<=v('grade')<=12
    assert v('frameid')==v('oldframe')
    if place>2 and lead>=30:assert v('farvisible')
    assert all(150<=n<=191 for n in r[L['HILLROWS']:L['HILLROWS']+42])
    cycles.append(sum(cost)+160)
    r[L['ROADADR']+1]=v('back')
    r[L['SKYADR']]=r[L['SKYLO']+course]
    r[L['SKYADR']+1]=r[L['SKYHI']+course]
    return cost
for n in (0,4,6,9,24,32,63):
    for f in (100,1100,1740):
        c=frame(n,f,57,9,2 if n in (24,32) else 0)
    print(n,cycles[-1],c,flush=True)
    pics.append(capture().convert('RGB').crop((0,0,640,256)))
print('6502 cycles min/mean/max',min(cycles),sum(cycles)//len(cycles),max(cycles))
out=Image.new('RGB',(640,256*len(pics)))
for i,pic in enumerate(pics):out.paste(pic,(0,256*i))
out.save(base/'build/xe-measure.png')

# Check the actual control and sound paths, not just the generated data.
def tickxe():
    runsub('XECALL',3)
def part(i,value):
    r[L['DAMAGE']+i]=value
r[L['DAMAGE']:L['DAMAGE']+6]=bytes(6)
poke('speed',55)
poke('rough',0)
poke('flight',0)
poke('slide',0)
poke('mire',0)
poke('state',1)
poke('course',0)
poke('vmax',72)
a.set_input(stick=15,trig=1)
for i in range(64):
    r[L['DIST']+1]=i
    tickxe()
    assert v('grade')==(base/'build/terrainwave').read_bytes()[i]
    assert list(r[L['BOTTOMS']:L['BOTTOMS']+64])==sorted(r[L['BOTTOMS']:L['BOTTOMS']+64])
    assert max(r[L['BOTTOMS']:L['BOTTOMS']+64])<42
for grade,expected in [(1,32),(6,31),(11,31)]:
    poke('speed',30)
    poke('grade',grade)
    poke('tick',1)
    runsub('PUSHGAS')
    assert v('speed')==expected
poke('grade',6)
poke('tick',3)
part(0,5)
runsub('PUSHGAS')
assert v('speed')==31
part(0,0)
part(1,7)
tickxe()
assert v('steerpower')==3
part(1,0)
part(2,5)
poke('speed',60)
poke('temperature',74)
tickxe()
assert v('temperature')==75 and v('speed')==59
part(2,0)
part(3,5)
poke('skyphase',4)
poke('tick',18)
tickxe()
assert r[L['PF2']+1]==8
part(3,0)
part(4,5)
poke('speed',70)
tickxe()
assert v('speed')==69 and r[L['PF2']+1]==14
part(4,0)
part(5,7)
poke('gear',3)
poke('speed',53)
tickxe()
assert v('gear')==2 and v('shiftlen')==6
runsub('PUSHGAS')
assert v('speed')==53
part(5,0)
poke('speed',60)
poke('shifttime',0)
voices=set()
for m in range(4):
    poke('truck',m)
    runsub('ENGINE')
    voices.add(a.pokey[2])
assert len(voices)==4
poke('shifttime',0)
poke('thud',0)
a.set_input(stick=14)
runsub('ENGINE')
assert a.pokey[7]==0xa2
runsub('MUTE')
assert not any(a.pokey[1:8:2])
print('PASS: grade, all six damage paths, truck voices, braking and mute')

# A skid moves the truck during the tick. Traffic is evaluated
# later in WORLD. Cache selection must use the final byte alignment.
a.set_input(stick=15,trig=1)
poke('truck',1)
runsub('XERESET')
poke('flight',0)
poke('speed',55)
poke('doom',1)
for direction in (-2,2):
    for x in range(120,136):
        poke('slide',5)
        poke('driftxe',direction&255)
        poke('truckx',x)
        tickxe()
        assert v('truckx')==x+direction
        for behind in [False,True]:
            poke('following',0)
            if behind:
                poke('objx',v('truckx')+2)
                poke('fine',45)
                poke('alongside',0)
                runsub('TRAFFIC')
                assert v('truckx')==x+direction
            runsub('XEGROUND')
            runsub('PREPAREPOSE')
            f=v('oldframe')
            assert f&3==((v('truckx')+10)>>1)&3
            length=112 if f%4==3 else 96
            start=(f//4)*800+(f%4)*192
            assert r[0x8600:0x8600+length]+r[0x8700:0x8700+length]==a.mem.banks[1][start:start+2*length]
print('PASS: 64 skid and following alignments')

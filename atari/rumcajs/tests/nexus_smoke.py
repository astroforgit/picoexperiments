"""Integration checks against the assembled XEX with the sibling VBXE emulator."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,str(Path('../lair/tools').resolve()))
from emu import Atari

symbols={k:int(v,16) for k,v in re.findall(r'^sym\s+.*?name="(_\w+)".*?,val=(0x[0-9A-Fa-f]+)',Path('gen/nexus.dbg').read_text(),re.M)}
levels=json.loads(Path('nexus/levels.json').read_text())
symbols.update({name:int(addr,16) for addr,name in re.findall(r'^al ([0-9A-Fa-f]+) \.(_\w+)$',Path('gen/nexus.lbl').read_text(),re.M)})
a=Atari('rumcajs.xex')
a.boot()
a.run_frames(70)
r=a.mem.ram
def g(k,w=1):
    return int.from_bytes(r[symbols['_'+k]:symbols['_'+k]+w],'little')
def setv(k,v,w=1):
    p=symbols['_'+k];r[p:p+w]=(v%(256**w)).to_bytes(w,'little')
def call(k):a.call(symbols['_'+k])
def step(stick=15,fire=0):
    a.set_input(stick=stick,trig=fire)
    call('update')
def locate(x,y):
    setv('px',x,2);setv('py',y,2);setv('vx',0,2);setv('vy',0,2);setv('listx',-3000,2)
def area(z,x,y):
    setv('zone',z);setv('spawnx',x,2);setv('spawny',y,2);call('load')
assert g('area')==0 and (g('px',2),g('py',2))==(380,1000)
assert a.vregs[64]==1 and {v for _,reg,v in a.xdl_writes if reg==0x42}>={0xd0,0xd8}
assert all(not any(p[i]&15 for i in (1,3,5,7)) for p in a.pokey_log)
assert g("gun")==1
a.screenshot('gen/nexus-play.png')
a.run_frames(20,lambda f:dict(stick=7))
assert g('px',2)>390
a.run_frames(16,lambda f:dict(stick=6))
assert g('py',2)<994
a.screenshot('gen/nexus-jump.png')
# Fire wins even when the input mapping also asserts Up and the second trigger.
for stick,second in [(15,0),(14,0),(15,1),(14,1)]:
    area(2,380,1000);step();step()
    setv('buffer',3)
    a.set_input(stick=stick,trig=1,trig1=second);call('update')
    assert g('shootcd')==16 and g('py',2)==1000 and not g('vy',2)
    for _ in range(5):call('update')
    assert g('py',2)==1000
# Original source physics: acceleration and variable jump at the real opening spawn.
def leap(hold):
    area(2,380,1000)
    for _ in range(3):step()
    ys=[]
    for t in range(65):
        step(14 if t<hold else 15);ys.append(g('py',2))
    assert ys[-1]==1000
    return 1000-min(ys)
tap=leap(1);full=leap(8)
assert 6<=tap<=13 and 23<=full<=40,(tap,full)
area(2,380,1000);step();step(7)
assert g('vx',2)==64
for _ in range(35):step(7)
assert g('px',2)>390
# Exercise every area using its actual bounds and its loaded authored object count.
for z,num in enumerate([5,4,0,1,2,3]):
    b=levels[num][0];area(z,b[1]*8,b[2]*8+12)
    assert g('area')==num and g('count')==sum(i[0]>=64 for i in levels[num])
    call('visible');call('render')
# Walk out of the mine into the next area through the native transition.
area(3,1085,984);step(7)
assert g('zone')==4 and g('area')==2
area(2,380,1000)
def obj(k,which=0):
    return [b for b in levels[g('area')] if b[0]==k][which]
def stand(k):
    _,x,y,*_=obj(k);locate((x-1)*8+4,(y-1)*8+8);call('visible')
stand(74);call('interact');assert g('gems',2)==1
stand(77);call('interact');assert g('gun')
step(15,1);assert g('shootcd')==16
step();assert a.pokey[7]&15 or g('fxid')==60
stand(73);call('interact');assert g('keys')
stand(72);setv('edge',1);call('interact');assert g('keys')==0 and g('movingnum')
stand(75);call('interact');setv('hp',1);call('hurt');assert g('respawn')
for _ in range(120):step()
assert g('gun') and g('hp')==g('maxhp')
# Use an authored bomb pickup and breakable in the eastern area.
area(5,8,920);stand(78);call('interact');assert g('bombs')
_,x,y,w,h=obj(67);locate((x-1)*8+12,(y-1+h)*8);call('visible')
a.set_input(stick=13,dash=1);call('update');assert g('bombcd');setv('edge',0)
for _ in range(125):
    call('weapons');call('platforms')
entries=[b for b in levels[g('area')] if b[0]>=64]
assert r[symbols['_removed']+next(i for i,b in enumerate(entries) if b[0]==67)]
print('Verified all six areas, outdoor display, audio, jumps (%d/%d px), transition, key/lock, moving platform, gun, checkpoint, bombs and breakable.'%(tap,full))
# Approach the relocated lever from the upper return entrance. Its neighbor
# controls a different gate and must stay off on this side of the lever.
area(4,128,920)
for _ in range(16):
    if g('px',2)>=137:break
    step(7)
step(14)
assert g('zone')==4 and r[symbols['_switchdir']+2*g('area')]==1
gate_y=symbols['_oy']  # First object in the guardian room is the vertical gate.
before=int.from_bytes(r[gate_y:gate_y+2],'little')
step()
assert int.from_bytes(r[gate_y:gate_y+2],'little')<before
print('Verified the relocated upper-gallery lever moves its gate.')
# Drive the assembled combat handler with its normal cc65 calling convention.
# This isolates the two different boss rules from the route through the six maps.
sp=int(re.search(r'al ([0-9A-Fa-f]+) \.sp$',Path('gen/nexus.lbl').read_text(),re.M)[1],16)
def boss_hit(amount):
    top=int.from_bytes(r[sp:sp+2],'little')-1
    r[top]=g('boss_index');r[sp:sp+2]=top.to_bytes(2,'little')
    a.cpu.a=amount;call('hit')
area(4,64,986)
for _ in range(50):boss_hit(1)
assert g('movingnum')==1 and not g('winning')
area(0,1944,930)
for cycle in range(4):
    if cycle:
        locate(1944,920);call('visible');call('monsters')
    assert g('shield')==30
    for _ in range(30):boss_hit(1)
    assert r[symbols['_stun']+g('boss_index')*2]==240
    boss_hit(4)
assert g('winning')
call('render');call('show')
print('Verified gate activation after the eastern guardian and four shield/bomb cycles leading to the ending.')

# Check displacement, since a stalled gate can still have an active motor.
call('newgame')
entries=[b for b in levels[0] if b[0]>=64]
def index_of(k):
    return next(i for i,b in enumerate(entries) if b[0]==k)
def word_at(name,i):
    p=symbols['_'+name]+2*i
    return int.from_bytes(r[p:p+2],'little')
def place_enemy(i,x,y):
    for name,value in [('ox',x),('oy',y)]:
        p=symbols['_'+name]+2*i
        r[p:p+2]=value.to_bytes(2,'little')
stand(72);step();step(14)
assert not g('movingnum')
stand(73);call('interact')
for switch,gate,axis,direction in [(72,69,'ox',1),(71,68,'oy',-1)]:
    stand(switch);step();step(14)
    i=index_of(gate)
    anchor=word_at(axis,i)
    for _ in range(3):call('platforms')
    assert (word_at(axis,i)-anchor)*direction>0
    step();step(14)
    turned=word_at(axis,i)
    for _ in range(3):call('platforms')
    assert (word_at(axis,i)-turned)*direction<0

# Stage each native enemy at the opening floor, then run the ordinary update.
for kind,height in zip(range(79,85),[11,10,14,13,14,10]):
    call('newgame')
    i=index_of(kind)
    place_enemy(i,395,1000)
    locate(395,1000-height-2)
    setv('ground',0);setv('vy',768,2);setv('fy',0)
    hp_before=g('hp')
    step()
    assert r[symbols['_removed']+i] and g('vy',2)>=32768 and g('hp')==hp_before,kind
call('newgame')
i=index_of(79)
place_enemy(i,395,1000);locate(389,998)
step()
assert not r[symbols['_removed']+i] and g('hp')==g('maxhp')-1
print('Verified joystick switch travel and reversal on both axes, six patrol stomps and side-contact damage.')

# These two authored creatures previously oscillated at the right edge.
area(2,1324,936);call('visible')
patrols=[i for i,b in enumerate(entries) if b[0] in range(79,85)
         and (word_at('ox',i),word_at('oy',i)) in [(1352,832),(1288,1000)]]
assert len(patrols)==2
tracks={i:[] for i in patrols}
for _ in range(160):
    call('monsters')
    for i in patrols:tracks[i].append(word_at('ox',i))
for path in tracks.values():
    assert max(path)-path[0]>=24 and max(path)-path[-1]>=16
# Reusing the composed scene must produce exactly the same display.
call('render');call('show')
cached=a.screenshot().tobytes()
setv('scenery_dirty',1);call('render');call('show')
assert a.screenshot().tobytes()==cached
print('Verified sustained return patrols on two authored platforms and cached scene pixels.')

# Compare the actual composed outdoor pixels with the panorama in VBXE memory.
# The forest uses indices 64 through 239. Cave masonry starts at 240.
for z in [0,1,2]:
    bounds=levels[[5,4,0][z]][0]
    x=(bounds[1]-1)*8+68
    y=(bounds[2]-1)*8+76
    area(z,x,y)
    samples=[]
    for dx,dy in [(0,0),(16,0),(0,0),(0,4),(0,-4)]:
        locate(x+dx,y+dy);call('visible');call('render');call('show')
        cx=g('camx',2);cy=g('camy',2)
        samples.append((cx,cy))
        for row in range(120):
            screen=a.vram[row*128:(row+1)*128]
            src=0x18000+row*640+cx//4
            visible=(screen>=64)&(screen<240)
            assert (screen[visible]==a.vram[src:src+128][visible]).all()
    assert samples[1][0]-samples[0][0]==16 and samples[2]==samples[0]
    assert samples[3][1]>samples[0][1]>samples[4][1]
print('Verified quarter-speed horizontal parallax and a fixed horizon in all three outdoor areas.')

# Compare one interior tile of every map chunk with the level editor's map.
sys.path.insert(0,str(Path('nexus').resolve()))
from terrain import rasterize
for index,records in enumerate(json.loads(Path('nexus/levels.json').read_text())):
    expected=rasterize(records,index)
    setv('mapbank',index*32)
    for y in range(13,128,32):
        for x in range(17,256,32):
            setv('mapx',x);setv('mapy',y);call('tile')
            assert a.cpu.a==expected[y*256+x],(index,x,y)
print('Verified tile lookup against the editor across all six maps.')

# The gallery guard must fire left, duck a distant round, then be
# vulnerable to the next trigger press while recovering.
call('newgame')
area(3,475,888)
guard=next(i for i in range(g('count')) if r[symbols['_kind']+i]==88)
step()
setv('clock60',-17*guard-1)
step()
assert r[symbols['_aim']+guard]==31
for _ in range(22):step()
shot=symbols['_shots']
assert r[shot+6] and r[shot+4]>127 and r[shot+5]
step(7,1)
for _ in range(3):step()
assert r[symbols['_localtime']+guard] and r[symbols['_life']+guard]==3
for _ in range(13):step()
step(7,1)
for _ in range(12):step()
assert r[symbols['_life']+guard]==2
print('Verified guard aim, enemy shot, crouch dodge and follow-up hit.')

# Releasing a direction must return to a stable pose. Use live rendered
# pixels to distinguish the breathing and blinking phases from standing.
call('newgame')
def pose_pixels():
    call('visible');call('render');call('show')
    x=(g('px',2)-g('camx',2))*4
    y=(g('py',2)-g('camy',2))*4
    return a.screenshot().crop((x-40,y-80,x+40,y)).tobytes()

for _ in range(10):step(7)
for _ in range(15):step()
standing=pose_pixels()
assert g('vx',2)==0 and g('walkphase')==0
origin=g('px',2)
for _ in range(90):step()
breathing=pose_pixels()
for _ in range(18):step()
assert len({standing,breathing,pose_pixels()})==3
for _ in range(16):step(13)
kneeling=pose_pixels()
step(13)
assert kneeling!=standing and pose_pixels()==kneeling
assert g('crouch')==8 and not g('idle') and g('px',2)==origin
for _ in range(32):step(5)
assert g('px',2)==origin+16 and not g('face')
for _ in range(32):step(9)
assert g('px',2)==origin and g('face')
step(13)
assert g('crouch')==8 and not g('vx',2)
step()
assert not g('crouch') and g('px',2)==origin
print('Verified standing, breathing, blinking, held kneel and bidirectional crawl.')

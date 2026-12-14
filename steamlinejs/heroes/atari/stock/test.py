"""Run the stock XEX with py65. Optional 1 KiB OS font for preview images."""
from pathlib import Path
import struct,sys
from py65.devices.mpu6502 import MPU
from PIL import Image

root=Path(__file__).resolve().parent
labels={p[2].lower():int(p[1],16) for line in (root/'build/stock.lab').read_text().splitlines() if len(p:=line.split())==3}
class RAM(bytearray):
    def __getitem__(self,k):
        if isinstance(k,int):
            assert not 0xd600<=k<0xd800,hex(k)
        return super().__getitem__(k)
    def __setitem__(self,k,v):
        if isinstance(k,int):
            assert not 0xd600<=k<0xd800,hex(k)
        super().__setitem__(k,v)
ram=RAM(65536)
data=(root/'prince-stock.xex').read_bytes()
while data:
    if data[:2]==b'\xff\xff':data=data[2:]
    a,b=struct.unpack_from('<HH',data)
    size=b-a+1
    assert 0<=a<=b<0xbc00
    ram[a:b+1]=data[4:4+size]
    data=data[4+size:]
def word(a):return ram[a]+256*ram[a+1]
def get(k):return ram[labels[k]]
def put(k,v):ram[labels[k]]=v
cpu=MPU(memory=ram,pc=word(0x2e0))
for a in [0xd300,0xd20f,0x2fc,0xd010,0xd01f]:ram[a]=255
def run(stop='main_loop'):
    for tick in range(3000000):
        if tick%3000==0:ram[20]=(ram[20]+1)&255
        cpu.step()
        if cpu.pc==labels[stop]:return
    raise Exception(hex(cpu.pc),stop)
def step(stick=15,fire=False,key=255,select=False):
    ram[0xd300]=stick
    ram[0xd010]=int(not fire)
    ram[0xd01f]=5 if select else 7
    ram[0x2fc]=key
    run()
    ram[0xd300]=15
    ram[0xd010]=1
    ram[0xd01f]=7
    run();run()
def snap(name):
    dl=word(0x230)
    assert dl in [labels['list_a'],labels['list_b']]
    assert ram[dl:dl+4]==bytes([112]*3+[77])
    icons=get('icons')
    modes=[13]*63+([2]*4+[13]*16 if icons else [2]*8)
    end=dl+6+len(modes)
    assert ram[dl+6:end]==bytes(modes)
    assert ram[end]==65 and word(end+1)==dl
    start=word(dl+4)
    assert start==get('page')*256
    hud=ram[start+2560:start+(2720 if icons else 2880)]
    assert all(c & 128 for c in hud[:40]), 'header highlight missing'
    lines=[''.join(chr((c&127)+32) for c in hud[i:i+40]).strip() for i in range(0,320,40)]
    print(name,' / '.join(filter(None,lines)))
    if len(sys.argv)>1:
        font=Path(sys.argv[1]).read_bytes()
        im=Image.new('P',(320,192))
        im.putpalette([7,9,16,184,80,40,255,248,213,22,42,88]+[0]*756)
        for i,v in enumerate(ram[start:start+2560]):
            for x in range(4):
                c=(v>>(6-2*x))&3
                for d in range(4):im.putpixel((i%40*8+x*2+d%2,i//40*2+d//2),c)
        if icons:
            for i,v in enumerate(ram[start+2720:start+3360]):
                for x in range(4):
                    c=(v>>(6-2*x))&3
                    for d in range(4):im.putpixel((i%40*8+x*2+d%2,160+i//40*2+d//2),c)
        for i,v in enumerate(hud):
            for y in range(8):
                for x in range(8):
                    im.putpixel((i%40*8+x,128+i//40*8+y),2 if bool(font[(v&127)*8+y]&(128>>x)) != bool(v&128) else 3)
        im.resize((640,384),0).save(root/'build'/(name+'.png'))
    return ' '.join(lines)
run()
assert 'PRINCE' in snap('title')
step(7);assert get('difficulty')==2
step(11);assert get('difficulty')==1
step(fire=True)
assert 'BARRACKS' in snap('town') and get('icons')
def portrait(i):
    start=get('page')*256+70*40+8*i+2
    return b''.join(ram[a:a+4] for a in range(start,start+480,40))
assert portrait(0)==portrait(1) and len({portrait(i) for i in range(5)})==3
assert portrait(2)!=portrait(3)==portrait(4)
step(7);step(fire=True)
details=snap('build')
assert 'ARCHERY' in details and 'ATK   1 RNG   4' in details
step(fire=True)
assert get('gold')==55
step(fire=True);step(13);step(fire=True)
assert get('army_count')==3
snap('recruited')
assert portrait(2)==ram[labels['fighter3']:labels['fighter3']+48]
step(13)
step(13)
assert 6<=get('selected_plot')<=10
assert 'MILITIA' in snap('army')
step(14);step(14)
step(14);step(fire=True)
assert get('screen_mode')==1
snap('map')
step(fire=True);snap('scout')
step(fire=True)
assert get('screen_mode')==2
assert 'MOVE' in snap('battle')
# The first cell to the right has the white player range pattern.
base=get('page')*256
assert ram[base+7*40+6:base+7*40+10]==ram[labels['ally_hex']+20:labels['ally_hex']+24]
step(select=True);snap('menu')
step(14);step(fire=True)
assert get('battle.game_state')==3
snap('retreat')
step(fire=True);step(select=True)
assert get('screen_mode')==0
print('PASS: stock Atari gameplay smoke test')

def call(name):
    old=cpu.pc
    cpu.stPushWord(old-1)
    cpu.pc=labels[name]
    run()
call('savegame.save')
g=get('gold')
put('gold',0)
put('army_count',0)
call('savegame.load')
assert get('gold')==g and get('army_count')==3
# A full forest encounter with normal damage, turns, victory and reward.
call('new_city')
put('selected_plot',4)
call('purchase')
call('recruit')
put('battle.encounter_seed',3)
call('show_map')
call('map_confirm')
call('map_confirm')
def unit(field,i):return ram[labels['battle.unit_'+field]+i]
for turn in range(40):
    if get('battle.game_state'):break
    targets=[]
    for i in range(get('battle.unit_count')):
        if unit('team',i) and unit('hp',i):
            cpu.a=unit('cell',i)
            call('battle.action_at')
            if cpu.a==2:targets.append((unit('hp',i),unit('cell',i)))
    if targets:
        put('battle.cursor_cell',min(targets)[1])
        call('battle.confirm')
    else:call('battle.skip_hero')
call('render')
snap('result')
assert get('battle.game_state')==1 and get('region_wins')==1 and get('gold')==80
print('PASS: RAM checkpoint, native enemy AI and victory reward')
for loc,title in [(1,'CATACOMBS'),(2,'MONSTER CAVES'),(4,'NECROMANCER RUINS')]:
    call('new_city')
    for i in range(3):ram[labels['region_wins']+i]=3
    put('selected_location',loc)
    call('show_map')
    call('map_confirm')
    call('map_confirm')
    call('render')
    assert get('screen_mode')==2 and title in snap('region'+str(loc))
    assert get('battle.turn_number')==1 and ram[labels['battle.terrain']+10]==1
print('PASS: later regions load in the stock renderer')
# Check the final encounter and ending display separately from the playthrough.
call('new_city')
for i in range(4):ram[labels['region_wins']+i]=3
put('selected_location',4)
call('show_map')
call('map_confirm')
call('map_confirm')
assert get('battle.contract')==12
for i in range(get('battle.hero_count'),get('battle.unit_count')):
    ram[labels['battle.unit_hp']+i]=0
call('battle.check_result')
call('render')
assert 'THE NYMPH IS FREE' in snap('ending')
call('new_city')
call('show_map')
call('map_confirm')
put('popup_choice',2)
call('map_confirm')
assert get('battle.duel') and get('battle.unit_count')==3
put('battle.cursor_cell',1)
call('battle.confirm')
assert get('battle.unit_cell')==1
print('PASS: ending fixture, duel and movement')

# Place a speed-three enemy close enough to overlap our militia's moves.
call('new_city')
put('battle.encounter_seed',3)
call('show_map')
call('map_confirm')
call('map_confirm')
enemy=get('battle.hero_count')
ram[labels['battle.unit_cell']+enemy]=4
ram[labels['battle.unit_type']+enemy]=15
put('battle.cursor_cell',4)
def battle_state():
    return ([get('battle.'+f) for f in ('selected_unit','turn_number','cursor_cell')],
            [unit(f,i) for i in range(get('battle.unit_count'))
             for f in ('cell','hp','team','type','move_left','acted','moved')])
before=battle_state()
call('render')
assert before==battle_state()
blocked={unit('cell',i) for i in range(get('battle.unit_count')) if unit('hp',i)} | {10,31}
expected=set()
front={4}
for _ in range(3):
    front={ram[labels['battle.neighbour_table']+6*c+d] for c in front for d in range(6)}-blocked-expected-{255}
    expected.update(front)
seen=labels['battle.path_seen']
actual={c for c in range(42) if ram[seen+c]}
assert actual==expected,(actual,expected)
def check_hex(c,name):
    start=get('page')*256+40*ram[labels['cy']+c]+ram[labels['cx']+c]
    for y in range(2,10):
        a,b=start+40*y,labels[name]+4*y
        assert ram[a:a+4]==ram[b:b+4],(c,name,y)
check_hex(2,'both_hex')
check_hex(3,'enemy_hex')
put('battle.cursor_cell',0)
call('render')
assert not any(ram[seen:seen+42])
check_hex(2,'ally_hex')
print('PASS: enemy range, overlap, obstacles, preview dismissal and unchanged turn state')

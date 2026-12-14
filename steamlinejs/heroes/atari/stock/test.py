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
ram[0xd301]=255
ram[0xe000:0xe400]=bytes(range(256))*4
data=(root/'prince-stock.xex').read_bytes()
while data:
    if data[:2]==b'\xff\xff':data=data[2:]
    a,b=struct.unpack_from('<HH',data)
    size=b-a+1
    assert 0<=a<=b<0xbc00
    ram[a:b+1]=data[4:4+size]
    data=data[4+size:]
    if a==0x2e2:
        # Run INITAD before the next XEX block reuses the staging area.
        init=MPU(memory=ram,pc=ram[a]+256*ram[a+1])
        init.stPushWord(0x5ff)
        for _ in range(50000):
            init.step()
            if init.pc==0x600:break
        assert init.pc==0x600 and ram[0xd301]==255
        assert ram[0xe000:0xe400]==bytes(range(256))*4
        assert ram[0xd800:0xe000]+ram[0xe400:0xfa00]==(root/'build/poses.bin').read_bytes()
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
    start=get('page')*256
    assert ram[dl:dl+4]==bytes([112]*3+[66])
    assert word(dl+4)==start+2560 and ram[dl+6:dl+8]==bytes([2,77])
    assert word(dl+8)==start and ram[dl+10:dl+73]==bytes([13]*63)
    assert ram[dl+73]==66 and word(dl+74)==start+2640 and ram[dl+76]==2
    icons=get('icons')
    modes=[13]*16 if icons else [2]*4
    end=dl+77+len(modes)
    assert ram[dl+77:end]==bytes(modes)
    assert ram[end]==65 and word(end+1)==dl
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
                for d in range(4):im.putpixel((i%40*8+x*2+d%2,16+i//40*2+d//2),c)
        if icons:
            for i,v in enumerate(ram[start+2720:start+3360]):
                for x in range(4):
                    c=(v>>(6-2*x))&3
                    for d in range(4):im.putpixel((i%40*8+x*2+d%2,160+i//40*2+d//2),c)
        for i,v in enumerate(hud):
            for y in range(8):
                for x in range(8):
                    im.putpixel((i%40*8+x,(0 if i<80 else 128)+i//40*8+y),2 if bool(font[(v&127)*8+y]&(128>>x)) != bool(v&128) else 3)
        im.resize((640,384),0).save(root/'build'/(name+'.png'))
    return ' '.join(lines)
run()
# Title uses bitmaps for every row, including the custom menu font.
dl=word(0x230)
assert dl==labels['opening_list'] and word(dl+4)==0xa200
assert ram[dl+6:dl+73]==bytes([14]*47+[13]*20)
assert ram[dl+73]==77 and word(dl+74)==0xb000
assert ram[dl+76:dl+127]==bytes([13]*51)
assert ram[dl+127]==65 and word(dl+128)==dl
def check_menu(numbers):
    for row,n in enumerate(numbers):
        start=0xb000+52+row*320
        for k in range(5):
            pos=labels['opening.words']+15*n
            line=bytes(ram[labels['opening.font']+i+k] for i in ram[pos:pos+15])
            assert ram[start+40*k:start+40*k+15]==line,(row,k)
check_menu([0,2,4,5,6])
step(7);assert get('difficulty')==2
step(11);assert get('difficulty')==1
step(13);step(fire=True)
check_menu([0,3,4,5,6])
step(11);step(13);step(fire=True)
check_menu([8,9,10,11,12])
step(key=0x1c);step(13);step(fire=True)
check_menu([13,14,15,16,12])
step(fire=True);step(13);step(fire=True)
check_menu([0,2,4,5,7])
assert not get('sfx.enabled')
step(fire=True);step(13)
assert get('opening.choice')==0 and get('sfx.enabled')
step(fire=True)
print('PASS: custom opening display, both help pages, sound and difficulty')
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
assert portrait(2)==ram[0xdb00:0xdb28]+bytes(8)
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
assert ram[base+7*40+9:base+7*40+13]==ram[labels['ally_hex']+28:labels['ally_hex']+32]
# Inspect and switch through three allies via the actual joystick handler.
# Compare the two vertical edges, away from shared bevels and the cursor.
def check_moves(active,inspecting=False):
    assert get('battle.selected_unit')==active
    busy={ram[labels['battle.unit_cell']+i] for i in range(get('battle.unit_count'))}
    for c in set(range(42))-busy-{10,31}:
        cpu.a=c
        call('battle.action_at')
        lit=cpu.a==1 and not inspecting
        start=get('page')*256+40*(ram[labels['cy']+c]+5)+ram[labels['cx']+c]
        assert ram[start:start+4]==bytes([128,0,0,2] if lit else [192,0,0,3]),(active,c,lit)
def call(name):
    old=cpu.pc
    cpu.stPushWord(old-1)
    cpu.pc=labels[name]
    run()
check_moves(0)
step(13);check_moves(0,True)
step(13);check_moves(0,True)
step(fire=True);check_moves(2)
step(14);check_moves(2,True)
step(fire=True);check_moves(1)
step(14);step(fire=True);check_moves(0)
step(7);step(7)
assert 'COST 2' in snap('move_cost') and get('battle.test_cost')==2
step(11);step(11)
print('PASS: joystick ally switching, old ranges cleared, move cost')
step(select=True);snap('menu')
step(14);step(fire=True)
assert get('battle.game_state')==3
snap('retreat')
step(fire=True);step(select=True)
assert get('screen_mode')==0
print('PASS: stock Atari gameplay smoke test')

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
    # Shared bevels take the neighboring range color at the seam.
    for y in range(2,8):
        a,b=start+40*y,labels[name]+4*(y+2)
        assert ram[a:a+4]==ram[b:b+4],(c,name,y)
check_hex(2,'both_hex')
check_hex(3,'enemy_hex')
put('battle.cursor_cell',0)
call('render')
assert not any(ram[seen:seen+42])
check_hex(2,'ally_hex')
print('PASS: enemy range, overlap, obstacles, preview dismissal and unchanged turn state')

# The six sides meet at the same vertices for every movement highlight.
for tile in ('ally_hex','enemy_hex','both_hex'):
    ptr=labels[tile]
    rows=[]
    for y in range(14):
        line=ram[ptr+4*y:ptr+4*y+4]
        rows.append([x for x in range(16) if line[x//4] & (192>>(2*(x%4)))])
    assert rows==rows[::-1]
    assert rows[:3]==[[6,7,8,9],[4,5,10,11],[2,3,12,13]]
    assert rows[4:10]==[[0,15]]*6
# A full idle cycle must not change any neighboring row, stripe or feet.
base=get('page')*256
old=ram[base:base+2560]
put('battle.breathe.pulse',31)
call('battle.breathe')
changed={i for i in range(2560) if old[i]!=ram[base+i]}
assert changed and all(3<=i//40<=7 and 5<=i%40<9 for i in changed)
put('battle.breathe.pulse',63)
call('battle.breathe')
assert ram[base:base+2560]==old
print('PASS: hollow hex geometry and isolated idle animation')

# An attack marker must survive idle frames and cursor overlap. The other
# ally will be positioned too far away to attack the same enemy.
ram[labels['battle.unit_cell']+enemy]=1
put('battle.cursor_cell',1)
call('render')
assert get('fight.targets')==0 and ram[labels['fight.targets']+enemy]==1
assert 'FIRE TO ATTACK' in snap('target')
addr=get('page')*256+40*2+9
assert ram[addr:addr+4]==bytes([170,85,85,170])
target_pixels=lambda: b''.join(ram[p:p+4] for p in range(addr,addr+400,40))
marker=target_pixels()
put('battle.breathe.pulse',enemy-1)
call('battle.breathe')
assert marker==target_pixels()
put('battle.cursor_cell',7)
call('render')
assert not any(ram[labels['fight.targets']:labels['fight.targets']+12])
# A one-step move from cell 7 would still reach 1, so use a distant cell.
ram[labels['battle.unit_cell']+1]=14
put('battle.cursor_cell',14)
call('battle.confirm')
call('render')
assert get('battle.selected_unit')==1 and not ram[labels['fight.targets']+enemy]
print('PASS: attack marker, idle stability and target removal')

# Inspect every built lot with the selection frame on the gate.
call('new_city')
put('selected_plot',5)
houses=set()
for level in (1,2,3):
    for k in range(5):ram[labels['building_levels']+k]=level
    call('render')
    for k in range(5):
        x,y=ram[labels['px']+k],ram[labels['py']+k]
        start=get('page')*256+40*y+x
        tile=b''.join(ram[a:a+7] for a in range(start,start+40*24,40))
        ref=labels['house'+str(k*3+level-1)]
        assert tile==ram[ref:ref+168],(k,level)
        houses.add(tile)
assert len(houses)==15
print('PASS: all 15 town sprites match their building and level')

# Compare every pose fetched by the real 6502 against the assembled bank.
# The transfer must preserve X, the OS setting and the destination pointer.
bank=(root/'build/poses.bin').read_bytes()
frames=set()
for kind in range(30):
    for phase in range(6):
        dst=word(labels['dst'])
        cpu.x,cpu.y,cpu.a=11,kind,phase
        call('costume')
        base=word(labels['src'])
        start=256*kind+40*phase
        pixels=bytes(ram[base:base+40])
        assert pixels==bank[start:start+40],(kind,phase)
        assert word(labels['dst'])==dst and cpu.x==11
        assert ram[0xd301]==255 and ram[0xd40e]==64
        frames.add(pixels)
assert len(frames)==180
print('PASS: all 180 poses, ROM switching and character generator mirror')

# Trace calls into the pose renderer for actual moves and attacks. Use
# fixtures so no combat stats, turn counters or AI choices are modified.
call('new_city')
call('show_map')
call('map_confirm')
call('map_confirm')
enemy=get('battle.hero_count')
def animation(name,kind,actor,target,capture=None,destination=1):
    ram[labels['battle.unit_type']+actor]=kind
    put('battle.attacker_unit',actor)
    put('battle.defender_unit',target)
    put('battle.animation_unit',actor)
    put('battle.animation_from',unit('cell',actor))
    put('battle.animation_to',destination)
    put('battle.action_move_cost',1)
    before=battle_state()
    stop=cpu.pc
    cpu.stPushWord(stop-1)
    cpu.pc=labels['battle.animate_'+name]
    poses=[]
    shots=0
    for tick in range(1500000):
        if tick%3000==0:ram[20]=(ram[20]+1)&255
        if capture is not None and cpu.pc==labels['wait_frame']:
            start=get('page')*256
            capture.append(bytes(ram[start:start+2560]))
        if cpu.pc==labels['costume'] and cpu.y==kind:
            poses.append(cpu.a)
        if cpu.pc==labels['battle.projectile'] and 5<=get('battle.attack_frame')<=7:
            shots+=1
        cpu.step()
        if cpu.pc==stop:break
    assert cpu.pc==stop and before==battle_state()
    return poses,shots

assert animation('move',8,0,enemy)==([0,1,2,3],0)
for kind in (2,3):
    seq,shots=animation('attack',kind,0,enemy)
    assert seq==[4,4,4,5,5,5,5,4] and shots==3*(kind==3)

# Exercise all enemy actors on the same board. The warlock's target
# is the raised skeleton, while other enemies aim at the first ally.
put('battle.unit_count',enemy+1)
put('battle.enemy_busy',1)
ram[labels['battle.unit_type']]=0
ram[labels['battle.unit_hp']+1]=0
pictures=[]
for kind in range(15,30):
    captured=[]
    ranged=kind==22 or ram[labels['battle.type_shoot_range']+kind]>0
    destination=2 if ranged else 1
    ram[labels['battle.unit_cell']+enemy]=destination+1
    ram[labels['battle.unit_hp']]=0 if kind==22 else 3
    ram[labels['battle.unit_hp']+enemy]=ram[labels['battle.type_hp']+kind]-(kind==25)
    assert animation('move',kind,enemy,0,captured,destination)==([0,1,2,3],0)
    ram[labels['battle.unit_cell']+enemy]=destination
    ram[labels['battle.unit_hp']]=3
    if kind==22:
        ram[labels['battle.unit_type']]=18
        ram[labels['battle.unit_team']]=1
    seq,shots=animation('attack',kind,enemy,0,captured)
    assert seq==[4,4,4,5,5,5,5,4] and shots==3*ranged,(kind,seq,shots)
    assert len(captured)==12 and len(set(captured[:4]))==4,(kind,len(captured))
    pictures.extend(captured)
    ram[labels['battle.unit_type']]=0
    ram[labels['battle.unit_team']]=0
(root/'build/enemy-frames.bin').write_bytes(b''.join(pictures))
print('PASS: movement and eight attack frames for all 15 enemies')

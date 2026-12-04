"""Compare the stock 6502 stamina state against Alpine Ascent's Lua player update."""
from pathlib import Path
import math
import re
import sys

from lupa import LuaRuntime

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root.parent/'celeste/tools'))
from emu import Atari
cart = (root.parents[1]/'allgames/[Platform]/Alpine Ascent.p8').read_bytes().decode('latin1')
labels = {n:int(v,16) for _,v,n in map(str.split,(root/'build/labels').read_text().splitlines())}
a = Atari(root/'alpine-ascent-standard.xex')
a.boot()
a.run_frames(10)
a.run_frames(80,lambda frame:dict(trig=frame<16))
ram = a.mem.ram

def get(name,size=1,signed=False):
    i=labels['._'+name]
    return int.from_bytes(ram[i:i+size],'little',signed=signed)

def put(name,value,size=1):
    i=labels['._'+name]
    ram[i:i+size]=(value%(1<<(8*size))).to_bytes(size,'little')

# Translate the cart's compound assignments, button glyphs and single-line
# conditionals to Lua. Round decimal literals to PICO-8's fixed-point format.
def standard_lua(src):
    result=[]
    for line in src.split('\n'):
        line=line.split('--')[0].strip()
        if not line: continue
        for glyph,button in [(0x97,16),(0x8e,32),(0x8b,4),(0x91,8),(0x94,1),(0x83,2)]:
            line=line.replace(chr(glyph),str(button))
        if line.startswith('if') and 'then' not in line and '(' in line:
            pos=line.index('(')
            depth=1
            for end in range(pos+1,len(line)):
                depth+=(line[end]=='(')-(line[end]==')')
                if not depth: break
            line=line[:end+1]+' then '+line[end+1:]+' end'
        line=re.sub(r'([\w.]+)\s*([+*\-/])=',r'\1=\1\2',line)
        line=re.sub(r'(?<![\w.])\d*\.\d+',lambda m:str(round(float(m[0])*65536)/65536),line)
        result.append(line)
    return '\n'.join(result)

def section(a,b):
    return cart[cart.index(a):cart.index(b,cart.index(a))]
lua=LuaRuntime()
g=lua.globals()
g.mget=lambda x,y: ram[labels['._tiles']+math.floor(y)*128+math.floor(x)] if 0<=x<128 and 0<=y<64 else 0
g.fget=lambda t,b: bool(ram[labels['._flags']+t] & (1<<b))
lua.execute('flr=math.floor; function mid(a,b,c) return math.max(a,math.min(b,c)) end; '
            'function sfx() end; function animate() end; g={}; winflag={collected=false}; '
            'solid=0; climbable=1; magma=2; ice=3; bumper=6; obsidian=7')
lua.execute(standard_lua(section('function player_setup()', 'function draw_player()')
                         +section('function update_player()', '--score')+'\nend\n'
                         +section('function floor_collide()', '--point to box')
                         +section('function increment_stam(', 'function set_alt()')
                         +section('function coin_collect(', 'function reset_stam_coins')))
lua.execute('function intersects_box_box() return true end')
g.g.grav=round(.2*65536)/65536
g.player_setup()
p=g.p
assert (get('stamina',2),get('capacity'),get('reserves'))==(p.stam,p.maxstam,p.stamcoin)==(56,56,0)

def state():
    return (get('stamina',2,True),get('target',2,True)*65536+get('target_fraction',2),
            get('capacity'),get('reserves'),bool(get('never_fell')))

def scenario(name,x,y,mask,ticks,stamina=56,reserves=0,refill_at=-1):
    g.player_setup()
    p=g.p
    p.stam=p.stamtarget=stamina
    p.stamcoin=reserves
    for key,val,size in [('stamina',stamina,2),('target',stamina,2),('target_fraction',0,2),
                         ('reserves',reserves,1),('capacity',56,1),('never_fell',1,1),
                         ('held',0,1),('down_ticks',0,1),('air',0,1),('ground',1,1),
                         ('ice_time',0,1),('climbing',0,1),('face',0,1)]:
        put(key,val,size)
    for tick in range(ticks):
        # Reset geometry each tick to isolate consumption on one surface,
        # including after a long climb. Stamina and jump state persist.
        p.x,p.y,p.dx,p.dy=x,y,0,0
        for key,val,size in [('x',x,2),('y',y,2),('dx',0,2),('dy',0,2),('xf',0,1),('yf',0,1)]:
            put(key,val,size)
        pressed=32 if tick==refill_at else 0
        g.btn=lambda bit:bool(mask & bit)
        g.btnp=lambda bit:bool(pressed & bit)
        g.update_player()
        put('buttons',mask)
        a.cpu.a=pressed
        a.call(labels['._player'])
        assert state()==(p.stam,int(p.stamtarget*65536),p.maxstam,p.stamcoin,p.never_fell),(name,tick,state(),p.stam,p.stamtarget)
    return state()[0]

assert scenario('ground jump',80,480,16,7)==42
assert scenario('low-stamina jump',80,480,16,7,4)==-10
assert scenario('landing',80,496,0,40,-10)==56
# Stand immediately left of a column of climbable tiles with open air below.
tiles=(root/'build/tiles.bin').read_bytes()
flags=(root/'build/flags.bin').read_bytes()
def wall(bits):
    for y in range(3,61):
        for x in range(1,112):
            i=y*128+x
            if all(flags[tiles[i+j]]==bits for j in (-128,0,128)) and not any(flags[tiles[i+j]]&1 for j in (-129,-1,127)):
                return x*8-8,y*8
    raise AssertionError(bits)
plain=wall(3)
hot=wall(7)
assert scenario('resting grip',*plain,0,30)==56
assert scenario('climbing',*plain,1,100)==45
assert scenario('descending',*plain,2,100)==45
assert scenario('resting on magma',*hot,0,100)==45
assert scenario('climbing magma',*hot,1,100)==35
assert scenario('use reserve',*hot,1,80,20,1,30)>20

# Each collectible is reached through the normal Atari update; the reference
# runs the cartridge collection functions with the same player state.
g.player_setup()
p=g.p
put('capacity',56);put('reserves',0)
for i in range(18):
    for axis in ('x','y'):
        addr=labels['._coin_'+axis]+2*i
        put(axis,int.from_bytes(ram[addr:addr+2],'little'),2)
    put('buttons',0);a.cpu.a=0;a.call(labels['._update'])
    item=lua.table(x=get('x',2),y=get('y',2),collected=False)
    (g.coin_collect if i<6 else g.stam_collect)(item)
    assert get('capacity')==p.maxstam and get('reserves')==p.stamcoin
assert p.maxstam==140 and p.stamcoin==3
print('Opening state, jumps, exhaustion, landing, both wall types, reserve use and all 18 pickups match cartridge stamina.')

for capacity in range(56,141,14):
    put('meter_capacity',capacity)
    for current in (0,1,13,42,55,56,capacity-1,capacity):
        put('meter_fill',current)
        put('meter_hot',0)
        a.call(labels['._make_meter'])
        for x in range(128):
            glyph=ram[labels['._hud']+x//4]
            row=ram[0x9400+glyph*8+3]
            pixel=(row>>(6-2*(x%4)))&3
            divider=x==127 or (x<=112 and x%14==0)
            expected=2 if divider else 1 if x<=current else 3 if x>capacity else 0
            assert pixel==expected,(capacity,current,x,pixel,expected)
print('Stamina meter pixels verified at every capacity.')

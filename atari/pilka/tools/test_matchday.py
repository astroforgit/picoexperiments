"""Check actual 6502 table formatting and VBXE text block sources."""
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools/reference'))
from atari_emu import Atari, load_labels

a = Atari(ROOT / 'pilka.xex')
a.boot()
lab = load_labels(ROOT / 'gen/league.asm.lab')
rr = load_labels(ROOT / 'gen/render.asm.lab')
mem = a.mem
for _ in range(2_000_000):
    if a.cpu.pc == 0x975b:
        break
    a.cpu.step()
else:
    raise AssertionError('boot')
mem[0xd65f] = 0xf1
mem[0xd65d] = 0x9e
def put(name, value):
    mem[lab[name]] = value & 255

# Extremes for a 14-match season with the engine's 99-goal cap.
for scored, conceded in [(0,0),(7,12),(30,1),(255,256),(100,478),(1386,0),(0,1386)]:
    a.call(lab['CLEAR_SCREEN'])
    put('ROW', 6)
    put('TEAM_INDEX', 0)
    for field, value in [('GF',scored),('GD',scored-conceded)]:
        put(field+'_LO',value)
        put(field+'_HI',value>>8)
    a.call(lab['TOTALS'])
    glyphs = [mem[0x7800+6*40+i] for i in range(23,36)]
    result = ''.join(' ' if c==253 else '-' if c==255 else str(c-243) for c in glyphs)
    assert result == f'{scored:4}{conceded:4}{scored-conceded:5}', result

mem[0xd65f] = 0xfd
chars = '.ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 :-'
def source(index):
    mid = mem[rr['MENU_MID']+index]
    bits = mem[rr['MENU_BITS']+index]
    return (bits>>2)<<16 | mid<<8 | (bits&3)<<6
lookup = {source(i):chars[i%40] for i in range(80)}
def read_list(address, n):
    return ''.join(lookup[int.from_bytes(a.vram[p:p+3].tobytes(),'little')]
                   for p in range(address,address+21*n,21))
put('LEAGUE_MATCH',1)
put('HOME_TEAM',6)
put('AWAY_TEAM',0)
mem[0x10e], mem[0x10f] = 2,1
mem[0xe7f6], mem[0xe7f5] = 37,24
mem[0x19b], mem[0x19c] = 4,2
for state, message in [(100,''),(0,'KICK OFF'),(16,'THROW IN'),(4,'CORNER'),
                       (1,'GOAL KICK'),(29,'HALF TIME'),(30,'FULL TIME'),(0,'GOAL')]:
    mem[0x974d] = state
    mem[0x11d] = int(message=='GOAL')
    put('GOAL_BANNER',90)
    put('GOAL_CREDIT',6)
    put('GOAL_SIDE',0)
    a.call(lab['BLIT_WAIT'])
    put('RIBBON_PENDING',0)
    a.call(lab['HUD'])
    assert read_list(0x7b200+5*21,28)=='APPLE II 02-01ATARI FC 37:24'
    if message in ('HALF TIME','FULL TIME','GOAL'):
        assert read_list(0x7b800+4*21,9).strip()==message
        if message=='GOAL':
            assert read_list(0x7b800+13*21,23).strip()=='STEVE JOBS'
        else:
            assert read_list(0x7b800+36*21,11)=='04CORNERS02'
    elif message:
        assert read_list(0x7b200+35*21,12).strip()==message
    else:
        assert not mem[lab['HUD_LAST']]
print('PASS: 16-bit standings, ribbon, restart labels, scorer, half/full-time cards')

# The old score and facts routines must no longer write into the pitch.
a.call(lab['BLIT_WAIT'])
mem[0xd65f] = 0xfc
mem[0xd65d] = 0
old_pitch = a.vram[0x7c000:0x7c800].tobytes()
old_colours = bytes(mem.ram[0xd800:0xdc00])
mem[0xba2c],mem[0xba2d],mem[0xba2e],mem[0xba2f] = 56,44,0,0
a.call(0xe6ee)
a.call(0xe650)
assert mem[0xe565] == 2 and (mem[0xbb09],mem[0xbb0a]) == (56,44)
a.call(0xe75d)
assert mem[0xe565] == 0
assert a.vram[0x7c000:0x7c800].tobytes() == old_pitch
assert bytes(mem.ram[0xd800:0xdc00]) == old_colours
mem[0xd65f] = 0xfd
mem[0xd65d] = 0x9e
for state,card,timer,elapsed,message,colour in [
        (6,0,0,0,'FOUL',0),(6,0,0,45,'FREE KICK',0),
        (9,1,1,80,'YELLOW CARD',0xc4),(9,2,1,80,'RED CARD',0xc5),
        (9,3,21,80,'2ND YELLOW',0xc4),(9,3,22,80,'RED CARD',0xc5),
        (14,0,0,46,'PENALTY',0),(31,0,0,0,'PENALTY',0),
        (27,0,0,0,'EXTRA TIME',0),(28,0,0,0,'EXTRA TIME',0)]:
    mem[0x974d],mem[0x9754],mem[0x10a],mem[0x110]=state,card,timer,elapsed
    put('RIBBON_PENDING',0)
    a.call(lab['HUD'])
    assert read_list(0x7b200+35*21,12).strip()==message, message
    assert mem[lab['MARKER']+12]==(4 if colour else 7)
    assert mem[lab['MARKER']+16]==colour
    assert mem[lab['MARKER']+15]==(0 if colour else 255)
for back,state in enumerate((25,26)):
    mem[0xd65d] = 0x9e
    put('RIBBON_PENDING',0)
    put('BACK',back)
    mem[0xe565]=2
    mem[0x974d]=state
    a.call(lab['HUD'])
    a.call(lab['BLIT_WAIT'])
    assert mem[lab['STATS_SHOWN']]==state and a.memb==0x87
    assert read_list(0x1fe00,22).strip()=='FIRE TO CONTINUE'
    frame=a.vram[back*65536:back*65536+64000].reshape(200,320)
    assert (frame[33,44:276]==0xc4).all()
    for i in range(8):
        y=52+i*12
        assert (frame[y:y+8,90:228]==0xc1).any(), i
print('PASS: original writers disabled, referee notices, marker resets and both match facts buffers')

# Feed real decisions from the engine's booking and dismissal routines
# through the same HUD. Avoid simulating a foul by manipulating player AI.
a.call(lab['BLIT_WAIT'])
mem[0xd65d]=0
mem[0x20]=0
mem[0xe282]=1
mem[0x19f]=mem[0x1a1]=mem[0x1a3]=0
mem[0x758+3]=mem[0x758+4]=0
for routine,slot,flag,caption in [(0x57fd,3,1,'YELLOW CARD'),
                                  (0x57fd,3,3,'2ND YELLOW'),
                                  (0x584d,4,2,'RED CARD')]:
    mem[0xd65d]=0
    mem[0x20]=0
    a.cpu.x=slot
    a.call(routine)
    assert mem[0x9754]==flag and mem[0x12b]==slot
    mem[0xd65d]=0x9e
    mem[0x974d]=13
    put('RIBBON_PENDING',0)
    a.call(lab['HUD'])
    assert read_list(0x7b200+35*21,12).strip()==caption
assert mem[0x1a3]==2 and mem[0x1a1]==0
print('PASS: engine booking, second caution and straight red all reach the correct captions')

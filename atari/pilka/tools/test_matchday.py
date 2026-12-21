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

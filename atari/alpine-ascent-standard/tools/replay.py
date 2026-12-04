"""Build a test-only XEX that feeds the summit replay into the joystick input routine."""
from pathlib import Path
from struct import pack
from subprocess import run
from shutil import which

root=Path(__file__).resolve().parents[1]
build=root/'build'
labels={n:int(a,16) for _,a,n in map(str.split,(build/'labels').read_text().splitlines())}
start=0x1000
(build/'replay-input.inc').write_text('read_input=$%04x\nbuttons=$%04x' % (labels['.read_input'],labels['._buttons']))
toolbin=root.parent/'alpine-ascent/build/toolchain/bin'
run([which('ca65') or toolbin/'ca65','tools/replay.s','-o','build/replay.o'],check=True)
(build/'replay.cfg').write_text('MEMORY { RAM: start=$1000,size=$1000,file=%O; } SEGMENTS { CODE: load=RAM,type=ro; }')
run([which('ld65') or toolbin/'ld65','-C','build/replay.cfg','-o','build/replay.bin','build/replay.o'],check=True)
blob=(build/'replay.bin').read_bytes()
original=(root/'alpine-ascent-standard.xex').read_bytes()
program=(build/'program.bin').read_bytes()
operand=program.index(b'\x4c'+pack('<H',labels['.read_input']),labels['._next_tick']-0x2000)+0x2001
def segment(addr,data):
    return pack('<HH',addr,addr+len(data)-1)+data
(build/'summit-replay.xex').write_bytes(original[:-6]+segment(start,blob)+segment(operand,pack('<H',start))+original[-6:])

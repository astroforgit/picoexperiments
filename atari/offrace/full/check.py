from pathlib import Path
import sys
sys.path.insert(0,'../../slick/tools')
sys.path.append('tools')
from atari_emu import Atari, load_labels
xe='xe' in sys.argv
xl=xe or 'xl' in sys.argv
if xe:
    sys.path.insert(0,'standard')
    from xe_machine import XE
base=Path('standard' if xl else '.')
a=XE(base/'offrace-xe.xex') if xe else Atari(base/('offrace-xl.xex' if xl else 'offrace.xex'))
def boot_game(machine):
    if not xl:
        machine.boot()
        return
    # Drive the actual title input during the synchronous XEX INIT call.
    intro=load_labels(base/('build/xe.lab' if xe else 'build/game.lab'))['INTRO']
    call=machine.call
    def load_segment(addr):
        machine.set_input(trig=addr==intro)
        call(addr)
    machine.call=load_segment
    try:
        machine.boot()
    finally:
        machine.call=call
        machine.set_input()
boot_game(a)
r=a.mem.ram
L=load_labels(base/('build/xe.lab' if xe else 'build/game.lab'))
def v(x):return r[L[x.upper()]]
def show():
    print('Page',v('page'),'choice',v('choice'),'state',v('state'),'frame',a.frame,'pc',hex(a.cpu.pc),flush=True)
    for i in range(18):
        j=L['SCREEN']+40*i
        row=r[j:j+40]
        print('>' if row[0]&128 else ' ',''.join(chr(32+(x&127)) for x in row).rstrip())
def run(n,stick=15,fire=0):
    a.set_input(stick=stick,trig=fire)
    a.run_frames(n)
def press(seq):
    for k in seq:
        run(4,{'u':14,'d':13,'l':11,'r':7,'f':15}[k],k=='f')
        run(5)
def check(page,choice=0):
    assert (v('page'),v('choice'))==(page,choice),(page,choice,v('page'),v('choice'))
    assert v('lastpad')==15
    print('Menu',page,choice,'cash',v('cash'),'time',v('mins'),v('secs'),'SP',a.cpu.sp,flush=True)
def poke(name,value):r[L[name.upper()]]=value
run(15)
check(0)
press('rddr')
assert v('course')==1 and v('truck')==1
press('dff')
check(2)
press('f')
assert v('cash')==120
press('l')
assert v('cash')==150
press('df')
assert v('cash')==115
press('uufdf')
check(3)
press('ffl')
assert v('cargo')==5 and v('cash')==110
press('uuuuuf')
check(3,8)
press('dddddu')
check(3,12)
press('fddf')
assert v('state')==1 and v('fuel')==85
run(56,fire=1)
assert v('speed')>20
press('d')
check(4)
poke('damage',5)
press('f')
assert v('damage')==0 and v('items')==0 and v('spent')==10
press('uuuf')
check(8)
press('f')
check(4)
press('uuf')
run(6)
assert v('speed')==0
# Cross a checkpoint via the actual 6502 movement routine.
poke('speed',44)
r[L['DIST']:L['DIST']+3]=(65528 if xl else 32760).to_bytes(3,'little')
run(12,fire=1)
run(6)
if xl:
    assert v('pitwindow') and v('speed')>0 and v('fuel')==85
    press('d')
    check(4,9)
    press('uuu')
check(4,6 if xl else 0)
assert v('free')==1
poke('fuel',7)
press('f' if xl else 'ddddddf')
assert v('fuel')==85
check(4,9 if xl else 6)
press('f' if xl else 'dddf')
run(6)
poke('speed',49)
poke('mins',1)
r[L['DIST']:L['DIST']+3]=(262137 if xl else 131065).to_bytes(3,'little')
run(12,fire=1)
run(6)
check(6)
assert v('initials')==1
press('rfff')
assert not v('initials')
press('dfuf')
check(5)
show()
assert r[L['NAMES1']+5]==34
press('f')
check(0)
print('PASS',flush=True)

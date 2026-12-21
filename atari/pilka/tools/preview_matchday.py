"""Capture published VBXE frames using deterministic presentation fixtures."""
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools/reference'))
from atari_emu import Atari,load_labels
build,out=map(Path,sys.argv[1:3])
out.mkdir(exist_ok=True,parents=True)
lab=build.parent if build.name=='before.xex' else ROOT/'gen'
r,l=[load_labels(lab/(k+'.asm.lab')) for k in ('runtime','league')]
a=Atari(build,vbxe_page=int(sys.argv[3],16) if len(sys.argv)>3 else 0xd6)
a.boot()
m=a.mem.ram
for _ in range(2000000):
    if a.cpu.pc==0x975b:break
    a.cpu.step()
else: raise AssertionError('boot')
a.next_frame=a.cpu.processorCycles+a.frame_cycles
def press():
    a.set_input(trig=True);a.run_frames(8);a.set_input();a.run_frames(9)
def shot(name):
    a.screenshot(out/(name+'.png'),scale=2)
def setv(name,value,i=0): a.vram[0x74000+l[name]+i]=value
def get(name,i=0):return int(a.vram[0x74000+l[name]+i])
def page(num,name):
    assert a.mems==0xf1
    setv('MENU_PAGE',num)
    a.cpu.pc=l['SHOW_PAGE']
    a.run_frames(14)
    shot(name)
a.run_frames(24);press();press()
assert get('MENU_PAGE')==8
# A full round of test results with both a draw and an away victory.
for i,(h,v) in enumerate([(3,1),(1,1),(0,2),(2,1)]):
    setv('RESULT_HOME',h,i);setv('RESULT_AWAY',v,i)
    for club,g,c in [(get('FIXTURE_HOME',i),h,v),(get('FIXTURE_AWAY',i),v,h)]:
        setv('GF_LO',g,club);setv('GD_LO',(g-c)&255,club);setv('GD_HI',255 if c>g else 0,club)
        setv('POINTS',3 if g>c else int(g==c),club)
        setv('WINS' if g>c else 'DRAWS' if g==c else 'LOSSES',1,club)
setv('SEASON_ROUND',1)
page(5,'results');page(2,'table');page(8,'hub')
press()
for _ in range(100):
    a.run_frames(2)
    if not m[r['MENU_MODE']]:break
assert m[r['LEAGUE_MATCH']]==1 and not m[r['MENU_MODE']]
for f in range(500):
    a.set_input(trig=f%80<3)
    a.run_frames(1)
    if f>105 and m[0x974d]==0 and f>=190: break
shot('kickoff')
for n,minute,state in [('play',37,100),('goal',38,0),('half',45,29),('full',90,30)]:
    m[0x10e:0x110]=bytes([2,1])
    m[0xe7f6]=minute;m[0xe7f5]=24 if state==100 else 0
    m[0x974c]=101 if state!=100 else 100;m[0x974d]=state
    m[0x11d]=int(n=='goal')
    m[0x19b:0x19d]=bytes([4,2])
    if n=='goal' and 'GOAL_CREDIT' in r:
        m[r['GOAL_BANNER']]=90;m[r['GOAL_CREDIT']]=6;m[r['GOAL_SIDE']]=0
    m[0x114]=125;m[0x115]=0
    a.run_frames(8);shot(n)
print('captured',out)

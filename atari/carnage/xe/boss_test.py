"""Reproduce the room 1I exploit, then play through it with a joystick.
Run against the real segmented image or pass --disk for the ATR loader."""
from pathlib import Path
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
until('MENULOOP')
# Enter via the first sector slot to exercise the loader and normal start state.
r[labels['SECTORS']]=8
bus.fire=0
until('INPUT')
assert val('WARDEN') and val('ROOM')==8 and val('PY')==154
assert val('GUN')==0 and val('POWER')==0 and val('LIFE')==200
# A full cannon fight previously took 1,208 logic ticks with no movement.
for i in range(1250):
 r[labels['TICK']]=i&255
 r[labels['PREV']]=1
 for name in ['CONTROLS','BULLETS','ENEMIES']:call(name)
assert val('LIFE')==200 and (val('LIVES'),val('HP'))<(3,10)
print('PASS: stationary Fire leaves 200 HP. Remaining lives/health',
      val('LIVES'),val('HP'),flush=True)
cpu.pc=labels['NEWGAME']
until('INPUT')
assert val('HP')==10 and val('LIVES')==3
phases=set()
alerts=set()
locked=None
explosions=0
for i in range(2200):
 x=val('PX')
 target=val('WCORE')
 phases.add(val('WPHASE'))
 alerts.add(val('WLABEL'))
 if val('WLABEL')==8 and val('WCLOCK')<40:
  if locked is None:locked=val('WLASER')
  assert val('WLASER')==locked
 else:locked=None
 if val('WLABEL') and val('WCLOCK')<39 and abs(target-val('WLASER'))<14:
  target=val('WLASER')+(-17 if val('WLASER')>80 else 17)
 bus.joy=7 if target>x else 11 if target<x else 15
 until('INPUT')
 if val('WCOLLAPSE'):explosions+=1
 if not val('LEFT') and not val('WCOLLAPSE'):break
 if val('PHASE'):raise AssertionError('game over')
assert val('LIVES') and not val('LIFE') and not val('WARDEN')
assert phases=={0,1,2,3} and alerts=={0,8,16} and explosions>10
assert r[0xd01d]==0 and r[0xd207]==0 and r[0x22f]==0x22
assert val('BOMBS')==3 and val('GUN')==0 and val('POWER')==0
print('PASS: four phases, lock, surge and collapse, cannon only.',
      i+1,'frames, remaining lives/health',val('LIVES'),val('HP'),flush=True)
bus.fire=1
for i in range(230):
 bus.joy=7 if val('PX')<76 else 11 if val('PX')>80 else 14
 until('INPUT')
 if val('ROOM')==9:break
assert val('ROOM')==9 and val('SECTOR')==1 and not val('WARDEN')
assert val('HP')==10 and val('BOMBS')==3 and r[0x22f]==0x22
if disk:assert [n for n in bus.reads if n>=533]==[549,550,551,552]
print('PASS: room 2A loads, ordinary controls and graphics restored')

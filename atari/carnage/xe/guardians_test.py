"""Stationary and active play against every XE guardian. Run from xe.
Pass --disk for the ATR, and optionally a sector number for a single fight.
Use boss_test.py for an additional real-time rendering test in 1I.
"""
from pathlib import Path
import sys
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
until('MENULOOP')
rooms={1:8,2:22,3:36,4:51,5:60,6:75,7:81,8:93}
def start(s):
 bus.joy=15
 bus.fire=0
 r[labels['SECTOR']]=s-1
 r[labels['SECTORS']+s-1]=rooms[s]
 r[labels['TICK']]=0
 cpu.pc=labels['NEWGAME']
 until('INPUT')
 assert val('WARDEN') and val('WTYPE')==s and val('BOSSIDX')==0
 assert val('AIM')==0 and val('PX')==78 and val('LIFE')==val('BOSSMAX')

def steer(s):
 x=val('PX')
 if val('WARDEN'):
  target=val('WCORE')
  if val('WLABEL') and val('WCLOCK')<39:
   laser=val('WLASER')
   if s==8 and abs(target-(160-laser))<abs(target-laser):laser=160-laser
   if abs(target-laser)<14:target=laser+(-17 if laser>80 else 17)
 else:
  enemies=[r[labels['EX']+k] for k in range(val('SLOTS')) if r[labels['LIFE']+k]]
  target=min(enemies,key=lambda a:abs(a-x),default=x)
 return 7 if target>x else 11 if target<x else 15

def playtick():
 # Execute the normal joystick and game logic, skipping the video wait.
 cpu.pc=labels['PLAY']
 until('REPAINT')

def test(s):
 start(s)
 hp=val('LIFE')
 for i in range(1600):
  if val('LIVES')==1 and val('HP')==1:break
  playtick()
  assert val('WARDEN') and val('LIFE')==hp,(s,i,val('LIFE'))
 assert val('LIVES')<3 or val('HP')<10
 print('Stationary:',s,i+1,'ticks, boss still at',hp,flush=True)
 start(s)
 stages=set()
 attacks=set()
 collapse=False
 for i in range(3200):
  bus.joy=steer(s)
  playtick()
  if val('WARDEN'):
   stages.add(val('WPHASE'))
   attacks.add(val('WLABEL'))
   assert val('EY')<=94 and 16<=val('WCORE')<=144
   if s==8 and val('WLABEL')==16:assert val('WMIRROR')==160-val('WLASER')
  if not i%100 or (val('WCOLLAPSE') and not collapse):
   for name in ['DRAW','STATUS','SWAP']:call(name)
  if val('WCOLLAPSE'):collapse=True
  if not val('LEFT') and not val('WCOLLAPSE'):break
  assert val('LIVES') and not val('PHASE'),(s,i)
 assert stages=={0,1,2,3} and attacks=={0,8,16} and collapse,(s,stages,attacks,collapse)
 assert not val('LEFT') and not val('WARDEN') and not val('SLOTS'),(s,val('LEFT'))
 assert val('BOMBS')==3 and val('GUN')==0
 assert not r[0xd01d] and not r[0xd207] and r[0x22f]==0x22
 bus.fire=1
 for step in range(230):
  bus.joy=7 if val('PX')<76 else 11 if val('PX')>80 else 14
  if bus.joy==14 and val('PY')<=r[labels['INFO']+1]+14:
   cpu.pc=labels['PLAY']
   if s==8:
    until('MENULOOP')
    assert val('PHASE')==3
   else:
    until('INPUT')
    assert val('ROOM')==rooms[s]+1 and not val('WARDEN')
   break
  playtick()
 else:raise AssertionError(('exit',s,val('PX'),val('PY')))
 print('PASS: sector',s,'all four phases, escorts, room clear and exit in',i+1,'combat ticks',flush=True)

for s in [int(a) for a in sys.argv[1:] if a.isdigit()] or rooms:
 test(s)

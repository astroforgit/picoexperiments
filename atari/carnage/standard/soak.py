"""Random joystick, weapon, bomb and pause input through the real main loop.
python3 soak.py SEED ROOM... stops on a crash, a bad write or a bad state."""
import sys,random
from pathlib import Path
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
until('MENULOOP')
seed,*rooms=map(int,sys.argv[1:]);rng=random.Random(seed)
for j in rooms:
 r[labels['SECTORS']]=j;r[labels['SECTOR']]=0
 r[labels['DIFFICULTY']]=rng.randrange(4)
 cpu.pc=labels['NEWGAME'];until('INPUT')
 items=0
 for i in range(260):
  if not i%12:bus.joy=rng.choice([14,13,11,7,10,9,6,5,15]);bus.fire=int(rng.random()<.2)
  bus.cons=rng.choices([7,3,5,6],[60,2,1,1])[0]
  if not i%25 and not val('PICK'):
   items+=1;r[labels['PICK']]=items%12+1;r[labels['GX']]=val('PX');r[labels['GY']]=val('PY')
  # Leave the loop at a menu as well as at the next update.
  for _ in range(400000):
   assert cpu.disassemble[bus[cpu.pc]][0] not in ('???','BRK'),(j,i,hex(cpu.pc))
   cpu.step()
   if cpu.pc in (labels['INPUT'],labels['MENULOOP']):break
  else:raise AssertionError(('stuck',j,i,hex(cpu.pc)))
  if cpu.pc==labels['MENULOOP']:break
  assert val('PX')<160 and val('PY')<192 and val('HP')<=10 and val('LIVES')<=9 and val('BOMBS')<=9 and val('SLOTS')<=32,(j,i)
  assert cpu.sp>0xe0,(j,i,cpu.sp)
 print('room',j,'ok after',i+1,'updates, items',items,flush=True)

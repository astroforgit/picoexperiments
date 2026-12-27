"""Repeatable NTSC/PAL-independent CPU cycle probes, without ANTIC bus steals."""
exec(open('verify.py').read().split("until('MENULOOP')")[0])
until('MENULOOP')
r[labels['SECTORS']]=3  # an open firing lane
bus.fire=0;until('INPUT')
def cost(n):
 start=cpu.processorCycles;call(n);return cpu.processorCycles-start
for enemies in (2,12,24):
 for fire in (0,1,2):
  r[0x8c80:0x8ca0]=bytes(32)
  r[labels["SLOTS"]]=enemies
  for i in range(enemies):
   for name,v in [('EX',20+10*(i%12)),('EY',50+88*(i//12)),('LIFE',5),('KIND',8),('AI',0),('RX',5),('RY',9),('XSPAN',9),('YSPAN',17),('HIT',0)]:r[labels[name]+i]=v
  r[0x89d0:0x89e8]=bytes(24)
  r[labels['POWER']]=int(fire==2)
  r[labels['TIMER']]=255
  r[labels['COOL']]=0
  r[labels['PX']]=14;r[labels['PY']]=92
  r[labels['PREV']]=int(fire>0)
  r[labels['AIM']]=2
  r[labels['PAD']]=0
  r[labels['WAVECOUNT']]=0
  trace=[]
  for t in range(50):
   r[labels['TICK']]=t
   for i in range(enemies):r[labels['EY']+i]=50+88*(i//12)
   q=[cost(n) for n in ('CONTROLS','BULLETS','ENEMIES','DRAW','STATUS')]
   cost('SWAP')
   if t>=36:trace.append(q)
  means=[int(sum(z)/len(z)) for z in zip(*trace)]
  print(enemies,['idle','cannon','triple'][fire],means,sum(means),flush=True)

print('Boss room index and cycles per update (enemies, draw, status)')
for j in (8,22,51,60,75,81,93):
 r[labels['ROOM']]=j
 cpu.pc=labels['LOADROOM']
 until('INPUT')
 q=[]
 for i in range(8):
  cost('SWAP')
  r[labels['TICK']]=i
  q.append([cost('ENEMIES'),cost('DRAW'),cost('STATUS')])
 print('Room',j, [sum(x)//8 for x in zip(*q)])

"""Compare the fast boss path to complete background rebuilds.
Each buffer gets 4 movement updates, the maximum supported by the game."""
from pathlib import Path
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
until('MENULOOP')
for j in (8,22,51,60,93):
 r[labels['SECTORS']]=j
 cpu.pc=labels['NEWGAME'];until('INPUT')
 # Exercise the fastest stage and alternate climb / dive.
 r[labels['LIFE']]=15
 r[labels['PREV']]=1
 for i in range(44):
  for _ in range(2):
   r[labels['TICK']]=(val('TICK')+1)&255
   call('CONTROLS');call('BULLETS');call('ENEMIES')
  page=val('BACK')<<8
  snapshot=r[:];bank=mapping()
  call('DRAW')
  fast=r[page:page+3840]
  r[:]=snapshot
  remap(bank)
  r[page:page+3840]=cleanroom()
  call('DRAW')
  assert r[page:page+3840]==fast,(j,i,[(n%40,n//40,a,b) for n,(a,b) in enumerate(zip(r[page:page+3840],fast)) if a!=b][:10])
  call('SWAP')
 print('PASS: clean and incremental rendering match in room',j,flush=True)

#!/usr/bin/env python3
"""Run the cartridge on a stock 64 KB XL in Altirra from WSL. Always muted.

    python3 altirra.py OUTDIR name='room=8 wait=200 shot=boss' [name=...]

Each name is a separate emulator with a patched copy of the cartridge.
    room=N   skip the menu and start in room 0..93 (without it: the title)
    god      nothing hurts the player      ntsc     use an NTSC machine
    wait=N   run N frames                  shot=X   save OUTDIR/X.png
    joy=KEYS hold any of U D L R F, joy=- releases (only with room=N)
    poke=LABEL:VALUE   log=LABEL:COUNT
EDITION=station python3 altirra.py ... runs the station edition.
"""
import os,re,struct,subprocess,sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
HERE=Path(__file__).resolve().parents[1]/os.environ.get('EDITION','standard')
LAB={s[2]:int(s[1],16) for l in (HERE/'gen/game.lab').read_text().splitlines() if len(s:=l.split())==3 and s[0]=='00'}
EXE=r'$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe'
STICK,TRIG=0x6f0,0x6f1
def shell(*cmd):return subprocess.run(cmd,capture_output=True,text=True).stdout.strip()
def where(a):return 125*8192+a-0x1000 if a<0x2000 else 126*8192+a-0x2000
def run(temp,out,name,steps):
 win=f'{temp}\\maszynka-test-{name}'
 d=Path(shell('wslpath',win));d.mkdir(parents=True,exist_ok=True)
 for f in [*d.glob('*.png'),*d.glob('*.log')]:f.unlink()
 rom=bytearray(next(HERE.glob('maszynka-*.car')).read_bytes()[16:])
 def patch(a,data,old=None):
  p=where(a);assert old is None or rom[p:p+len(old)]==old,(hex(a),rom[p:p+len(data)].hex())
  rom[p:p+len(data)]=data
 cmds=[f'.logopen "{win}\\debug.log"'];tv='/pal';frames=0;size=35568
 for step in steps.split():
  op,_,arg=step.partition('=')
  if op=='ntsc':tv='/ntsc';size=29868
  elif op=='god':patch(LAB['HURT'],b'\x60')
  elif op=='room':
   patch(LAB['SECTORS'],bytes([int(arg)]))
   patch(LAB['MENULOOP'],bytes([0x4c])+struct.pack('<H',LAB['NEWGAME']))
   # Read the controls from two RAM bytes the debugger can write.
   play=where(LAB['PLAY']);end=play+48
   for reg,ram in ((0xd300,STICK),(0xd010,TRIG)):
    q=rom.index(b'\xad'+struct.pack('<H',reg),play,end)
    rom[q+1:q+3]=struct.pack('<H',ram)
   cmds+=['gcr $150000',f'e {STICK:04X} FF 01']
  elif op=='wait':frames+=int(arg);cmds.append(f'gcr ${int(arg)*size:X}')
  elif op=='shot':cmds.append(f'.autotest_saveimage "{win}\\{arg}.png"')
  elif op=='joy':
   v=255
   for k,b in zip('UDLR',(1,2,4,8)):v&=255-b if k in arg else 255
   cmds.append(f'e {STICK:04X} {v:02X} {int("F" not in arg):02X}')
  elif op=='poke':a,v=arg.split(':');cmds.append(f'e {LAB[a.upper()]:04X} {int(v,0):02X}')
  elif op=='log':a,n=arg.split(':');cmds.append(f'db {LAB[a.upper()]:04X} L{int(n):X}')
  else:raise SystemExit('unknown step '+step)
 (d/'game.car').write_bytes(struct.pack('>4sIII',b'CART',42,sum(rom),0)+rom)
 ini=(HERE/'../xe/pal.ini').read_text().replace('"Audio: Mute" = 0','"Audio: Mute" = 1').replace('"Pause when inactive" = 1','"Pause when inactive" = 0')
 ini=re.sub(r'"Audio: Volume" = \d+','"Audio: Volume" = 0',ini)
 assert '"Audio: Mute" = 1' in ini
 (d/'test.ini').write_text(ini)
 args=['/nosi','/w','/portablealt',f'"{win}\\test.ini"','/noautoprofile','/hardware','800xl','/memsize','64K',tv,'/nobasic','/nostereo','/cleardevices','/cart',f'"{win}\\game.car"','/autotest','/debug']
 args+=['/debugcmd:"'+c.replace('"','\\"')+'"' for c in cmds+['.logclose','.autotest_exit']]
 quoted=','.join("'"+a.replace("'","''")+"'" for a in args)
 (d/'run.ps1').write_text(f'$p=Start-Process -FilePath "{EXE}" -WindowStyle Hidden -ArgumentList @({quoted}) -PassThru\nif(!$p.WaitForExit({20000+frames*25})){{$p.Kill();"timeout"}}\n')
 said=shell('powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-File',win+'\\run.ps1')
 for f in d.glob('*.png'):(out/f.name).write_bytes(f.read_bytes())
 log=(d/'debug.log').read_text(errors='replace') if (d/'debug.log').exists() else ''
 return name,said or 'ok',re.findall(r'^([0-9A-Fa-f:]+: +(?:[0-9A-Fa-f]{2}[ -]?)+)',log,re.M)
if __name__=='__main__':
 out=Path(sys.argv[1]).resolve();out.mkdir(parents=True,exist_ok=True)
 temp=shell('powershell.exe','-NoProfile','-Command','$env:TEMP')
 with ThreadPoolExecutor(4) as pool:
  for name,said,lines in pool.map(lambda j:run(temp,out,*j),[a.partition('=')[::2] for a in sys.argv[2:]]):
   print(name,said,*lines,sep='\n  ' if lines else ' ')

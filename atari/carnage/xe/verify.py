"""Run the released XEX or ATR in a banked NMOS 6502 test machine.
The only disk service stubbed is OS DSKINV. No cartridge or VBXE."""
import sys,struct,os
from pathlib import Path
from py65.devices.mpu6502 import MPU
disk='--disk' in sys.argv
base=Path('Maszynka-130XE')
image=base.with_suffix('.atr' if disk else '.xex').read_bytes()
lab='disk' if disk else 'game'
labels={s[2]:int(s[1],16) for l in Path('gen/'+lab+'.lab').read_text().splitlines() if len(s:=l.split())==3 and s[0]=='00'}
class Bus:
 def __init__(self):
  self.ram=bytearray(65536)
  self.xe=[bytearray(16384) for _ in range(4)]
  self.window=None
  self.joy=15;self.fire=1;self.cons=7
  self.reads=[]
  self[0xd301]=0xff
 def __getitem__(self,a):
  if 0x4000<=a<0x8000 and self.window is not None:return self.window[a-0x4000]
  if a==0xd010:return self.fire
  if a==0xd300:return self.joy|240
  if a==0xd01f:return self.cons
  if a==0xd20f:return 255
  if a==0x14:return (cpu.processorCycles//25000)&255
  if 0xd500<=a<=0xd7ff:raise AssertionError('expansion read')
  return self.ram[a]
 def __setitem__(self,a,v):
  if 0x4000<=a<0x8000 and self.window is not None:
   self.window[a-0x4000]=v;return
  if a==0xd301:
   assert v in [0xe3,0xe7,0xeb,0xef,0xff],hex(v)
   self.window=None if v==255 else self.xe[v//4%4]
  assert not 0xd500<=a<=0xd7ff,hex(a)
  self.ram[a]=v
 def word(self,a):return self[a]+256*self[a+1]
 def readsector(self):
  assert disk and self[0x301]==1 and self[0x302]==82
  n=self.word(0x30a)
  assert 1<=n<=720
  self.reads.append(n)
  addr=self.word(0x304)
  for i in range(128):self[addr+i]=image[16+128*(n-1)+i]
  cpu.y=1
  cpu.pc=cpu.stPopWord()+1
bus=Bus();r=bus.ram
cpu=MPU(memory=bus,pc=0)
def until(label):
 addr=labels[label] if isinstance(label,str) else label
 for _ in range(2000000):
  if cpu.pc==0xe453:bus.readsector()
  else:
   if cpu.disassemble[bus[cpu.pc]][0] in ('???','BRK'):raise AssertionError(hex(cpu.pc))
   cpu.step()
  if cpu.pc==addr:return
 raise AssertionError((label,hex(cpu.pc)))
def features():
 """Map the shared feature code, as BANKPLUS does."""
 bus[0xd301]=0xe7
def mapping():return r[0xd301]
def remap(b):bus[0xd301]=b
def video():return 0x22
def pmoff():return r[0xd01d]==0 and r[0xd207]==0 and r[0x22f]==0x22
def cleanroom():
 """The room picture that sprites are restored from."""
 return r[0xa000:0xaf00]
def val(n):return r[labels[n]]
def call(label):
 cpu.sp=255;cpu.stPushWord(labels['INPUT']-1);cpu.pc=labels[label] if isinstance(label,str) else label
 until('INPUT')
def steps(n):
 for _ in range(n):until('INPUT')
if disk:
 assert len(image)==92176 and image[:6]==bytes.fromhex('960280168000')
 addr=int.from_bytes(image[18:20],'little')
 end=addr+128*image[17]
 r[addr:end]=image[16:16+end-addr]
 cpu.pc=addr+6
else:
 assert image[:2]==b'\xff\xff'
 p=2
 while p<len(image):
  a,b=struct.unpack_from('<HH',image,p);p+=4
  size=b-a+1
  assert size>0 and p+size<=len(image) and (a>=0x2000 or (a in (0x2e0,0x2e2) and b==a+1))
  r[a:b+1]=image[p:p+size];p+=size
  if a==0x2e2:
   cpu.pc=bus.word(a);cpu.stPushWord(0x0ffe)
   until(0x0fff)
   assert r[0xd301]==255
 cpu.pc=bus.word(0x2e0)
sys.path.insert(0,'../standard')
from own_rooms import COUNTS
def clearroom():
 """Let every wave arrive and defeat it, through the real main loop."""
 for i in range(2500):
  steps(1);r[labels['HP']]=10
  for k in range(val('SLOTS')):
   if r[labels['LIFE']+k]:
    cpu.x=k;cpu.a=255;call('DAMAGE')
  if not val('LEFT'):return i
 raise AssertionError(('waves missing',val('LEFT')))
until('MENULOOP')
rom=Path('gen/cart.bin').read_bytes()
def menu(n):
 assert r[0x9100:0xaf00]==rom[n*8192:n*8192+7680],('menu',n)
menu(122)
if disk:assert max(bus.reads)<533
bus.cons=5;until('GUIDELOOP');menu(121)
bus.cons=7;until('MENULOOP');menu(122)
for i in range(8):
 bus.joy=7;until('MENULOOP')
 bus.joy=15;until('MENULOOP')
 assert val('SECTOR')==(i+1)%8
bus.fire=0;until('INPUT')
assert val('ROOM')==0 and val('LEFT')==COUNTS[0]
def bgcheck(j):
 off=(j+1)*8192
 bg=rom[off:off+3840]
 assert r[0x8780:0x8880]==rom[off+7680:off+7936],('metadata',j)
 dif=[(i%40,i//40,x,y) for i,(x,y) in enumerate(zip(r[0xa000:0xaf00],bg)) if x!=y]
 assert not dif,('background',j,len(dif),dif[:45])
 return bg
bgcheck(0)
print('PASS: boot, menus, sectors and first room',flush=True)
if '--smoke' not in sys.argv:
 bus.fire=1;bus.joy=7;steps(40)
 assert val('PX')>40
 bus.cons=6;steps(1);assert val('PAUSED')==1
 bus.cons=7;steps(1);bus.cons=6;steps(1);assert val('PAUSED')==0
 r[labels['PX']]=22;bus.cons=7;bus.fire=0;steps(10);assert any(r[0x89d0:0x89e0])
 bus.joy=15;bus.fire=1
 bus.cons=5;steps(1)
 assert val('BOMBS')==2
 bus.cons=7;ticks=clearroom()
 r[labels['PX']]=130;r[labels['PY']]=100;bus.joy=7
 for i in range(60):
  steps(1)
  if val('ROOM')==1:break
 assert val('ROOM')==1
 print('PASS: movement, pause, gun, bomb and room transition',flush=True)
bus.joy=15;bus.fire=1
# Compare every generated blitter directly against the cartridge's machine code.
tested=set()
codes=Path('gen/codes.bin').read_bytes()
def routine(n,a):
 k=n*4+a
 start,stride=(k,256) if k<256 else (1024+k-256,100)
 width,port,lo,hi=[r[0x1000+start+i*stride] for i in range(4)]
 data=bus.xe[port//4%4] if port!=255 else memoryview(r)[0x4000:0x8000]
 pos=lo+256*hi-0x4000
 q=4*k
 begin,end=struct.unpack_from('<HH',codes,q)
 bank=codes[356*4+k]
 expected=rom[8192*bank+begin:8192*bank+end]
 assert len(expected)>0 and data[pos:pos+len(expected)]==expected,(n,a,port,pos,len(expected))
 tested.add(n)
total=0
for j in ([0,8,93] if '--smoke' in sys.argv else range(94)):
 r[labels['ROOM']]=j
 r[labels['VISITED']+j]=0
 cpu.pc=labels['LOADROOM']
 start=cpu.processorCycles
 until('INPUT')
 bg=bgcheck(j)
 for n in r[0x8880:0x88a0]:
  if not n:break
  for a in range(4):routine(n,a)
 rec=rom[(j+1)*8192+7808:];q=10+6*rec[9]
 assert val('LEFT')==rec[9]+sum(rec[q+7+12*k] for k in range(rec[q])),j
 if j in COUNTS:assert val('LEFT')==COUNTS[j]
 total+=val('LEFT')
 assert r[0xb100:0xc000]==bg
 call('SWAP');call('RESTORE')
 assert r[0x9100:0xa000]==bg,j
 for k in range(3):
  entry=0x8800+3*k
  if not r[entry]:continue
  r[0x8c:0x8e]=r[entry:entry+2]
  call('ESCAPE')
  assert val('ROOM')==r[entry+2]
 if j%15==0 or j in (8,93):print(j,'load + restore cycles',cpu.processorCycles-start,flush=True)
if '--smoke' not in sys.argv:
 assert sorted(tested)==list(range(35,80))
 if disk:assert sorted(n for n in bus.reads if n>=533)==list(range(533,721))
print('PASS: room loads, enemy code, exits and both screen buffers',total,flush=True)
for phase in (2,3):
 r[labels['PHASE']]=phase
 cpu.pc=labels['MENUINIT'];until('MENULOOP');menu(121+phase)
print('PASS: loss and victory screens')
# Draw each pickup over a non-uniform test pattern. Compare the result
# against the cartridge's version in the same simulated 6502.
for n in [*range(20,28),*range(80,88)]:
 for a in range(4):
  k=n*4+a
  start,stride=(k,256) if k<256 else (1024+k-256,100)
  width,port,lo,hi=[r[0x1000+start+i*stride] for i in range(4)]
  begin,end=struct.unpack_from('<HH',codes,4*k)
  bank=codes[356*4+k]
  expected=rom[8192*bank+begin:8192*bank+end]
  r[0x900:0x900+len(expected)]=expected
  bus[0xd301]=port
  def render(addr):
   r[0x9100:0x9300]=bytes(range(256))*2
   r[0x84:0x86]=bytes([0,0x91])
   call(addr)
   return r[0x9100:0x9300]
  assert render(lo+256*hi)==render(0x900),(n,a)
for item in range(1,9):
 r[labels['PICK']]=item
 r[labels['GX']]=val('PX')
 r[labels['GY']]=val('PY')
 call('COLLECT')
 assert val('PICK')==0
 if item in (5,6):assert val('GUN')==item-4
assert val('INV')==250
print('PASS: all pickup effects, 64 pickup blitters and glint phases')

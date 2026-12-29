from pathlib import Path
import struct,sys
NAME=sys.argv[1] if len(sys.argv)>1 else 'maszynka-xl.car'
r=bytearray(Path('gen/cart.bin').read_bytes())
data=Path('gen/game.xex').read_bytes()
p=0
while p<len(data):
 a=struct.unpack_from('<H',data,p)[0];p+=2
 if a==65535:continue
 b=struct.unpack_from('<H',data,p)[0]+1;p+=2
 chunk=data[p:p+b-a];p+=b-a
 if a>=0xbf00:
  for bank in range(128):
   pos=bank*8192+a-0xa000
   r[pos:pos+len(chunk)]=chunk
 elif a==0xa000:
  # Feature code runs in place from bank 120.
  assert b<=0xbf00 and set(r[120*8192:120*8192+0x1f00])=={255}
  r[120*8192:120*8192+len(chunk)]=chunk
 else:
  assert 0x1000<=a<b<=0x3f00
  pos=125*8192+a-0x1000 if a<0x2000 else 126*8192+a-0x2000
  r[pos:pos+len(chunk)]=chunk
assert len(r)==1048576
Path(NAME).write_bytes(struct.pack('>4sIII',b'CART',42,sum(r),0)+r)

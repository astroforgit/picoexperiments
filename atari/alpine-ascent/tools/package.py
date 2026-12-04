"""Write the executable with standard Atari INIT/RUN vectors."""
from pathlib import Path
import struct
root=Path(__file__).resolve().parents[1]
b=root/'build'
labels={n:int(a,16) for _,a,n in (s.split() for s in (b/'labels').read_text().splitlines())}
vram=(b/'vram.bin').read_bytes()
out=bytearray(b'\xff\xff')
def segment(addr,data):
    out.extend(struct.pack('<HH',addr,addr+len(data)-1))
    out.extend(data)
def vector(addr,name):
    segment(addr,struct.pack('<H',labels['.'+name]))
segment(0x2000,(b/'program.bin').read_bytes())
vector(0x2e2,'detect')
terrain=(b/'terrain-lists.bin').read_bytes()
banks=[(bank,vram[bank*4096:(bank+1)*4096]) for bank in
       [0x20,0x21,0x22,0x23,0x24,0x25,0x28,0x29,*range(0x30,0x40)]]
banks.extend((0x60+i//4096,terrain[i:i+4096]) for i in range(0,len(terrain),4096))
for bank,data in banks:
    segment(labels['.upload_bank'],bytes([bank]))
    segment(0xa000,data)
    vector(0x2e2,'upload')
vector(0x2e0,'start')
(root/'alpine-ascent.xex').write_bytes(out)


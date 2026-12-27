"""Pack a segmented 130XE XEX and an independent 90 KiB streaming ATR."""
from pathlib import Path
import struct
gen=Path('gen')
def segments(name):
    data=(gen/(name+'.xex')).read_bytes()
    p=0
    while p<len(data):
        a,b=struct.unpack_from('<HH',data,p)
        if a==65535:
            p+=2
            continue
        size=b-a+1
        assert size>0 and p+4+size<=len(data)
        yield a,data[p+4:p+4+size]
        p+=size+4
def binary(name,addr,size):
    buf=bytearray(size)
    for a,data in segments(name):
        if a>=0x6900 and name in ("game","disk"):continue
        assert addr<=a and a+len(data)<=addr+size,(name,a)
        buf[a-addr:a-addr+len(data)]=data
    return buf
def word(w):return struct.pack('<H',w)
def seg(a,data):return word(a)+word(a+len(data)-1)+data
def pad(b,unit):return b.ljust((len(b)+unit-1)//unit*unit,b'\0')
banks=[(gen/('bank%d.bin'%n)).read_bytes() for n in range(5)]
def expansion(name):
    result=bytearray(banks[1])
    assert len(result)<=0x2900
    for a,data in segments(name):
        if a<0x6900:continue
        assert a>=0x4000+len(result) and a+len(data)<0x8000
        result+=bytes(a-0x4000-len(result))+data
    return bytes(result)
ports=[0xe3,0xe7,0xeb,0xef,0xff]
xex=bytearray(b'\xff\xff')
for a,data in segments('init'):xex+=seg(a,data)
for bank,data in enumerate(banks[:4]):
    if bank==1:data=expansion("game")
    for i in range(0,len(data),8192):
        chunk=pad(data[i:i+8192],256)
        xex+=seg(0x2000,chunk)
        xex+=seg(0x8040,bytes([ports[bank],0x40+i//256,len(chunk)//256]))
        xex+=seg(0x2e2,word(0x8000))
game=binary('game',0x1000,0x3000)
xex+=seg(0x4000,banks[4])
xex+=seg(0x8100,game[:4096])
# A graphic can end in several literal zero rows. Preserve the full
# assembled segment so the XEX staging data cannot leak into its tail.
end=max(a+len(data) for a,data in segments('game') if a<0x4000)
xex+=seg(0x2000,game[4096:end-0x1000])
xex+=seg(0x2e0,word(0x8050))
Path('Maszynka-130XE.xex').write_bytes(xex)
disk=bytearray(720*128)
disk[:640]=binary('boot',0x700,640)
table=0x140
pos=640
def block(port,addr,data):
    global table,pos
    data=pad(data,128)
    assert not addr%256 and len(data)//128<256
    disk[table:table+3]=bytes([port,addr>>8,len(data)//128])
    table+=3
    disk[pos:pos+len(data)]=data
    pos+=len(data)
# Do not include any room payload in the initial load.
start=int(next(l.split()[-1] for l in (gen/'xe.inc').read_text().splitlines()
               if l.startswith('packedlength ')))-0x4000
skip=start&0xff00
block(ports[0],0x4000+skip,bytes(start-skip)+banks[0][start:])
for n in range(1,5):block(ports[n],0x4000,expansion("disk") if n==1 else banks[n])
block(0xff,0x1000,binary('disk',0x1000,0x3000))
rooms=(gen/'rooms.bin').read_bytes()
assert table<384 and pos<=532*128 and len(rooms)==94*256
disk[532*128:]=rooms
atr=struct.pack('<HHH10x',0x296,len(disk)//16,128)+disk
Path('Maszynka-130XE.atr').write_bytes(atr)
print('XEX',len(xex),'bytes. ATR',len(atr),'bytes. Boot sectors',pos//128,'+ rooms 533-720')

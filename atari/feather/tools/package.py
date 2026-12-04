from pathlib import Path
import struct,sys
b=Path('build')
target=sys.argv[1]
labels={name:int(addr,16) for _,addr,name in map(str.split,(b/(target+'.lab')).read_text().splitlines())}
out=bytearray(b'\xff\xff')
def segment(addr,data):
    out.extend(struct.pack('<HH',addr,addr+len(data)-1))
    out.extend(data)
def vector(addr,name):
    segment(addr,struct.pack('<H',labels['.'+name]))
segment(0x2000,(b/(target+'.bin')).read_bytes())
vector(0x2e2,'detect')
if target=='vbxe':
    xdl=bytearray(4096)
    for screen in range(2):
        data=bytearray([0x24,8,7,0x10,255])
        for r in range(128):
            data.extend([0x42,0x20] if r%2 else [0x62,0x20,1])
            data.extend([r*128&255,r//2,screen,0,0])
        data.extend([4,128])
        pos=256+1024*screen
        xdl[pos:pos+len(data)]=data
    segment(labels['.bank'],bytes([0x27]))
    segment(0xa000,xdl)
    vector(0x2e2,'upload')
    tiles=(b/'tiles-color.bin').read_bytes()
    sheet=bytearray(0x3c00)
    sheet[:len(tiles)]=tiles
    for phase in range(2):
        t=22+phase
        for y in range(16):
            for x in range(16):
                sheet[0x3000+phase*256+y*16+x]=tiles[64*t+min(y,15-y)*8+min(x,15-x)]
    for address,t in [(0x3200,90),(0x3700,85)]:
        sheet[address:address+1088]=tiles[t*64:t*64+64]*17
    tiles=sheet
    for pos in range(0,len(tiles),4096):
        segment(labels['.bank'],bytes([32+pos//4096]))
        segment(0xa000,tiles[pos:pos+4096].ljust(4096,b'\0'))
        vector(0x2e2,'upload')
    views=(b/'views.bin').read_bytes()
    for pos in range(0,len(views),4096):
        segment(labels['.bank'],bytes([64+pos//4096]))
        segment(0xa000,views[pos:pos+4096].ljust(4096,b'\0'))
        vector(0x2e2,'upload')
segment(0xa000,Path('pico/sfx.bin').read_bytes()[:14*68])
if target=='standard':
    shifts=bytearray()
    for bits in (2,4,6):
        shifts.extend(v>>bits for v in range(256))
        shifts.extend(v<<(8-bits)&255 for v in range(256))
    segment(0xa400,shifts)
if target=='standard': segment(0xbbc0,(b/'opacity.bin').read_bytes())
if target=='standard': segment(0xb100,(b/'tiles-stock.bin').read_bytes()+(b/'crumble-stock.bin').read_bytes())
segment(0xbe28,Path('pico/flags.bin').read_bytes()[:128])
segment(0xbea8,(b/'sine.bin').read_bytes())
vector(0x2e0,'start')
Path('feather-'+target+'.xex').write_bytes(out)

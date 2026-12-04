from pathlib import Path
from struct import pack
b=Path('build')
labels={n:int(v,16) for _,v,n in map(str.split,(b/'labels').read_text().splitlines())}
out=bytearray(b'\xff\xff')
def segment(address,data):
    out.extend(pack('<HH',address,address+len(data)-1))
    out.extend(data)
segment(0x2000,(b/'program.bin').read_bytes())
segment(0x02e2,pack('<H',labels['.basic_off']))
segment(0x9400,(b/'hud-font.bin').read_bytes())
segment(0x9800,(b/'charset.bin').read_bytes())
segment(0xb000,(b/'title.bin').read_bytes())
segment(0x02e0,pack('<H',labels['.start']))
Path('alpine-ascent-standard.xex').write_bytes(out)

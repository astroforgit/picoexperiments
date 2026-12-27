"""Build the 130XE RAM banks from the same pixels as the stock cartridge."""
from pathlib import Path
import struct
from collections import defaultdict

def encode(data):
    data = bytes(data)
    # Literal packets of up to 127 bytes or 3..130-byte relative matches.
    out = bytearray()
    starts = defaultdict(list)
    i = 0
    run = 0
    while i < len(data):
        best = distance = 0
        for pos in reversed(starts[data[i:i+3]][-64:]):
            n = 3
            while n < min(130,len(data)-i) and data[pos+n] == data[i+n]:
                n += 1
            if n > best:
                best = n
                distance = i-pos
                if n == 130: break
        if best >= 4:
            out.extend(struct.pack('<Bh', 128+best-3, -distance))
            run = 0
        else:
            if not run:
                out.append(0)
            out.append(data[i])
            run += 1
            out[-run-1] = run
            if run == 127: run = 0
            best = 1
        for pos in range(i,i+best):
            starts[data[pos:pos+3]].append(pos)
        i += best
    out.append(0)
    return bytes(out)

def make_edges():
    """For each combination of adjacent floor cells, compute the four
    AND/OR byte pairs that light the rim and darken its inner shadow."""
    index, masks, colors = bytearray(),bytearray(),bytearray()
    patterns={}
    for bits in range(256):
        free={(x,y) for i,(x,y) in enumerate([(x,y) for y in (-1,0,1)
                for x in (-1,0,1) if x or y]) if bits & (128>>i)}
        def floor(x,y):return (x//4,y//4) in free
        def rim(x,y):
            return not floor(x,y) and any(floor(x+dx,y+dy)
                for dx,dy in ((0,-1),(0,1),(-1,0),(1,0)))
        m,c=[],[]
        for y in range(4):
            keep=color=0
            for x in range(4):
                keep*=4
                color*=4
                if rim(x,y):color+=3
                elif not (rim(x-1,y) or rim(x,y-1)):keep+=3
            m.append(keep)
            c.append(color)
        shape=bytes(m+c)
        if shape not in patterns:
            patterns[shape]=len(masks)
            masks.extend(m)
            colors.extend(c)
        index.append(patterns[shape])
    return index,masks,colors

def build(root,rooms,styles,blocks,desc,planes,rom,tiles):
    banks=[bytearray() for _ in range(5)]
    # PORTB. OS enabled, BASIC off, ANTIC always reads main RAM.
    select=[0xe3,0xe7,0xeb,0xef,0xff]
    def store(bank,data):
        p=0x4000+len(banks[bank])
        banks[bank].extend(data)
        assert len(banks[bank])<=16384,(bank,len(banks[bank]))
        return p
    defs=(root/'xe.inc').open('w')
    def define(name,val):print(name,'=',val,file=defs)
    def split(bank,name,data):
        define(name+'lo',store(bank,bytes(p&255 for p in data)))
        define(name+'hi',store(bank,bytes(p>>8 for p in data)))
    # Room records are independently addressable. Their tail lists all
    # required enemy frames, including those only used by later waves.
    roomptr=[]
    maximum=[0,0]
    for j,(_,meta) in enumerate(rooms):
        rec=meta[128:]
        p=10+6*rec[9]
        kinds=set(rec[12:p:6])|set(rec[p+3:p+1+12*rec[p]:12])
        if j==93:
            # ROOMPLUS turns all three heavy escorts into gun pods before
            # the first draw, so their own pictures are never needed.
            assert rec[p]==0 and [k for k in rec[12:p:6]]==[42,29,29,29]
            kinds=kinds-{29}|{37}
        frames=sorted({n for k in kinds for n in range(styles[0][k],
                             styles[0][k]+styles[1][k]+1)})
        assert len(frames)<32
        roomptr.append(store(0,encode(meta+bytes(frames)+b'\0')))
        for pair in range(2):
            maximum[pair]=max(maximum[pair],sum(len(code) for code,k,_ in blocks
                    if k//4 in frames and k%4//2==pair))
    offsets=[p-0x4000 for p in roomptr]+[len(banks[0])]
    lengths=[b-a for a,b in zip(offsets,offsets[1:])]
    assert max(lengths)<256,max(lengths)
    (root/'rooms.bin').write_bytes(b''.join(banks[0][a:b].ljust(256,b'\0') for a,b in zip(offsets,offsets[1:])))
    define('packedlength',store(0,bytes(lengths)))
    split(0,'roomdata',roomptr)
    screens=[rom[i*8192:i*8192+7680] for i in range(121,125)]
    cut=140*40
    assert all(s[:cut]==screens[1][:cut] for s in screens[2:])
    split(0,'menudata',[store(0,encode(s[cut if i>=2 else 0:]))
                         for i,s in enumerate(screens)])
    define('menucut',cut)
    # Unshifted sprites. Add a trailing transparent byte only where necessary.
    sources=[]
    for n in range(35,80):
        m,p=planes[n,0]
        stride=len(m)//desc[1424+n]
        sources.append(store(1,bytes([stride])+(m if stride<11 else b"")+p))
    split(1,'foedata',sources)
    # Repeating 12x12 wall design. One cell fits one byte on four scanlines.
    for name,data in zip(['edgeindex','keepbits','rimcolors'],make_edges()):
        define(name,store(1,data))
    wallbytes=bytes(t[y*3+x] for t in tiles for v in range(0,12,4)
                    for x in range(3) for y in range(v,v+4))
    define('wallbytes',store(1,wallbytes))
    table=[]
    for j in range(13):
        for y in range(3):
            for x in range(40):
                t=(x//3*3+j)%13
                tile=3 if t==4 else 2 if t%5==1 else 1 if t%3==0 else 0
                table.append(tile*36+y*12+(x%3)*4)
    start=store(1,bytes(table))
    split(1,'wallrow',[start+40*i for i in range(39)])
    define('wallstart',store(1,bytes((i%13)*3 for i in range(94))))
    define('highlight',store(1,bytes(0xab if i%3==0 else 0xff for i in range(40))))
    # Each source frame has four pre-shifted descriptors. Enemy routines
    # have their final addresses filled by the 6502 on room entry.
    def address(n,a,bank,ptr):
        k=4*n+a
        base,stride=(k,256) if k<256 else (1024+k-256,100)
        for i,v in enumerate([select[bank],ptr&255,ptr>>8],1):
            desc[base+i*stride]=v
    checks=bytearray(356*5)
    for code,k,_ in blocks:
        base,stride=(k,256) if k<256 else (1024+k-256,100)
        pos=desc[base+2*stride]+256*desc[base+3*stride]-0xa000
        struct.pack_into('<HH',checks,4*k,pos,pos+len(code))
        checks[356*4+k]=desc[base+stride]
    (root/'codes.bin').write_bytes(checks)
    for code,k,width in blocks:
        n,a=divmod(k,4)
        if n<20 or n in (34,88):address(n,a,4,store(4,code))
        else:address(n,a,2+a//2,0)
    # Pickups share an unrolled renderer in each bank. X indexes the
    # particular icon, animation phase and alignment in each byte plane.
    for pair in range(2):
        bank=2+pair
        icons=[(n,a) for n in [*range(20,28),*range(80,88)]
               for a in range(pair*2,pair*2+2)]
        width=3+pair
        assert all(len(planes[k][0])==11*width for k in icons)
        data=bytes(planes[k][i][j] for j in range(11*width)
                   for i in (0,1) for k in icons)
        code=bytearray()
        for y in range(11):
            if y==6:code.extend([0x20,0,0x20])
            for x in range(width):
                p=0x4000+64*(y*width+x)
                code.extend(struct.pack('<BBBBBHBHBB',0xa0,y%6*40+x,0xb1,0x84,
                                        0x3d,p,0x1d,p+32,0x91,0x84))
        code.append(0x60)
        store(bank,data)
        draw=store(bank,code)
        for i,(n,a) in enumerate(icons):
            address(n,a,bank,store(bank,struct.pack('<BBBH',0xa2,i,0x4c,draw)))
        assert len(banks[bank])+maximum[pair]<=16384
        define('cache'+str(pair),0x4000+len(banks[bank]))
    for i,b in enumerate(banks):
        (root/('bank%d.bin'%i)).write_bytes(b)
    (root/'desc.bin').write_bytes(desc)
    defs.close()
    print('Resident bank bytes (XE 0..3, main):',list(map(len,banks)),
          'peak generated code in XE 2/3:',maximum)

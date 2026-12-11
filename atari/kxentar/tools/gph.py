import struct
class Bits:
    def __init__(s,d,p): s.d=d; s.p=p; s.n=0; s.c=0
    def bit(s):
        if s.n==0:
            s.c=s.d[s.p] if s.p<len(s.d) else 0; s.p+=1; s.n=8
        s.n-=1
        return (s.c>>s.n)&1
    def bits(s,k):
        v=0
        for _ in range(k): v=(v<<1)|s.bit()
        return v
def tree(b,leafbits):
    if b.bit():
        l=tree(b,leafbits); r=tree(b,leafbits); return (l,r)
    return b.bits(leafbits)
def sym(b,t):
    while isinstance(t,tuple): t=t[b.bit()]
    return t
def decode_body(d,p,w,h):
    """w = bytes per row (2 px per byte); returns bytes w*h"""
    b=Bits(d,p)
    t1=tree(b,9); t2=tree(b,8)
    if w<=16: dist=list(range(1,257))
    else:
        dist=[]
        for c in range(256):
            hi,lo=c>>4,c&15
            if lo&8: dist.append((hi+1)*w+lo-15)   # carry = bit3? see note
            else: dist.append(hi*w+lo+1)
    out=bytearray(); total=w*h
    while len(out)<total:
        s=sym(b,t1)
        if s<256: out.append(s)
        else:
            n=(s&255)+3; dd=dist[sym(b,t2)]
            for _ in range(n): out.append(out[-dd] if dd<=len(out) else 0)
    return bytes(out[:total])
def unpack_px(row):
    px=[]
    for v in row:
        p0=((v>>1)&1)|(((v>>3)&1)<<1)|(((v>>5)&1)<<2)|(((v>>7)&1)<<3)
        p1=(v&1)|(((v>>2)&1)<<1)|(((v>>4)&1)<<2)|(((v>>6)&1)<<3)
        px+= [p0,p1]
    return px
def parse(d,idx=0):
    assert d[:4]==b'GPH\x1d'
    cnt=struct.unpack_from('<H',d,4)[0]
    off=struct.unpack_from('<I',d,6+4*idx)[0]
    p=off+4
    flags=struct.unpack_from('<H',d,p)[0]; p+=2
    pal=None
    if not flags&4:
        pal=list(struct.unpack_from('<16H',d,p)); p+=32
    x1,y1,x2,y2=struct.unpack_from('<4H',d,p); p+=8
    w=x2+1-x1; h=y2+1-y1
    data=decode_body(d,p,w,h)
    pix=[unpack_px(data[r*w:(r+1)*w]) for r in range(h)]
    return dict(cnt=cnt,flags=flags,pal=pal,x=x1*2,y=y1,w=w*2,h=h,pix=pix)

"""Build the 1 MiB MegaCart from the verified native game and both intro streams."""
from pathlib import Path
import tempfile, os, sys, struct, subprocess, hashlib, json
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
sys.path.insert(0,str(ROOT))
from build import kult
from archive import parse
from title_assets import MAIN_TEXT, NAME_TEXT, record
from intro_assets import BUFFERS

def parts(data):
    blocks,warn=parse(data)
    if warn:raise ValueError(warn)
    for p in blocks:
        if p['kind']=='segment':yield p['address'],bytes(p['data'])

def assemble(name,tmp):
    src=tmp/(name+'.asm')
    src.write_bytes((HERE/src.name).read_bytes())
    subprocess.run([os.environ.get('MADS','mads'),src.name,'-o:'+name+'.bin'],cwd=tmp,check=True)
    return (tmp/(name+'.bin')).read_bytes()

def enhanced(game,tmp):
    ram=bytearray(kult(game)[0])
    # Fail closed if a newer XEX relocates any of these patch points.
    expected={0x4093:'8dc2408dd040',0x3c48:'a9018d212d4ca4e7',0x41d7:'ee032d',
              0x420f:'ee042d',0x426a:'a9009d502d',0x42ba:'bd142d38ed022d'}
    for a,h in expected.items():
        assert ram[a:a+len(h)//2]==bytes.fromhex(h),hex(a)
    for a,b in parts(assemble('arcade',tmp)):
        ram[a:a+len(b)]=b
    rows=json.loads((HERE/'formations.json').read_text())
    if len(rows)!=8 or any(len(row)!=48 for row in rows):
        raise ValueError('Expected eight sectors of 48 wave codes')
    for s,row in enumerate(rows):
        for i in range(0,48,4):
            group=row[i:i+4].replace('-', 'A')
            ram[0x2ca0+s*12+i//4]=sum('AOGS'.index(v)<<(2*j) for j,v in enumerate(group))
    # Brand only the cartridge footer, leaving the neighbouring score records intact.
    menu=ram[MAIN_TEXT:NAME_TEXT]
    footer=menu.index(record(23,'V1.0.2'))
    label=record(23,'1MB ARCADE')+bytes([255])
    assert footer+len(label)<=len(menu)
    ram[MAIN_TEXT+footer:MAIN_TEXT+footer+len(label)]=label
    ram[0xc0e9]=1    # Normal on cartridge. Easy keeps non-firing waves.
    ram[0x2d02]=4    # extra reaction time at the 52-unit muzzle gate
    return ram

def split_film(prefix):
    # Repack on whole frame boundaries, so no decompression loop has to
    # switch banks. $bf00-$bfff in each bank is the common loader.
    player=bytearray(4096)
    batches=[];batch=bytearray()
    for a,data in parts(prefix):
        if a==0x2e2:continue
        if a!=0x7400:
            assert 0x7000<=a<0x7400
            if a==0x7000:
                match=bytes.fromhex('a97485f1')
                assert data.count(match)==1
                data=data.replace(match,bytes.fromhex('a98085f1'))
            player[a-0x7000:a-0x7000+len(data)]=data
            continue
        i=0
        while i<len(data)-1:
            start=i
            while data[i]:i+=3+data[i]
            i+=1
            if len(batch)+i-start>=0x3f00:
                batches.append(batch+b'\x00');batch=bytearray()
            batch+=data[start:i]
        assert i==len(data)-1 and data[i]==0
    batches.append(batch+b'\x00')
    return player,batches

def build():
    game=(ROOT/'kult-diabolic-nointro.xex').read_bytes()
    story=(ROOT/'kult-diabolic.xex').read_bytes()
    film=(ROOT/'kult-cinematic-directors.xex').read_bytes()
    assert film.endswith(game) and story.endswith(game)
    banks=[bytearray(b'\xff'*16384) for _ in range(64)]
    def put(bank,off,data):
        assert 0<=off and off+len(data)<=0x3f00
        banks[bank][off:off+len(data)]=data
    with tempfile.TemporaryDirectory() as folder:
        tmp=Path(folder)
        ram=enhanced(game,tmp)
        put(1,0,ram[0x300:0x4000])
        put(2,0,ram[0x4000:0x7f00])
        put(3,0,ram[0x7f00:0x8000]+ram[0xc000:0xd000]+ram[0xd800:])
        player,batches=split_film(film[:-len(game)])
        put(0,0,player)
        n=0
        for a,b in parts(story[:-len(game)]):
            if a==0x2e2:continue
            if a in BUFFERS:
                assert a==BUFFERS[n%2] and len(b)==6416
                put(4+n//2,0x2000*(n%2),b)
                n+=1
            else:
                assert 0x7000<=a<0x8000
                put(0,a-0x6000,b)
        assert n==8 and len(batches)<=56
        for i,b in enumerate(batches):put(i+8,0,b)
        (tmp/'layout.inc').write_text(f'FirstStory=4\nFirstFilm=8\nEndFilm={8+len(batches)}\n')
        tail=assemble('boot',tmp)
        assert len(tail)==256,len(tail)
        for bank in banks:bank[0x3f00:]=tail
    rom=b''.join(banks)
    assert len(rom)==1048576
    print(len(batches),'film banks;',56-len(batches),'spare banks')
    return struct.pack('>4sIII',b'CART',32,sum(rom)&0xffffffff,0)+rom,ram

if __name__=='__main__':
    data,_=build()
    for ext,raw in [('car',data),('rom',data[16:])]:
        path=HERE/('Into-the-Dark-1MB.'+ext)
        path.write_bytes(raw)
        print(path.name,len(raw),hashlib.sha256(raw).hexdigest())

    import base64
    editor=(HERE/'editor.html').read_text()
    editor=editor.replace('__ROWS__',(HERE/'formations.json').read_text().strip())
    editor=editor.replace('__CART__',base64.b64encode(data).decode('ascii'))
    (HERE/'Wave-Editor.html').write_text(editor)

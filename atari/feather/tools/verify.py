"""Run from the Feather directory with py65, NumPy and the sibling VBXE test harness."""
from pathlib import Path
import json,sys
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'celeste/tools'))
from emu import Atari

ROOT=Path(__file__).resolve().parents[1]
ROOMS=json.loads((ROOT/'pico/rooms.json').read_text())
WORLD=(ROOT/'pico/map.bin').read_bytes()
ROUTE=(8,8,24,24,24,8,8,8,8,24,24,24,16,21,20,4,0,4,20,20,20,20,4,4,4)
def verify(target,pal,page,rooms):
    a=Atari(ROOT/('feather-'+target+'.xex'),pal=pal,vbxe_page=page)
    a.boot()
    addr={n[2:]:int(v,16) for _,v,n in map(str.split,(ROOT/'build'/(target+'.lab')).read_text().splitlines()) if n.startswith('._')}
    ram=a.mem.ram
    def read(name):return ram[addr[name]]
    def put(name,value,size=1):ram[addr[name]:addr[name]+size]=int(value).to_bytes(size,'little',signed=value<0)
    def tick(n,key):
        a.set_input(stick=15^(key&15),trig=bool(key&16))
        start=read('input_head')
        for _ in range(n*50+100):
            if (read('input_head')-start)&255>=n:return
            a.run_frames(1)
        raise AssertionError(('stalled',target,hex(a.cpu.pc)))
    a.run_frames(65)
    assert all(not any(row[c]&15 for c in (1,3,5,7)) for row in a.pokey_log)
    tick(3,16);tick(25,0)
    for action in ROUTE:tick(4,action)
    tick(23,0)
    assert read('stage')==1 and not read('deaths'),(target,read('stage'),read('deaths'))
    assert any(any(row[i]&15 for i in (1,3,5,7)) for row in a.pokey_log)
    assert all(not any(row[c]&15 for c in (1,3,5)) for row in a.pokey_log)
    if target=='vbxe':
        assert a.blits>100 and a.xdl_writes
        assert set(a.vram[:16384])<=set(range(17))
    if rooms:
        # Seed positions only after exercising the opening through joystick input.
        def call(name):
            a.call(addr[name])
        for stage,room in enumerate(ROOMS):
            put('stage',stage);call('reset_room')
            x,y,w,h=[int(room[k]) for k in ('x','y','w','h')]
            grid=b''.join(WORLD[row*128+x:row*128+x+w] for row in range(y,y+h)).replace(bytes([126]),bytes([125]))
            assert bytes(ram[addr['roommap']:addr['roommap']+w*h])==grid
            assert 109 in grid,(stage,'exit')
            pos=grid.index(109)
            put('x',(pos%w)*8+4,2);put('y',(pos//w)*8+7,2)
            call('terrain_contact')
            assert read('won') and read('age'),stage
            if stage<29:
                item=next(v for v in room['objects'].values() if v['cr']=='collectable')
                put('age',0);put('found',0)
                put('x',round((item['x']-x)*8)+3,2);put('y',round((item['y']-y)*8)+5,2)
                call('actors_tick')
                assert read('found'),(stage,'collectible')
        put('stage',0);call('reset_room')
        put('x',68,2);put('y',62,2);call('actors_tick')
        assert read('deaths') and read('age') and not read('won')
        call('finish_room')
        assert not read('age') and read('x')==20
        if target=='standard':
            # Exercise the countdown and both display pages, including fixed
            # blade pixels shared with a platform in room 10.
            flip=next(int(v,16) for _,v,n in map(str.split,(ROOT/'build/standard.lab').read_text().splitlines()) if n=='.flip')
            a.call(flip)
            def draw():
                call('draw_room')
                a.call(flip)
            def buffers():
                return tuple(bytes(ram[p:p+4096]) for p in (0xc000,0xe800,0x9000,0x1000))
            for stage,tx,ty in ((3,6,4),(9,10,6),(9,6,10)):
                put('stage',stage);call('reset_room')
                put('x',8*tx+4,2);put('y',8*ty,2)
                draw();draw()
                cell=addr['roommap']+ty*int(ROOMS[stage]['w'])+tx
                for _ in range(24):
                    call('play_tick');draw()
                    assert ram[cell]==125
                call('play_tick')
                assert ram[cell]==126 and not read('refresh')
                draw();draw()
                patched=buffers()
                put('refresh',1);draw();draw()
                assert buffers()==patched
                call('reset_room');assert ram[cell]==125
    print(target,'PAL' if pal else 'NTSC',hex(page),'opening cleared with joystick, audio active'+(', 34 maps and exits, 29 collectibles, saw death and retry passed' if rooms else ''),flush=True)
if __name__=='__main__':
    for target in ('standard','vbxe'):
        for pal in (True,False):
            verify(target,pal,0xd6 if pal else 0xd7,pal)


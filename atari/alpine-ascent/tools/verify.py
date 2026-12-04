"""Exercise the XEX under the Celeste port's headless Atari/VBXE emulator."""
from pathlib import Path
import sys
import numpy as np
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root.parent/'celeste/tools'))
from emu import Atari

labels={n:int(a,16) for _,a,n in map(str.split,(root/'build/labels').read_text().splitlines())}
def check(pal,page,extended):
    a=Atari(root/'alpine-ascent.xex',pal=pal,vbxe_page=page)
    a.boot()
    ram=a.mem.ram
    def read(name,size=1):
        i=labels['._'+name]
        return int.from_bytes(ram[i:i+size],'little')
    def put(name,value,size=1):
        i=labels['._'+name]
        ram[i:i+size]=value.to_bytes(size,'little',signed=value<0)
    def tick_boundary():
        # Move past the current call, then stop before the next game update.
        addr=labels['._next_tick']
        started=False
        for _ in range(3000000):
            if a.cpu.pc==labels['._update']: started=True
            if started and a.cpu.pc==addr: return
            if a.cpu.processorCycles>=a.next_frame:
                a.next_frame+=32760
                a.vblank()
            a.step()
        raise AssertionError('game loop stalled')
    a.run_frames(10)
    assert a.xdl_writes
    a.run_frames(90,lambda f:dict(trig=f<18))
    assert read('x',2)==48 and read('y',2)==496
    n=len(a.xdl_writes)
    a.run_frames(100)
    assert (len(a.xdl_writes)-n)//3 >= (58 if pal else 48)
    assert any(any(frame[i]&15 for i in (1,3,5,7)) for frame in a.pokey_log)
    a.run_frames(8,lambda _:dict(trig=1,stick=7))
    assert read('y',2)<496 and read('x',2)>48
    print('Boot, jump, music and frame pacing passed', 'PAL' if pal else 'NTSC',hex(page))
    if not extended: return
    a.set_input()
    tick_boundary()
    # Exercise the same reserve through the keyboard IRQ queue and each
    # joystick input. Stay airborne so landing cannot restore the target.
    for control in ('space','port1-pot0','port1-pot1','port2-fire'):
        a.set_input()
        tick_boundary()
        put('x',80,2); put('y',480,2); put('dy',0,2)
        put('reserves',2); put('target',210,2); put('stamina',21)
        if control=='space':
            head=ram[labels['.kb_head']]
            ram[labels['.kb_ring']+head]=0x21
            ram[labels['.kb_head']]=(head+1)&7
        elif control=='port2-fire':
            ram[0x285]=0
        else:
            ram[0x270+int(control[-1])]=0
        tick_boundary()
        assert read('reserves')==1 and read('target',2)==560, (control,read('target',2),read('reserves'),read('buttons'))
        put('target',210,2)
        tick_boundary()
        assert read('reserves')==1, control
    a.set_input()
    put('reserves',0)
    print('Space, port 1 extra fire lines and port 2 primary fire passed')
    tilemap=np.frombuffer((root/'build/tiles.bin').read_bytes(),dtype=np.uint8).reshape(64,128)
    gfx=a.vram[0x20000:0x24000].reshape(16,8,16,8).transpose(0,2,1,3).reshape(256,8,8).copy()
    gfx[0]=0
    remap=np.arange(256)
    for l,r in [(11,12),(29,45),(30,46)]:remap[l],remap[r]=r,l
    for stage in range(7):
        if stage:
            put('x',48+(stage-1)*128,2);put('y',5,2);put('dy',0,2)
            tick_boundary()
        assert read('stage')==stage
        tiles=tilemap[:,stage*16:stage*16+16]
        for bank in range(4,6 if stage>=3 else 5):
            ids=remap[tiles] if bank==5 else tiles
            expected=gfx[ids].transpose(0,2,1,3).reshape(512,128)
            actual=a.vram[bank<<16:(bank+1)<<16].reshape(512,128)
            np.testing.assert_array_equal(actual,expected)
        # Start next to a known tile in each terrain, then use normal updates.
        wall_cases={2:(45,2,'ice'),4:(79,4,'magma'),5:(86,8,'obsidian')}
        if stage in wall_cases:
            tx,ty,kind=wall_cases[stage]
            put('x',tx*8-8,2)
            put('y',ty*8,2)
            put('dx',0,2)
            put('dy',0,2)
            for field in ('face','xf','yf','climbing','ice_time','ground','held','down_ticks'):
                put(field,0)
            put('target',560,2)
            put('stamina',56)
            tick_boundary()
            assert bool(read('climbing'))==(kind!='obsidian')
            if kind=='ice':
                for _ in range(20): tick_boundary()
                assert read('y',2)>ty*8
            if kind=='magma':
                assert read('target',2)<560
                previous=read('reserves')
                a.set_input(dash=1)
                tick_boundary()
                assert previous and read('reserves')==previous-1
                assert read('target',2)==10*read('capacity')
                a.set_input()
        if stage<6:
            for i in (stage,6+stage*2,7+stage*2):
                for coord in ('x','y'):
                    base=labels['._coin_'+coord]+i*2
                    put(coord,int.from_bytes(ram[base:base+2],'little'),2)
                tick_boundary()
                assert ram[labels['._collected']+i]==1
    assert read('ncoins')==18 and read('capacity')==140 and read('reserves')==3
    put('cam',8,2);put('x',826,2);put('y',47,2);put('dx',0,2);put('dy',0,2);put('ground',0)
    tick_boundary()
    assert read('won') and read('flag_sprite')==62
    time=read('seconds',2)
    a.run_frames(85)
    assert read('flag_y')==32 and read('seconds',2)==time
    a.screenshot(root/'build/summit-pickups.png')
    print('Terrain images, ice, magma, obsidian, reserves, 18 pickups and summit results passed')

def playthrough():
    """Replay controller inputs through the normal joystick and VBI entry points."""
    packed=(root/'tools/summit.rle').read_bytes()
    route=[0,16]
    for count,mask in zip(packed[::2],packed[1::2]):
        route.extend([mask]*count)
    a=Atari(root/'alpine-ascent.xex')
    a.boot()
    cpu=a.cpu
    read_input=labels['.read_input']
    ram=a.mem.ram
    index=0
    last_stage=-1
    while a.frame<22000:
        if cpu.pc==read_input:
            mask=route[index] if index<len(route) else 0
            a.set_input(stick=15^(mask&15),trig=bool(mask&16),dash=bool(mask&32))
            index+=1
            stage=ram[labels['._stage']]
            if stage!=last_stage:
                print('Playthrough section',stage+1,'at tick',index-1,flush=True)
                last_stage=stage
            if ram[labels['._won']]:
                while int.from_bytes(ram[labels['._cam']:labels['._cam']+2],'little')>8:
                    a.run_frames(10)
                a.run_frames(5)
                a.screenshot(root/'build/summit.png')
                print('Summit reached through joystick input after',index-3,'game ticks')
                return
            assert index<=len(route)+2, 'route ended below the summit'
        if cpu.processorCycles>=a.next_frame:
            a.next_frame+=32760
            a.vblank()
        a.step()
    raise AssertionError('playthrough timed out')

if __name__=='__main__':
    check(True,0xd6,True)
    check(False,0xd7,False)

    if '--playthrough' in sys.argv: playthrough()

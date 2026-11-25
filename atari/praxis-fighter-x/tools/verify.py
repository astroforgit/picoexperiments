"""Run gameplay and saturation checks on the repository's 6502/VBXE model."""
from pathlib import Path
import sys
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root.parent/'lair/tools'))
import emu

def check(page, hz, capture=None):
    emu.FRAME_CYCLES=32760 if hz==50 else 27200
    machine=emu.Atari(root/'praxis.xex',pal=hz==50,vbxe_page=page)
    labels=emu.load_labels(root/'praxis.lab')
    ram=machine.mem.ram
    def val(name):
        return ram[labels[name.upper()]]
    def setval(name,*values):
        pos=labels[name.upper()]
        ram[pos:pos+len(values)]=bytes(values)
    # Model the OS paddle shadows used by Celeste. Exercise both polarities on each pin.
    idle=(228,1) if hz==50 else (1,228)
    def frames(n,pot=0,**keys):
        def input_sample(_):
            for i,level in enumerate(idle):
                ram[0x270+i]=229-level if pot & (1<<i) else level
            return keys
        machine.run_frames(n,input_sample)
    machine.boot()
    frames(4)
    assert val('mode')==0
    frames(2,trig=1)
    assert val('mode')==1
    frames(5,stick=7,trig=1)
    assert val('px')==74
    frames(20,stick=11,dash=1,trig=1)
    assert val('px')==54 and val('charge')==18
    frames(1)
    assert val('charge')==0
    for button in (1,2):
        frames(6,pot=button,trig=1)
        assert val('charge')==6
        frames(1,trig=1)
        assert val('charge')==0
        volley=val('volley')
        frames(22,pot=button,trig=1)
        assert val('volley')!=volley and val('charge')==18
        # Hand off to Shift without releasing the charged attack.
        frames(1,pot=button,dash=1,trig=1)
        frames(1,dash=1,trig=1)
        assert val('charge')==18
        # Put one durable target above the ship, outside the primary shots.
        setval('ehp',*([0]*11+[40]))
        ram[labels['ENX']+11]=val('px')+18
        ram[labels['ENY']+11]=val('py')-12
        ram[labels['ETYPE']+11]=2
        ram[labels['HITW']+11]=0
        frames(2,trig=1)
        assert val('charge')==0 and ram[labels['EHP']+11]==28
    frames(145,trig=1)
    assert machine.blits and machine.palette[1].any() and val('event')>0
    if capture:machine.screenshot(capture)
    # Seed all pools and keep their paths apart throughout the timing window.
    for key,value,n in [('ehp',90,12),('etype',1,12),('enx',20,12),('eny',30,12),
                        ('by',55,48),('bx',30,48),('bdx',0,48),('sy',119,12),
                        ('sx',92,12),('hitw',10,12),('hith',10,12),('hitx',5,12),('hity',5,12)]:
        setval(key,*([value]*n))
    # Exercise the cached impact art at full load and observe the palette cycle.
    setval('hitflash',*([3]*12))
    frames(2)
    assert val('hitflash')==1
    palette_before=machine.palette[1,17:21].copy()
    first=val('ticks')
    frames(8)
    assert (machine.palette[1,17:21]!=palette_before).any()
    frames(8)
    elapsed=(val('ticks')-first)%256
    print(f'{hz} Hz, VBXE at ${page:02x}00: {elapsed} updates in 16 saturated video frames')
    assert elapsed==16
    # Direct the next encounter to the final stage entry. Defeat it through the gun path.
    count=labels['EVENTCOUNT']
    setval('event',(count-1)&255,(count-1)>>8)
    setval('world',14,1)
    setval('ehp',*([0]*12))
    frames(4)
    boss=next(i for i in range(12) if ram[labels['ETYPE']+i]==11 and ram[labels['EHP']+i])
    ram[labels['EHP']+boss]=1
    setval('sy',ram[labels['ENY']+boss]+4)
    setval('sx',ram[labels['ENX']+boss])
    frames(3)
    assert val('mode')==3
    frames(2,trig=1)
    assert val('mode')==1 and val('lives')==3
    # Force one imminent, lethal collision and exercise the loss/restart loop.
    setval('lives',1)
    setval('by',val('py')-2)
    setval('bx',val('px'))
    setval('bdx',0)
    frames(4)
    assert val('mode')==2
    frames(2,trig=1)
    assert val('mode')==1 and val('lives')==3
    print('Input, focus, charge, wave spawn, boss, victory, death and restart passed.')

if __name__=='__main__':
    check(0xd6,50,sys.argv[1] if len(sys.argv)>1 else None)
    check(0xd7,60)

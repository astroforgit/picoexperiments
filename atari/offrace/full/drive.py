"""Run a complete race using only stick and trigger, including service stops."""
exec(open('check.py').read().split('run(15)')[0])
# Skip idle loops only. The driving, drawing and shop code runs normally.
from atari_emu import FRAME_CYCLES
def frames(n,stick=15,fire=0):
    a.set_input(stick=stick,trig=fire)
    for _ in range(n):
        while a.cpu.processorCycles<a.next_frame:
            pc=a.cpu.pc
            if (pc==L['VLOOP'] and a.cpu.a==r[20] or
                xl and pc==L['WAIT'] and (r[20]-v('began'))%256<2 or
                not xl and pc==L['WAIT_FRAME_W'] and a.cpu.a==r[20]):
                a.cpu.processorCycles=a.next_frame
                break
            if not xl and pc==L['BLIT_WAIT_W'] and a.blit_busy_until>a.cpu.processorCycles:
                a.cpu.processorCycles=min(a.blit_busy_until,a.next_frame)
                continue
            a.step()
        a.next_frame+=FRAME_CYCLES
        a.vblank()
run=frames
run(15)
press('dddf')
check(1)
press('fdf')
assert v('cash')==135
press('uufddf')
assert v('state')==1
stops=0
fills=set()
for t in range(7600 if xl else 3900):
    if xl and v('pitwindow'):fills.add(v('checkpoint'))
    if v('state')==2:break
    if r[0x22f] and r[0x230:0x232]==L['MENUDL'].to_bytes(2,'little'):
        run(10)
        show()
        assert v('page')==4
        stops+=1
        def select(n):
            press('d'*((n-v('choice'))%11)+'f')
        if v('free') or v('fuel')==0:select(6)
        for k in range(6):
            if r[L['DAMAGE']+k]>=9:
                select(k if v('free') else 7)
        select(9)
        run(6)
        continue
    pos=int.from_bytes(r[L['DIST']:L['DIST']+3],'little')
    lane=v('hazardlane')//16 if xl else r[L['LANES']+((pos>>11)&31)]//16
    target=50 if lane>=2 else 206
    if xl and v('place')>1 and (v('following') or v('alongside')):
        target=54 if v('rivalx')>=128 else 202
    elif not xl and v('place')>1 and r[L['LEAD']+1]>=11:
        rival=160 if v('place')%2 else 96
        if abs(target-rival)<40:target=128
    x=v('truckx')
    run(2,7 if x<target-3 else 11 if x>target+3 else 15,1)
    if t%500==0:print(t,pos,v('place'),v('fuel'),flush=True)
run(12)
show()
assert v('state')==2 and v('page')==6
if xl:assert fills=={32,48,64},fills
else:assert stops>=3
press('fff')
press('f')
assert v('state')==1 and v('fuel')==75
print('Full race and replay PASS')

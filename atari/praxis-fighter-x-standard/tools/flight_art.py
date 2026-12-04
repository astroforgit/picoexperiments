"""Bake pixel hulls and smooth bullet motion into cheap Atari lookup tables."""
from pathlib import Path
from math import sin, cos, tau, atan2

root = Path(__file__).resolve().parents[1]
# Each digit is empty space, hull, or cockpit/engine trim.
hulls = {
    "lance": [
        "00011000","00011000","00022000","00022000","00122100","00111100",
        "00122100","01122110","01111110","11011011","10011001","10022001",
        "00011000","00022000"],
    "manta": [
        "00000000","00011000","00022000","00122100","00111100","01111110",
        "01211210","11222211","11111111","12111121","11011011","10022001",
        "00000000","00000000"],
}
with (root/'flight-data.asm').open('w') as f:
    def table(name, values):
        print(name,file=f)
        for i in range(0,len(values),16):
            print(" dta "+",".join(str(v%256) for v in values[i:i+16]),file=f)
    for name,rows in hulls.items():
        for bank in (-1,0,1):
            hull, trim = [], []
            for y,row in enumerate(rows):
                points = [(x+bank*(y<6),v) for x,v in enumerate(row) if v!='0']
                hull.append(sum(128>>x for x,v in points if 0<=x<8))
                trim.append(sum(128>>x for x,v in points if v=='2' and 0<=x<8))
            table(name+('_left','_centre','_right')[bank+1],hull+trim)
    for name,fn,amplitude,speed in [('slow',sin,13,1),('fast',cos,11,3)]:
        pos=[round(amplitude*fn(tau*i/64)) for i in range(64)]
        table(name+'_offset',pos)
        table(name+'_step',[pos[(i+speed)%64]-pos[i] for i in range(64)])
    table('wing_swing',[round(7*sin(tau*i/16)) for i in range(16)])
    table('gate_curve',[round(7.5*(1-cos(tau*i/19))) for i in range(20)])

# A preset selects one trajectory byte for each four ticks of flight.
# Low five bits offset the launch heading. High bits select the speed.
with (root/'preset-data.asm').open('w') as f:
    print(' org $8a00',file=f)
    for axis,fn in [('dx',cos),('dy',sin)]:
        table('spoke_'+axis,[
            round((t+1)*speed*fn(d*tau/32))-round(t*speed*fn(d*tau/32))
            for speed in (1.8,2.8) for d in range(32) for t in range(4)])
    print(' ert *>$8c00\n org $8e00',file=f)
    for name in ('spiral','flower','fan','rings','delay','vortex'):
        motion=[]
        for age in range(0,256,4):
            bend,speed=0,0
            if name=='flower':
                bend,speed=age//12,32 if age>=32 else 0
            elif name=='fan':
                speed=128
            elif name=='rings':
                bend=round(2*sin(age*0.12))
                speed=32 if age<16 else 0
            elif name=='delay':
                speed=64 if age<36 else 0 if age<48 else 128
            elif name=='vortex':
                bend,speed=-(age//10),32 if age<20 else 0 if age<56 else 128
            motion.append((bend&31)|speed)
        table('motion_'+name,motion)
    table('fan_angle',[round(atan2(16*y+8,8*x+4)*32/tau)
                       for y in range(8) for x in range(16)])
    print(' ert *>$9000',file=f)

# Two four-scanline strokes per character row. Each scanline is one ANTIC pixel wide.
with (root/'trace-data.asm').open('w') as f:
    print(' org $8980',file=f)
    table('trace_masks',[0xc0 >> (2*max(0,min(3,x+slope*(row-1))))
                         for slope in (-1,0,1) for x in range(4) for row in range(4)])
    print(' ert *>$8a00\n org $8d80',file=f)
    def path_x(y):
        return 64+round(55*sin(tau*y/128))
    table('trace_path',[path_x(y) for y in range(128)])
    print(' ert *>$8e00',file=f)

    print(' org $6080\ntrace_shape',file=f)
    for base in range(0,128,16):
        offsets=[]
        for phase in range(base,base+16):
            x,prev=path_x(phase),path_x(phase-1)
            slope=(x>prev)-(x<prev)
            offsets.append(4*(1+slope)+(x&3))
        print(' dta '+','.join('first_dynamic+'+str(v) for v in offsets),file=f)
    print(' org $9280',file=f)
    table('trace_half',[12 if (y*3//4)&4 else 0 for y in range(128)])

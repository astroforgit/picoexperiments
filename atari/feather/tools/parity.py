"""Cross-check rendered terrain and actual tick-by-tick joystick replays."""
import json
import sys
from pathlib import Path
import numpy as np
from verify import Atari, ROOT, ROOMS, ROUTE

def machine(target,pal):
    a=Atari(ROOT/('feather-'+target+'.xex'),pal=pal)
    a.boot()
    labels={n[2:]:int(v,16) for _,v,n in map(str.split,(ROOT/'build'/(target+'.lab')).read_text().splitlines()) if n.startswith('._')}
    def read(name,size=1):
        p=labels[name]
        return int.from_bytes(a.mem.ram[p:p+size],'little',signed=size==2)
    def write(name,n,size=1):
        p=labels[name];a.mem.ram[p:p+size]=n.to_bytes(size,'little',signed=n<0)
    def call(name):a.call(labels[name])
    a.run_frames(70)
    return a,labels,read,write,call

def replay(target,pal):
    a,labels,read,_,_=machine(target,pal)
    a.set_input(trig=1);a.run_frames(12);a.set_input();a.run_frames(65)
    assert read('scene')==1
    # Short tap, full hold, then the ordinary running route to the first exit.
    keys=[16]+[0]*44+[16]*30+[0]*16+[k for k in ROUTE for _ in range(4)]+[0]*30
    start=read('input_head')
    samples=[];original=a.step
    pos=['x','y','vx','vy','xf','yf']
    def step():
        if a.cpu.pc==labels['play_tick']:
            samples.append((read('buttons'),read('stage'),*(read(k,2) for k in pos)))
        original()
    a.step=step
    for _ in range(900):
        index=(read('input_head')-start)&255
        if index>=len(keys):break
        k=keys[index];a.set_input(stick=15^(k&15),trig=bool(k&16));a.run_frames(1)
    first=next(i for i,s in enumerate(samples) if s[0]&16)
    samples=samples[first:]
    # Room-loading time is independent of play. Stop at the first successful exit.
    end=next(i for i,s in enumerate(samples) if s[1]==1)
    return samples[:end],min(s[3] for s in samples[:45]),min(s[3] for s in samples[45:91])

def offsets(size):
    return [-((128-size)//16)*8] if size<128 else sorted(set(range(0,size-127,32))|{size-128})

def backgrounds():
    stock=machine('standard',True);vb=machine('vbxe',True)
    lut=np.array([0,1,1,2,2,1,3,3,2,2,3,0,3,1,3,3,0],dtype=np.uint8)
    views=0;spinning=0
    for stage,room in enumerate(ROOMS):
        for a,l,read,write,call in (stock,vb):
            write('stage',stage);call('reset_room')
        for cy in offsets(int(room['h'])*8):
            for cx in offsets(int(room['w'])*8):
                for a,l,read,write,call in (stock,vb):
                    write('camx',cx,2);write('camy',cy,2);call('backdrop')
                phases=[]
                for phase in range(2):
                    start=0xc000+phase*0x2800
                    packed=np.frombuffer(stock[0].mem.ram,dtype=np.uint8,count=4096,offset=start)
                    unpacked=((packed[:,None]>>np.array([6,4,2,0]))&3).reshape(128,128)
                    begin=0x30000+phase*16384
                    color=vb[0].vram[begin:begin+16384].reshape(128,128)
                    assert np.array_equal(unpacked,lut[color]),(stage+1,cx,cy,phase,np.count_nonzero(unpacked!=lut[color]))
                    phases.append(bytes(color))
                spinning+=phases[0]!=phases[1];views+=1
    print('Matched terrain pixel-for-pixel after palette conversion:',views,'camera views, both blade phases;',spinning,'views show fixed blades spinning.',flush=True)

if __name__=='__main__':
    if 'terrain' in sys.argv:backgrounds()
    else:
        for pal in (True,False):
            stock,short,long=replay('standard',pal)
            vb,_,_=replay('vbxe',pal)
            assert stock==vb,(len(stock),len(vb),next(((i,s,v) for i,(s,v) in enumerate(zip(stock,vb)) if s!=v),None))
            print('PAL' if pal else 'NTSC',len(stock),'identical ticks through the exit. Short / held jump heights:',120-short,120-long,flush=True)

"""Run from full with python3 standard/opening_test.py."""
from pathlib import Path
import sys
sys.path[:0]=['../../slick/tools','tools']
from atari_emu import Atari,load_labels
base=Path('standard')
from xe_machine import XE
class Intro:
    lines=0
    def step(self):
        if self.cpu.pc==labels['INTROHOLD']:
            self.lines+=1
            if self.lines==1:
                r=self.mem.ram
                assert r[0x22f]==r[0xd400]==34
                assert r[0x230:0x232]==bytes([0,112])
                assert r[0x5000:0x5fa0]+r[0x6000:0x6fa0]==(base/'build/opening').read_bytes()
                assert r[0x7000:0x70d5]==bytes([112,112,78,0,80]+[14]*86+[15]*13+[79,0,96]+[15]*99+[48,66,213,112,65,0,112])
            if self.lines==skip:self.set_input(trig=1)
        super().step()
for edition,model,lab in [('xl',Atari,'game'),('xe',XE,'xe')]:
  labels=load_labels(base/f'build/{lab}.lab')
  class Machine(Intro,model):pass
  for skip in [500,100000]:
    a=Machine(base/f'offrace-{edition}.xex')
    a.boot()
    assert a.lines==skip
    assert a.mem.ram[0x22f]==0
    a.run_frames(18)
    a.set_input()
    a.run_frames(5)
    assert a.mem.ram[labels['PAGE']]==a.mem.ram[labels['CHOICE']]==0
    assert a.mem.ram[labels['LASTPAD']]==15
    print('PASS',edition,a.lines,'scanlines, garage ready')

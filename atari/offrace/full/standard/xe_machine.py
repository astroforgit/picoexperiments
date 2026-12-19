"""Model 130XE CPU bank selection. Video remains in main RAM."""
from atari_emu import Atari,Mem
class Extended(Mem):
    def __init__(self,a):
        super().__init__(a)
        self.banks=[bytearray(16384) for _ in range(4)]
    def __getitem__(self,addr):
        if 0x4000<=addr<0x8000 and not self.ram[0xd301]&16:
            return self.banks[self.ram[0xd301]>>2&3][addr-0x4000]
        return super().__getitem__(addr)
    def __setitem__(self,addr,value):
        if 0x4000<=addr<0x8000 and not self.ram[0xd301]&16:
            self.banks[self.ram[0xd301]>>2&3][addr-0x4000]=value
        else:super().__setitem__(addr,value)
class XE(Atari):
    def __init__(self,path):
        super().__init__(path)
        mem=Extended(self)
        mem.ram=self.mem.ram
        self.mem=self.cpu.memory=mem

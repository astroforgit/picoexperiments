"""Run from this directory. Exercise the built cartridge, including bank changes."""
import unittest,struct
from py65.devices.mpu6502 import MPU
from make_cart import HERE,ROOT,build,kult,parts

def call(c,start,stop=0x200):
    c.pc=start
    if stop==0x200:c.stPushWord(stop-1)
    begin=c.processorCycles
    for _ in range(50000):
        if c.pc==stop:return c.processorCycles-begin
        c.step()
    raise AssertionError(hex(c.pc))

class Cart(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        car,cls.ram=build()
        cls.rom=car[16:]
        assert car==(HERE/'Into-the-Dark-1MB.car').read_bytes()
        assert cls.rom==(HERE/'Into-the-Dark-1MB.rom').read_bytes()
        assert len(cls.rom)==1048576
        assert struct.unpack('>4sIII',car[:16])==(b'CART',32,sum(cls.rom),0)
        cls.base=kult((ROOT/'kult-diabolic-nointro.xex').read_bytes())[0]

    def test_boot_paths(self):
        for story in (False,True):
            # Emulate actual power-on code with Fire held or Esc, advancing
            # RTCLOK and swapping the bank window after each STA $D500.
            c=MPU(memory=[0]*65536);m=c.memory
            m[0x8000:0xc000]=self.rom[-0x4000:]
            m[0xd01f]=5 if story else 7
            m[0x284]=1 if story else 0
            m[0x2fc]=28 if story else 255
            c.pc=m[0xbffa]+m[0xbffb]*256
            seen=[]
            for _ in range(900000):
                if c.pc==0x7fee:break
                switch=m[c.pc:c.pc+3]==[0x8d,0,0xd5]
                c.step()
                if switch:
                    bank=m[0xd500];seen.append(bank)
                    start=bank*16384
                    m[0x8000:0xc000]=bytes(16384) if bank==128 else self.rom[start:start+16384]
                m[20]=(c.processorCycles//25000)&255
            self.assertEqual(c.pc,0x7fee)
            self.assertEqual(seen,[0]+([4,5,6,7] if story else [8])+[1,2,3,128])
            for lo,hi in [(0x300,0x8000),(0xc000,0xd000),(0xd800,65536)]:
                self.assertEqual(bytes(m[lo:hi]),self.ram[lo:hi])

    def test_stars(self):
        a,b=[MPU(memory=list(r)) for r in (self.base,self.ram)]
        old=new=0
        for i in range(560):
            old+=call(a,0x4074,0x40e1)
            new+=call(b,0x4074,0x40e1)
            self.assertEqual(a.memory[0x3400:0x3700],b.memory[0x3400:0x3700])
            self.assertEqual(a.memory[0x3800:0x3aa8],b.memory[0x3800:0x3aa8])
        print('Star update cycles over 560 steps:',old,new,round(100*(1-new/old),1),'% saved')
        self.assertLess(new,.8*old)

    def test_motion(self):
        for pat in range(4):
            c=MPU(memory=list(self.ram));m=c.memory
            m[0x2d20]=m[0x2d21]=m[0x4e75]=0
            m[0xfb8a]=[6,1,2,4][pat]
            samples=set()
            for i in range(256):
                call(c,0x3c33)
                self.assertEqual(m[0x2d05],pat)
                self.assertTrue(all(v<=112 for v in m[0x746a:0x7472]))
                samples.add(bytes(m[0x7462:0x7472]))
            if pat==2:
                self.assertEqual(len(samples),14)
                self.assertEqual({v[8] for v in samples},set(range(14)))
                self.assertTrue(all(v[8]+v[-1]==112 for v in samples))
            elif pat:self.assertGreater(len(samples),40)

    def test_wave_map(self):
        import json
        rows=json.loads((HERE/'formations.json').read_text())
        c=MPU(memory=list(self.ram));m=c.memory
        for sector,row in enumerate(rows):
            for i,ch in enumerate(row):
                m[0x4e75]=sector;m[0xfb8a]=i+1;m[0x2d21]=0
                call(c,0x2800)
                self.assertEqual(m[0x2d05],'AOGS'.index(ch.replace('-','A')))

    def volley(self,pat,y=48,level=1,x=100):
        c=MPU(memory=list(self.ram));m=c.memory
        m[0xc0e9]=level;m[0x2d05]=pat
        m[0x2d03]=16;m[0x2d04]=0
        m[0x74e0:0x74e8]=[0]*8
        m[0x74e5]=16;m[0x7467]=x;m[0x746f]=y
        m[0x2d20]=m[0xfd04]=m[0x7444]=m[0x7446]=m[0x2d94]=0
        m[0xe957]=12;m[0xe958]=48
        call(c,0x417b)
        return c

    def test_patterns(self):
        for p in range(4):
            self.assertFalse(any(self.volley(p,level=0).memory[0x2d10:0x2d14]))
            self.assertFalse(any(self.volley(p,x=63).memory[0x2d10:0x2d14]))
        a=self.volley(1).memory
        self.assertEqual(a[0x2d10:0x2d14],[0,1,1,1])
        self.assertEqual(a[0x2d1d:0x2d20],[254,2,0])
        for y,dy in [(0,5),(112,251)]:
            c=self.volley(2,y);call(c,0x417b)
            self.assertEqual(c.memory[0x2d1f],dy)
            self.assertEqual(c.memory[0x2d13],1)
        c=self.volley(3);m=c.memory
        m[0x2d94]=1
        before=m[0x2d07:0x2d20]
        for _ in range(4):call(c,0x417b)
        self.assertEqual(m[0x2d07:0x2d20],before)
        m[0x2d94]=0;m[0xe958]=112
        for _ in range(5):call(c,0x417b)
        self.assertEqual(m[0x2d1f],3)
        m[0xe958]=0
        for _ in range(6):call(c,0x417b)
        self.assertEqual(m[0x2d1f],3)

if __name__=='__main__':unittest.main()

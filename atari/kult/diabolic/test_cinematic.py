"""Run the actual XEX INIT code and compare all ANTIC pixels to the source."""
import unittest
from py65.devices.mpu6502 import MPU
from cinematic import ROOT,build,frame,N
from test_intro import segments

class Cinematic(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.xex=build()
    def replay(self,skip=False):
        game=(ROOT/'kult-diabolic-nointro.xex').read_bytes()
        self.assertTrue(self.xex.endswith(game))
        c=MPU()
        m=c.memory
        m[0x284]=1
        m[0x2fc]=255
        m[0xf0:0xf4]=[11,22,33,44]
        seen=0
        for address,data in segments(self.xex[:-len(game)]):
            if address!=0x2e2:
                self.assertLessEqual(address+len(data),0xbb00)
                m[address:address+len(data)]=data
                continue
            c.pc=int.from_bytes(data,'little')
            c.stPushWord(0x1ff)
            deadline=c.processorCycles+5000000
            while c.pc!=0x200:
                if c.processorCycles>deadline:self.fail('hung INIT')
                # 25k available CPU cycles per PAL frame after display DMA.
                m[0x14]=(c.processorCycles//25000)&255
                if skip and seen==3:m[0x284]=0
                write=m[c.pc:c.pc+3]==[0x8d,0x31,0x02]
                c.step()
                if write:
                    dl=m[0x231]*256+m[0x230]
                    self.assertEqual(dl,0x7200+256*(seen%2))
                    p=dl+5
                    raw=bytearray()
                    while m[p]&15==15:
                        if m[p]&64:
                            src=m[p+1]+256*m[p+2]
                            p+=2
                        self.assertEqual(src//4096,(src+39)//4096)
                        raw.extend(m[src:src+40])
                        src+=40
                        p+=1
                    self.assertEqual(m[p:p+3],[65,0,dl>>8])
                    self.assertEqual(bytes(raw),frame(seen).tobytes(),seen)
                    seen+=1
            self.assertEqual(m[0xf0:0xf4],[11,22,33,44])
        self.assertEqual(seen,3 if skip else N)
        self.assertEqual(m[0x22f],0)
    def test_play(self):self.replay()
    def test_skip(self):self.replay(True)

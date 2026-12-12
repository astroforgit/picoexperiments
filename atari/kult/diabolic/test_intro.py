"""Illustrated intro (intro.asm, intro_assets.py): XEX layout and the real 6502 wait logic."""
import struct,unittest
from pathlib import Path
from py65.devices.mpu6502 import MPU
import intro_assets as ia
from build import kult
ROOT=Path(__file__).resolve().parent
def segments(data):
    assert data[:2]==b'\xff\xff';pos=2;out=[]
    while pos<len(data):
        if data[pos:pos+2]==b'\xff\xff':pos+=2;continue
        start,end=struct.unpack_from('<HH',data,pos);pos+=4
        out.append((start,data[pos:pos+end-start+1]));pos+=end-start+1
    return out
class Intro(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.full=(ROOT/'kult-diabolic.xex').read_bytes();cls.game=(ROOT/'kult-diabolic-nointro.xex').read_bytes()
        cls.code=(ROOT/'intro.bin').read_bytes()
    def test_release_file_is_intro_then_unchanged_game(self):
        intro=ia.build(self.code)
        self.assertEqual(self.full,intro+self.game)
        segs=segments(intro)
        inits=[struct.unpack('<H',d)[0] for a,d in segs if a==0x2e2]
        self.assertEqual(inits,[0x7000]+[0x7003]*8+[0x7006])
        pictures=[(a,len(d)) for a,d in segs if a in ia.BUFFERS]
        self.assertEqual(pictures,[(ia.BUFFERS[k%2],6416) for k in range(8)])
        for a,d in segs:
            if a!=0x2e2:self.assertTrue(0x2400<=a and a+len(d)<=0xbb00) # inside the game's first segment
        # The game overwrites all intro memory: replays match except the INIT vector.
        a,b=kult(self.full)[0],kult(self.game)[0]
        self.assertEqual([i for i in range(65536) if a[i]!=b[i]],[0x2e2,0x2e3])
    def test_display_lists_and_buffers_respect_antic_limits(self):
        for buffer,dl in zip(ia.BUFFERS,(ia.DL_A,ia.DL_B)):
            data=ia.display_list(buffer,dl)
            self.assertEqual(dl//1024,(dl+len(data)-1)//1024)
            self.assertEqual(data[-2:],struct.pack('<H',dl))
            pos=lines=0
            while data[pos]!=0x41:
                op=data[pos];pos+=3 if op&0x40 and op&15 else 1
                lines+=8 if op==0x70 else 1 if op&15==15 else 8
            self.assertEqual(lines,24+160+32)
            for start,rows in ((buffer,102),(buffer+0x1000,58)):
                self.assertEqual(start//4096,(start+rows*40-1)//4096)
        self.assertEqual(len(ia.captions()),8*160)
    def cpu(self):
        c=MPU(memory=[0]*65536);m=c.memory
        m[0x7000:0x7000+len(self.code)]=list(self.code)
        m[0x2fc]=0xff;m[0x284]=1;m[0x278]=15
        return c
    def call(self,c,pc,frames=None,limit=400000):
        c.pc=pc;c.stPushWord(0x1ff);steps=0
        while c.pc!=0x200:
            c.step();steps+=1
            if frames and steps%300==0:frames(c)
            if steps>limit:return False
        return True
    def tick(self,c):
        m=c.memory;t=(m[0x13]<<8|m[0x14])+1;m[0x13],m[0x14]=t>>8&255,t&255
    def test_timer_wraps_across_16_bit_clock(self):
        c=self.cpu();m=c.memory
        self.call(c,0x7000)
        m[0x13:0x15]=[255,250]
        self.call(c,0x7003)
        self.assertTrue(self.call(c,0x7003,frames=self.tick))
        elapsed=((m[0x13]<<8|m[0x14])-0xfffa)&0xffff
        self.assertIn(elapsed,(350,351))
    def test_skip_with_joystick_requires_neutral(self):
        c=self.cpu();m=c.memory;m[0x278]=7
        self.call(c,0x7000);self.call(c,0x7003)
        def steer(cpu):
            self.tick(cpu)
            frame=m[0x14]
            if frame==4:m[0x278]=15
            if frame==6:m[0x278]=6  # diagonal must not skip
            if frame==9:m[0x278]=7
        self.assertTrue(self.call(c,0x7003,frames=steer,limit=5000))
        self.assertEqual(m[0x14],9)
        m[0x278]=15
        for _ in range(6):self.assertTrue(self.call(c,0x7003,limit=500))
        self.assertTrue(self.call(c,0x7006,limit=500))
        self.assertEqual(m[0x22f],0)
    def test_first_picture_then_timer_fire_keys_and_escape(self):
        c=self.cpu();m=c.memory;self.call(c,0x7000)
        self.assertEqual(m[0x22f],0)
        self.call(c,0x7003) # first picture: no wait
        self.assertEqual((m[0x230],m[0x231],m[0x22f]),(0x40,0x77,0x22))
        self.assertEqual(m[0x7740+168:0x7740+170],[0x00,0x72])
        self.assertTrue(self.call(c,0x7003,frames=self.tick)) # waits 7 s, then picture 2
        self.assertGreaterEqual(m[0x13]<<8|m[0x14],350)
        self.assertEqual((m[0x230],m[0x231]),(0x00,0x78));self.assertEqual(m[0x7800+168:0x7800+170],[0xa0,0x72])
        self.assertEqual(m[0x2fc],0xff)
        # A fire button already held when the intro starts must be released first.
        c=self.cpu();m=c.memory;m[0x284]=0;self.call(c,0x7000);self.call(c,0x7003)
        self.assertFalse(self.call(c,0x7003,limit=20000))
        m[0x284]=1;self.call(c,0x7003,limit=300) # released (still waiting)
        m[0x284]=0;self.assertTrue(self.call(c,0x7003,limit=20000)) # new press: next picture
        m[0x284]=1
        for code,label in ((0x0c,'Return'),(0x21,'Space')):
            m[0x2fc]=code;self.assertTrue(self.call(c,0x7003,limit=20000),label);self.assertEqual(m[0x2fc],0xff)
        m[0x2fc]=0x1c;self.assertTrue(self.call(c,0x7003,limit=20000)) # Esc
        self.assertTrue(self.call(c,0x7003,limit=20000)) # no more waiting
        self.assertTrue(self.call(c,0x7006,limit=20000));self.assertEqual(m[0x22f],0)
if __name__=='__main__':unittest.main()

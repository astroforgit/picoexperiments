"""High-score menu page, game-over qualification, table insert and name entry (real 6502 code)."""
import unittest
from pathlib import Path
from py65.devices.mpu6502 import MPU
from build import kult
from title_assets import ALPHABET,HIGH_SCORES
ROOT=Path(__file__).resolve().parent
TABLE=0xC309
class Scores(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.ram=kult((ROOT/'kult-diabolic.xex').read_bytes())[0]
    def setUp(self):
        self.c=MPU(memory=list(self.ram));m=self.c.memory
        m[0xd010]=1;m[0xd300]=255;m[0xd20f]=7
    def call(self,pc,stops=(0x200,)):
        self.c.pc=pc;self.c.stPushWord(0x1ff)
        for _ in range(400000):
            if self.c.pc in stops:return self.c.pc
            self.c.step()
        self.fail(f'no return: {self.c.pc:04x}')
    def text(self,row,col,length):
        """Read title-font glyphs back from the 32-byte-wide title bitmap."""
        m=self.c.memory;font=[bytes(m[0xd800+i*8:0xd808+i*8]) for i in range(len(ALPHABET))];out=''
        for i in range(length):
            cell=bytes(m[0x8000+row*256+col+i+y*32] for y in range(8))
            inverse=bytes(b^255 for b in cell)
            out+=ALPHABET[font.index(cell)] if cell in font else ALPHABET[font.index(inverse)].lower() if inverse in font else '?'
        return out
    def table(self):
        m=self.c.memory;rows=[]
        for i in range(5):
            e=m[TABLE+i*14:TABLE+i*14+14]
            rows.append((''.join(ALPHABET[c] for c in e[:10]).rstrip(),int(''.join(f'{b:02x}' for b in e[10:14]))))
        return rows
    def game_over(self,score,entry=0xc160):
        m=self.c.memory;digits=f'{score:08d}'
        for i in range(4):m[0x4e7f-i]=int(digits[i*2:i*2+2],16)
        return self.call(entry,stops=(0xe460,0xe463,0xe478))
    def key(self,code):
        m=self.c.memory;m[0xd20f]=7;self.call(0xe466) # release first
        m[0xd20f]=3;m[0xd209]=code;self.call(0xe466);m[0xd20f]=7
    def stick(self,bits=0,fire=False):
        m=self.c.memory;m[0xd300]=255;m[0xd010]=1;self.call(0xe466)
        m[0xd300]=255^bits;m[0xd010]=0 if fire else 1;self.call(0xe466)
        m[0xd300]=255;m[0xd010]=1
    def test_initial_table_and_menu_page(self):
        self.assertEqual(self.table(),[(n,s) for n,s in HIGH_SCORES])
        m=self.c.memory
        for _ in range(3):m[0xc0e3]=0;m[0xc0e7]=2;self.call(0xe466)
        self.assertEqual(m[0xc0e1],3)
        self.call(0xe469);self.assertEqual(self.text(19,1,10),'high score') # highlighted
        m[0xc0e3]=0;m[0xc0e7]=3;self.call(0xe466);self.assertEqual(m[0xc0e2],3)
        self.assertEqual(self.text(10,10,11),'HIGH SCORES')
        self.assertEqual(self.text(12,5,21),'1 ATARITECA      3552')
        self.assertEqual(self.text(16,5,21),'5 LENIWIEC       1000')
        m[0xc0e3]=0;m[0xc0e7]=3;self.call(0xe466);self.assertEqual(m[0xc0e2],0) # BACK
    def test_low_score_returns_to_menu_and_credits(self):
        self.assertEqual(self.game_over(999),0xe460)
        self.assertEqual(self.game_over(1000),0xe460) # a tie does not displace
        self.assertEqual(self.game_over(500,entry=0xc1ac),0xe463)
        self.assertEqual(self.table(),[(n,s) for n,s in HIGH_SCORES])
    def test_qualifying_scores_insert_and_shift(self):
        self.assertEqual(self.game_over(2600),0xe478)
        self.assertEqual(self.c.a,4)
        self.assertEqual(self.table(),[('ATARITECA',3552),('',2600),('ZBYTI',2500),('ASTROFOR',2000),('GENERAL',1500)])
        self.setUp();self.assertEqual(self.game_over(12345678,entry=0xc1ac),0xe478)
        self.assertEqual(self.table()[0],('',12345678));self.assertEqual(self.table()[4],('GENERAL',1500))
        self.setUp();self.game_over(1001);self.assertEqual(self.table()[4],('',1001))
    def enter_name_page(self,score=2600):
        m=self.c.memory;self.game_over(score)
        m[0xc0e2]=4;m[0xc0e1]=0;m[0xc0e3]=1;self.call(0xe469)
    def test_name_page_keyboard_and_joystick(self):
        self.enter_name_page()
        m=self.c.memory
        self.assertEqual(self.text(10,9,14),'NEW HIGH SCORE')
        self.assertEqual(self.text(12,12,8),'    2600')
        self.assertEqual(self.text(14,11,2),'  ') # empty name
        self.assertEqual(self.c.memory[0x8e00+11],255) # cursor block on the first letter
        for code in (0x17,0x2a,0x16):self.key(code) # Z E X
        self.key(0x34) # Delete: back to X and clear it
        self.key(0x23) # N
        self.assertEqual(self.text(14,11,3),'ZEN')
        self.stick(1) # up on the fourth letter: A
        self.stick(2);self.stick(2) # down twice: space, then Z
        self.stick(8);self.stick(4) # right, left
        self.assertEqual(self.table()[1][0],'ZENZ')
        self.stick(fire=True)
        self.assertEqual(m[0xc0e2],3)
        self.assertEqual(self.text(13,5,21),'2 ZENZ           2600')
    def test_button_held_from_the_game_is_ignored(self):
        m=self.c.memory;self.game_over(2600)
        m[0xc0e2]=4;m[0xc0e3]=1;self.call(0xe469)
        m[0xd010]=0 # fire still held when the page opens
        for _ in range(5):self.call(0xe466)
        self.assertEqual(m[0xc0e2],4)
        m[0xd010]=1;self.call(0xe466);m[0xd010]=0;self.call(0xe466)
        self.assertEqual(m[0xc0e2],3)
    def test_return_and_name_length_limit(self):
        self.enter_name_page(3000)
        for _ in range(12):self.key(0x3f) # A, more than ten times
        self.assertEqual(self.table()[1][0],'AAAAAAAAAA')
        self.key(0x0c);self.assertEqual(self.c.memory[0xc0e2],3)
if __name__=='__main__':unittest.main()

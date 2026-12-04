"""Exercise the actual title 6502 code, bitmap decoder, inputs and game handoff."""
import unittest
from pathlib import Path
from py65.devices.mpu6502 import MPU
from build import kult
ROOT=Path(__file__).resolve().parent
class TitleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.ram=kult((ROOT/'kult-diabolic.xex').read_bytes())[0]
    def setUp(self):
        self.c=MPU(memory=list(self.ram));self.c.memory[0xd010]=1;self.c.memory[0xd300]=255;self.c.memory[0xd20f]=7
    def call(self,pc,stop=0x200):
        self.c.pc=pc;self.c.stPushWord(stop-1)
        for _ in range(300000):
            if self.c.pc==stop:return
            self.c.step()
        self.fail(f'failed to return: {self.c.pc:04x}')
    def input(self,code):
        self.c.memory[0xc0e3]=0;self.c.memory[0xc0e7]=code;self.call(0xe466)
    def test_bitmap_decoder_and_repeatable_redraw(self):
        self.call(0xe469)
        raw=(ROOT/'title-art.bin').read_bytes()
        self.assertEqual(bytes(self.c.memory[0x8000:0x8d00]),raw[:0xd00])
        original=self.c.memory[0x8000:0x9800].copy()
        self.call(0xe469);self.assertEqual(self.c.memory[0x8000:0x9800],original)
        self.c.memory[0x8000:0xc000]=[0x55]*0x4000
        self.call(0xe469);self.assertEqual(self.c.memory[0x8000:0x9800],original)
    def test_selection_and_sound_updates_do_not_blank_or_redraw_screen(self):
        class WatchedMemory(list):
            def __setitem__(self,key,value):
                if isinstance(key,int):self.writes.append(key)
                super().__setitem__(key,value)
        self.c.memory=WatchedMemory(self.c.memory)
        self.c.memory.writes=[]
        self.call(0xe469)
        def check(code,rows):
            self.c.memory.writes=[]
            self.input(code)
            writes=self.c.memory.writes[:]
            self.assertNotIn(0xd400,writes)
            self.assertNotIn(0x22f,writes)
            screen=[a for a in writes if 0x8000<=a<0x9800]
            self.assertTrue(screen)
            self.assertTrue(all((a-0x8000)//256 in rows for a in screen))
            incremental=self.c.memory[0x8000:0x9800].copy()
            self.call(0xe469)
            self.assertEqual(self.c.memory[0x8000:0x9800],incremental)
        check(2,{13,15})
        check(2,{15,17})
        check(2,{17,19})
        check(2,{19,13})
        check(1,{13,19})
        self.input(2);self.input(2);self.input(3) # Options
        check(2,{12,13})
        check(1,{12,13})
        check(3,{12,13}) # OFF
        check(3,{12,13}) # ON, with no leftover F
    def test_display_list_reloads_at_antic_4k_boundary(self):
        pc=0xc010;address=0;rows=[]
        while True:
            instruction=self.ram[pc];pc+=1
            if instruction==0x41:break
            if instruction&0x40:
                address=self.ram[pc]|self.ram[pc+1]<<8;pc+=2
            if instruction&15==15:
                rows.append(address)
                address=(address&0xf000)|((address+32)&0xfff)
        self.assertEqual(rows,list(range(0x8000,0x9800,32)))
    def test_navigation_wrap_and_key_release(self):
        self.input(1);self.assertEqual(self.c.memory[0xc0e1],3) # wraps to HIGH SCORE
        self.input(2);self.assertEqual(self.c.memory[0xc0e1],0)
        self.call(0xe466) # release before a fresh hardware key press
        self.c.memory[0xd20f]=3;self.c.memory[0xd209]=0x3e # S
        self.call(0xe466);self.assertEqual(self.c.memory[0xc0e1],1)
        self.call(0xe466);self.assertEqual(self.c.memory[0xc0e1],1)
        self.c.memory[0xd20f]=7;self.call(0xe466)
        self.c.memory[0xd300]=254 # joystick up
        self.call(0xe466);self.assertEqual(self.c.memory[0xc0e1],0)
    def test_options_sound_and_escape(self):
        self.input(2);self.input(3)
        self.assertEqual(self.c.memory[0xc0e2],1)
        self.input(3);self.assertEqual(self.c.memory[0xc0e0],0)
        for x in range(9):
            self.c.x=x;self.c.memory[0xf618+x]=0xaf;self.call(0xc003)
            self.assertEqual(self.c.a,0);self.assertEqual(self.c.x,x)
        self.input(3);self.assertEqual(self.c.memory[0xc0e0],1)
        self.c.x=1;self.call(0xc003);self.assertEqual(self.c.a,0xaf)
        self.input(4);self.assertEqual(self.c.memory[0xc0e2],0)
    def test_difficulty_cycles_persists_and_back_is_third_option(self):
        self.assertEqual(self.c.memory[0xc0e9],0)
        self.input(2);self.input(3);self.input(2)
        for expected in (1,2,0,1):
            self.input(3);self.assertEqual(self.c.memory[0xc0e9],expected)
            incremental=self.c.memory[0x8000:0x9800].copy()
            self.call(0xe469);self.assertEqual(self.c.memory[0x8000:0x9800],incremental)
        self.input(2);self.assertEqual(self.c.memory[0xc0e1],2)
        self.input(3);self.assertEqual(self.c.memory[0xc0e2],0)
        self.input(2);self.input(3)
        self.assertEqual(self.c.memory[0xc0e9],1)
    def test_credits_back_and_new_game(self):
        self.input(1);self.input(1);self.input(3);self.assertEqual(self.c.memory[0xc0e2],2)
        self.input(3);self.assertEqual(self.c.memory[0xc0e2],0)
        self.c.memory[0xc0e3]=0;self.c.memory[0xc0e7]=3
        self.c.pc=0xe466;sp=self.c.sp;self.c.stPushWord(0x200-1)
        for _ in range(2000):
            if self.c.pc==0xc158:break
            self.c.step()
        else:self.fail('New Game did not reach native initialization')
        self.assertEqual(self.c.sp,sp);self.assertEqual(self.c.memory[0xc0e4],0)
    def test_game_over_and_campaign_completion_return_to_menu(self):
        for carry,sector,target in [(0,3,0xe460),(1,7,0xe463)]:
            self.c.pc=0xc15e;self.c.p=(self.c.p&0xfe)|carry
            self.c.memory[0x4e75]=sector
            self.c.memory[0x4e7c:0x4e80]=[0,0,0,0] # no high score: straight to the menu
            for _ in range(3000):
                if self.c.pc==target:break
                self.c.step()
            else:self.fail(f'campaign exit did not reach {target:04x}')
    def test_handoff_does_not_corrupt_art_or_settings(self):
        protected=self.c.memory[0xc362:0xd000].copy()
        self.c.memory[0xc0e9]=1
        self.c.pc=0xc158
        for i in range(200000):
            if self.c.pc==0xf7c2:break
            if i%100==0:self.c.memory[0x14]=(self.c.memory[0x14]+1)&255
            self.c.step()
        else:self.fail(f'game init stuck: {self.c.pc:04x}')
        self.assertEqual(self.c.memory[0xc362:0xd000],protected)
        self.assertEqual(self.c.memory[0xc0e0],1)
        self.assertEqual(self.c.memory[0xc0e9],1)
        self.assertEqual(self.c.memory[0x4e75],0)
if __name__=='__main__':unittest.main()

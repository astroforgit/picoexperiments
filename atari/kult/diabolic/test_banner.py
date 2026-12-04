"""Sector card and boss warning: real 6502 hooks, display-list band and timing."""
import unittest
from pathlib import Path
from py65.devices.mpu6502 import MPU
from build import kult
from boss_lab import call
from title_assets import ALPHABET
ROOT=Path(__file__).resolve().parent
DL=(0x6001,0x61c3)
def band(m,base):
 """Decode the top band: scanlines and the screen address of each line."""
 pc,lines,rows=base,0,[]
 while True:
  op=m[pc]
  if op&15==1:
   lines+=1;pc=m[pc+1]|m[pc+2]<<8
   if pc in (0x6014,0x61d6):pc+=1;lines+=4;break
   continue
  pc+=1
  if op&15==0:
   lines+=((op>>4)&7)+1
   if op==0x30 and rows:break
   continue
  if op&64:address=m[pc]|m[pc+1]<<8;pc+=2
  height={6:8,15:1}[op&15];rows.append((op&15,address));lines+=height
  address+=16 if op&15==6 else 32
 return lines,rows
def text(m,address):return ''.join(ALPHABET[b&63] for b in m[address:address+16]).strip()
class Banner(unittest.TestCase):
 @classmethod
 def setUpClass(cls):cls.ram=kult((ROOT/'kult-diabolic.xex').read_bytes())[0]
 def setUp(self):
  self.c=MPU(memory=list(self.ram));self.m=self.c.memory
  self.m[0xd011]=1;self.m[0xd200:0xd202]=[228,228]
  self.normal=[bytes(self.m[a:a+10]) for a in DL]
 def tick(self,n=1):
  for _ in range(n):call(self.c,0xce03)
 def shown(self):
  out=[]
  for base in DL:
   lines,rows=band(self.m,base);self.assertEqual(lines,24)
   out.append([text(self.m,a) if mode==6 else 'bitmap' for mode,a in rows[:2]])
  self.assertEqual(out[0],out[1]);return out[0]
 def test_sector_card_for_every_sector_then_exact_restore(self):
  for sector in range(8):
   self.setUp();self.m[0x4e75]=sector
   call(self.c,0x6630);self.assertEqual(self.m[0x4e5f],150)
   self.tick();self.assertEqual(self.shown(),[f'SECTOR {sector+1}','GET READY'])
   self.assertEqual(self.m[0xd409],0xd8)
   self.assertEqual(self.m[0xda98+11]>>6,1) # headline in PF1
   self.tick(148);self.assertEqual(self.shown()[0],f'SECTOR {sector+1}')
   self.tick();self.assertEqual([bytes(self.m[a:a+10]) for a in DL],self.normal)
   self.assertEqual(self.shown()[0],'bitmap')
   self.tick(5);self.assertEqual([bytes(self.m[a:a+10]) for a in DL],self.normal)
 def test_boss_warning_and_guardian_hook(self):
  call(self.c,0x6636);self.tick();self.assertEqual(self.shown(),['WARNING','BOSS APPROACHING'])
  self.setUp();self.m[0xfe27]=0x60;call(self.c,0x6633)
  self.tick();self.assertEqual(self.shown(),['WARNING','BOSS APPROACHING'])
 def test_new_game_init_keeps_the_first_sector_card(self):
  # Sector 1 raises the card, then the HUD reinitializes the abilities.
  self.m[0x4e75]=0;call(self.c,0x6630);self.tick(3);call(self.c,0xce00)
  self.assertEqual(self.m[0x4e5f],147);self.assertEqual([bytes(self.m[a:a+10]) for a in DL],self.normal)
  self.tick();self.assertEqual(self.shown(),['SECTOR 1','GET READY'])
 def test_real_first_sector_start_shows_card(self):
  m=self.m;m[0x4e75]=0;m[0xc1b2]=0x60 # stop after the card, before the frame wait
  call(self.c,0xc1a5);self.assertEqual(m[0x4e5f],150)
 def test_banner_tick_keeps_interrupt_registers_and_zero_page(self):
  call(self.c,0x6630);self.c.x=0x7b;self.c.y=0x42;self.m[0x80:0x90]=[9]*16
  self.tick();self.assertEqual((self.c.x,self.c.y),(0x7b,0x42));self.assertEqual(self.m[0x80:0x90],[9]*16)
 def test_hooks_are_installed(self):
  self.assertEqual(self.m[0xc1af:0xc1b2],[0x20,0x30,0x66])
  self.assertEqual(self.m[0xfc40:0xfc43],[0x20,0x33,0x66])
 def test_sub_boss_load_raises_warning(self):
  m=self.m;m[0xfd04]=0;m[0x74e0:0x74e8]=[16]*8;m[0x2d20]=0
  m[0x80:0x82]=[0,0x44];m[0x4401]=4<<5;m[0xfb8a]=0;m[0xfc09]=4;self.c.a=7
  call(self.c,0x3b00);self.assertEqual(m[0x2d20],4);self.assertEqual(m[0x4e5f],150)
  self.setUp();m=self.m;m[0xfd04]=0;m[0x74e0:0x74e8]=[16]*8
  m[0x80:0x82]=[0,0x44];m[0x4401]=1<<5;m[0xfb8a]=0;m[0xfc09]=4;self.c.a=7
  call(self.c,0x3b00);self.assertEqual(m[0x4e5f],0) # meteors: no warning
if __name__=='__main__':unittest.main()

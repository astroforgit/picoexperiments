"""Execute the shipped difficulty helpers and full hazard loops as 6502 code."""
import unittest
from pathlib import Path
from py65.devices.mpu6502 import MPU
from build import kult
from boss_lab import call

class Difficulty(unittest.TestCase):
 @classmethod
 def setUpClass(cls):cls.ram=kult((Path(__file__).parent/'kult-diabolic.xex').read_bytes())[0]
 def cpu(self,level=0):
  c=MPU(memory=list(self.ram));c.memory[0xc0e9]=level;return c
 def test_hp_rules_preserve_raw_waves_and_registers(self):
  for difficulty in range(3):
   c=self.cpu(difficulty);m=c.memory;raw=m[0x4400:0x4a00].copy()
   for kind in (0,0x20,0x80,0xe0):
    for hp in range(1,17):
     m[0x80:0x82]=[0,0x7800>>8];m[0x7801]=kind;c.y=3;c.x=37;c.a=hp
     call(c,0x28a8)
     expected=hp
     if difficulty<2 and kind in (0,0xe0):expected=2 if difficulty==1 and hp==4 else 1
     if difficulty==0 and kind==0x80:expected=max(1,hp//2)
     self.assertEqual((m[0xfc09],c.x,c.y),(expected,37,3))
   self.assertEqual(m[0x4400:0x4a00],raw)
   call(c,0x2aae);self.assertEqual(c.a,50 if difficulty==0 else 100)
 def test_life_frequency_caps_and_no_extra_drop_slots(self):
  totals=[]
  for difficulty in range(3):
   c=self.cpu(difficulty);m=c.memory;lives=0
   for pattern in range(32):
    m[0x4e6a]=0;items=[]
    for lane in range(8):
     c.y=pattern*8+lane;c.x=lane;call(c,0x29a8);items.append(c.a)
     self.assertEqual((c.x,c.y),(lane,pattern*8+lane))
    self.assertLessEqual(sum(v>0 for v in items),2)
    self.assertEqual(sum(v>0 for v in items),sum(v>0 for v in m[0x4a00+pattern*8:0x4a08+pattern*8]))
    self.assertEqual(items.count(7),m[0x4a00+pattern*8:0x4a08+pattern*8].count(7))
    lives+=items.count(8)
    if difficulty==2:self.assertEqual(items,m[0x4a00+pattern*8:0x4a08+pattern*8])
   totals.append(lives)
  self.assertEqual(totals,[7,3,0])
  c=self.cpu();c.memory[0xf9cc]=0x60
  for stock in (1,3,8,9):
   c.memory[0x4e78]=stock;call(c,0x29ab);self.assertEqual(c.memory[0x4e78],min(9,stock+1))
 def test_pacing_and_time_slow_compose(self):
  c=self.cpu();m=c.memory;counts=[0,0,0]
  for _ in range(420):
   call(c,0x2aa8)
   for i in range(3):counts[i]+=bool(m[0x4e6b+i])
  self.assertEqual(counts,[315,336,360])
  m[0x2d94]=1;old=m[0x4e6b:0x4e6e].copy()
  for _ in range(10):call(c,0x2aa8)
  self.assertEqual(old,m[0x4e6b:0x4e6e])
  for level in range(3):
   m[0xc0e9]=level;m[0x4e6d]=0;call(c,0x2aab);self.assertEqual(c.p&1,int(level==0))
   c.a=50;call(c,0x38ae);self.assertEqual(c.a,63 if level==0 else 50)
 def test_meteor_lanes_stay_disabled_and_wave_drains(self):
  for level in range(3):
   for kind in (1,2,3,5,6):
    c=self.cpu(level);m=c.memory;m[0x80:0x82]=[0,0x44];m[0x4401]=kind<<5;m[0xfb8a]=0;m[0x74e0:0x74e8]=[16]*8
    c.a=0;call(c,0x3b00);seen=set()
    for _ in range(300):
     call(c,0x3b03)
     seen.update(i for i in range(8) if m[0x2d40+i]<128)
    self.assertEqual(seen,set(range(8))-({2,6} if level==0 else set()),(level,kind))
    self.assertTrue(all(v>=128 for v in m[0x2d40:0x2d48]))
 def test_real_shot_loop_preserves_bullet_motion_and_disables_easy_firing(self):
  import re
  listing=(Path(__file__).parent/'space.lst').read_text()
  shots=int(re.search(r'^\s*\d+\s+([0-9A-F]{4})\s+Shots\s*$',listing,re.M)[1],16)
  for level in range(3):
   c=self.cpu(level);m=c.memory
   m[0xfd04]=0;m[0x2d00:0x2d05]=[2,180,6,0,0];m[0x2d10:0x2d14]=[1,0,0,0]
   m[0x2d14]=110;m[0x2d18]=20;m[0x2d1c]=0;m[0xf0bf]=255
   m[0x74e0:0x74e8]=[0]*8
   for _ in range(10):call(c,shots)
   self.assertEqual(m[0x2d14],110-(48 if level==0 else 60))
   self.assertEqual(m[0x2d03],0 if level==0 else 10)
 def test_easy_regular_and_mixed_waves_never_spawn_shots(self):
  import re
  listing=(Path(__file__).parent/'space.lst').read_text()
  shots=int(re.search(r'^\s*\d+\s+([0-9A-F]{4})\s+Shots\s*$',listing,re.M)[1],16)
  for level in range(3):
   for kind in (0,7):
    for firing in (1,2):
     c=self.cpu(level);m=c.memory;m[0xfd04]=0;m[0x2d20]=kind
     m[0x2d00:0x2d05]=[firing,18,6,0,0];m[0x2d10:0x2d14]=[0]*4
     m[0x74e0:0x74e8]=[16]*8;m[0x7462:0x746a]=[100]*8;m[0x746a:0x7472]=[20]*8
     m[0x2d40:0x2d48]=[27]*8;m[0x7444]=m[0x7446]=0
     m[0xe957:0xe959]=[12,56];m[0xf0bf]=255;seen=False
     for _ in range(180):
      call(c,shots);seen|=any(m[0x2d10:0x2d14])
     self.assertEqual(seen,level!=0,(level,kind,firing))
 def test_boss_ai_slows_by_one_tick_in_seven_and_keeps_collisions(self):
  for level in range(3):
   c=self.cpu(level);m=c.memory
   m[0xfd04]=0;m[0x2d20]=4;m[0x2d22]=16;m[0x2d23]=128;m[0x2dc0]=8;m[0x2dc4]=1;m[0xf0bf]=255
   for _ in range(7):call(c,0x2aa8);call(c,0xdac0)
   self.assertEqual(m[0x2d23],116 if level==0 else 114)
  c=self.cpu();m=c.memory;m[0xfd04]=0;m[0x2d20]=4;m[0x2d22]=16;m[0x4e6d]=0
  m[0x2dc0]=4;m[0x2dc4]=0;m[0x2dc6]=3
  m[0xe957:0xe959]=[12,56];m[0x1be0]=1;m[0x1bd0]=20;m[0x1bd8]=56
  m[0xf0bf]=m[0x2d61]=0
  call(c,0xdac0);self.assertEqual(m[0xf398],3)
 def test_laser_warning_duration_for_all_patterns_and_respawn(self):
  for level in range(3):
   for variant in range(3):
    c=self.cpu(level);m=c.memory;m[0xfd04]=0;m[0x4e75]=0
    m[0xd20f]=0;m[0xd209]=0x35;m[0x2dfc]=variant*15
    call(c,0x3f50);warning=63 if level==0 else 50
    self.assertEqual(m[0x2de9],warning)
    m[0xf398]=0;m[0x2d61]=1
    for pattern in range(variant*15,variant*15+15):
     self.assertEqual((m[0x2de8],m[0x2dea]),(1,pattern))
     m[0x2deb]=2
     for _ in range(warning-1):call(c,0xdf06)
     self.assertEqual(m[0x2de9],1)
     call(c,0xdf06);call(c,0xdf09)
     self.assertEqual((m[0x2de8],m[0x2de9]),(2,25))
     m[0x2deb]=2
     for _ in range(25):call(c,0xdf06)
     call(c,0xdf09)
     if pattern%15<14:self.assertEqual(m[0x2de9],warning)
    self.assertEqual(m[0x2de8],3)
    m[0xf398]=3;call(c,0xdf09)
    self.assertEqual((m[0x2de8],m[0x2de9]),(1,warning))
 def test_star_updates_do_not_overwrite_difficulty_helpers(self):
  c=self.cpu();m=c.memory;m[0xe9d6]=0x60;call(c,0x4000)
  slots=(0x28a8,0x29a8,0x2aa8,0x38a8,0x39a8,0x3aa8)
  before=[m[a:a+88].copy() for a in slots]
  for _ in range(40):
   stack=c.sp
   c.pc=0x4003
   for __ in range(100000):
    if c.pc==0xf908:break
    c.step()
   else:self.fail('star update did not finish')
   c.sp=stack
  self.assertEqual([m[a:a+88] for a in slots],before)

if __name__=='__main__':unittest.main()

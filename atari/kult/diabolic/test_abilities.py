"""Native recharge, input gestures, interrupt safety and top-panel coverage."""
import unittest
from pathlib import Path
from py65.devices.mpu6502 import MPU
from build import kult
from boss_lab import call
ROOT=Path(__file__).resolve().parent
class Abilities(unittest.TestCase):
 @classmethod
 def setUpClass(cls):cls.ram=kult((ROOT/'kult-diabolic.xex').read_bytes())[0]
 def setUp(self):
  self.c=MPU(memory=list(self.ram));self.m=self.c.memory
  self.m[0xf242]=0x60 # isolate input from projectile rendering
  self.m[0xd010]=1;self.m[0xd20f]=4;self.m[0xd011]=1;self.m[0xd200:0xd202]=[228,228]
  self.m[0x4e67:0x4e69]=[0,0]
  self.m[0x2d91]=self.m[0x4e77]=self.m[0x2d70]=3
  self.m[0xf24e:0xf252]=[2]*4
  call(self.c,0xce00)
 def frames(self,n):
  for _ in range(n):call(self.c,0xce03)
 def click(self):
  self.m[0xd010]=0;call(self.c,0xce06)
  self.m[0xd010]=1;call(self.c,0xce06)
 def button(self,pot=0,frames=2):
  """Press and release a pot button after the resting level is captured."""
  self.frames(frames);call(self.c,0xce06);self.m[0xd200+pot]=0;self.frames(1);call(self.c,0xce06)
  self.m[0xd200+pot]=228;self.frames(1);call(self.c,0xce06)
 def test_recharge_rates_selected_only_and_cap(self):
  for selected,address,total in [(0,0x2d91,675),(1,0x4e77,1350),(2,0x2d70,2250)]:
   self.setUp();self.m[0x4e50]=selected;self.m[address]=1
   self.frames(total-1);self.assertEqual(self.m[address],1)
   self.frames(1);self.assertEqual(self.m[address],2)
   self.assertEqual(self.m[0x4e51:0x4e54],[0,0,0])
   self.m[address]=8
   self.frames(total*2);self.assertEqual(self.m[address],9)
 def test_slow_mode_recharges_at_one_third_rate_but_clicks_stay_realtime(self):
  for selected,normal,slowed in [(0,30,10),(1,15,5),(2,9,3)]:
   self.setUp();self.m[0x4e50]=selected;self.frames(90)
   self.assertEqual(self.m[0x4e51+selected],normal)
   self.setUp();self.m[0x4e50]=selected;self.m[0x2d90]=150
   self.frames(90);self.assertEqual(self.m[0x4e51+selected],slowed)
   self.click();self.assertEqual(self.m[0xf24d],1)
 def test_shield_pickups_cap_at_nine_and_hud_can_draw_nine(self):
  self.m[0xf9cc]=0x60
  for stock,expected in [(3,4),(8,9),(9,9)]:
   self.m[0x4e77]=stock;self.c.a=4;call(self.c,0xf9f9)
   self.assertEqual(self.m[0x4e77],expected)
  self.m[0x2d91]=self.m[0x2d70]=9
  call(self.c,0xe380)
  for column in (8,18,29):
   self.assertEqual([self.m[0x4cb0+column+row*32] for row in range(8)],self.m[0x4c48:0x4c50])
 def test_number_keys_select_items_directly(self):
  self.m[0xd20f]=0
  for key,expected in ((0x1a,2),(0x1f,0),(0x1e,1),(0x1a+0x40,2)):
   self.m[0xd209]=key;call(self.c,0xce0f);self.assertEqual(self.m[0x4e50],expected)
  self.m[0xd209]=0x18;call(self.c,0xce0f);self.assertEqual(self.m[0x4e50],2) # 4: no item
  self.m[0xf398]=3;self.m[0xd209]=0x1f;call(self.c,0xce0f);self.assertEqual(self.m[0x4e50],2)
 def test_tab_cycles_once_per_press_and_retains_progress(self):
  self.m[0x2d91]=1;self.frames(300);self.assertEqual(self.m[0x4e51],100)
  self.m[0xd20f]=0;self.m[0xd209]=0x2c
  call(self.c,0xce0f);call(self.c,0xce0f);self.assertEqual(self.m[0x4e50],1)
  self.frames(50);self.assertEqual(self.m[0x4e51],100)
  for expected in (2,0):
   self.m[0xd20f]=4;call(self.c,0xce0f)
   self.m[0xd20f]=0;call(self.c,0xce0f);self.assertEqual(self.m[0x4e50],expected)
 def test_click_changes_weapon_at_once_and_hold_does_not_use_items(self):
  self.click();self.assertEqual(self.m[0xf24d],1)
  self.click();self.click();self.assertEqual(self.m[0x2d91],3);self.assertEqual(self.m[0x2d90],0)
  self.m[0xd010]=0
  for _ in range(30):call(self.c,0xce06)
  self.assertEqual(self.m[0x2d91],3)
 def test_second_button_uses_selected_item_once_per_press(self):
  for pot in (0,1):
   self.setUp();self.button(pot)
   self.assertEqual((self.m[0x2d91],self.m[0x2d90]),(2,150))
   self.assertEqual(self.m[0xf24d],0) # no weapon change
   for _ in range(10):self.frames(1);call(self.c,0xce06)
   self.assertEqual(self.m[0x2d91],2)
  self.setUp();self.m[0x2d91]=0;self.button()
  self.assertEqual((self.m[0x2d90],self.m[0x2d91]),(0,0))
 def test_inverted_pot_wiring_and_joystick_two_fire(self):
  self.m[0xd200:0xd202]=[0,0];self.frames(2);self.assertEqual(self.m[0x4e67:0x4e69],[2,2])
  call(self.c,0xce06);self.m[0xd201]=228;self.frames(1);call(self.c,0xce06);self.assertEqual(self.m[0x2d91],2)
  self.setUp();self.m[0x4e50]=1;self.frames(1);call(self.c,0xce06)
  self.m[0xd011]=0;self.frames(1);call(self.c,0xce06)
  self.m[0xd011]=1;self.frames(1);call(self.c,0xce06)
  self.assertEqual((self.m[0x4e77],self.m[0x2d61]),(2,17))
 def test_button_held_at_new_game_must_be_released_first(self):
  self.m[0xd011]=0;call(self.c,0xce00);self.frames(1)
  for _ in range(5):call(self.c,0xce06)
  self.assertEqual(self.m[0x2d91],3)
  self.m[0xd011]=1;self.frames(1);call(self.c,0xce06)
  self.m[0xd011]=0;self.frames(1);call(self.c,0xce06);self.assertEqual(self.m[0x2d91],2)
 def test_pot_rest_survives_new_game_and_scan_restarts(self):
  self.m[0xd20b]=0x55;self.frames(3);self.assertEqual(self.m[0x4e67:0x4e69],[3,3])
  call(self.c,0xce00);self.assertEqual(self.m[0x4e67:0x4e69],[3,3])
 def test_selected_shield_and_bomb_only(self):
  self.m[0x4e50]=1;self.button()
  self.assertEqual((self.m[0x4e77],self.m[0x2d61]),(2,17))
  self.assertEqual(self.m[0x2d91],3)
  self.setUp();self.m[0x4e50]=2;self.m[0x2d20]=0
  self.button();self.assertEqual(self.m[0x2d70],2)
 def test_pause_death_and_interrupt_register_safety(self):
  self.m[0x2d91]=1;self.c.x=0x7b;self.c.y=0x42
  self.m[0x80:0x86]=[12]*6;call(self.c,0xce03)
  self.assertEqual((self.c.x,self.c.y),(0x7b,0x42));self.assertEqual(self.m[0x80:0x86],[12]*6)
  before=self.m[0x4e51:0x4e57].copy();self.m[0x7460]=255
  for _ in range(10):call(self.c,0x2e0c)
  self.assertEqual(self.m[0x4e51:0x4e57],before)
  self.click();self.m[0xf398]=3;self.frames(20)
  self.assertEqual(self.m[0x4e51:0x4e57],before)
  self.button();self.assertEqual(self.m[0x2d91],1) # dead: no item use
 def test_panel_drawing_keeps_state_and_other_memory_intact(self):
  for selected in range(3):
   self.m[0x4e50]=selected;before=self.m.copy();call(self.c,0xe380)
   for a,(old,new) in enumerate(zip(before,self.m)):
    if old!=new:self.assertTrue(0x80<=a<0x82 or 0x100<=a<0x200 or 0x4c50<=a<0x4e50 or 0x4e5b<=a<=0x4e66,hex(a))
   for panel,col in enumerate((2,12,22)):
    self.assertEqual(self.m[0x4c70+col:0x4c70+col+8],[255 if panel==selected else 0]*8)
 def test_unchanged_panel_skips_bitmap_work(self):
  call(self.c,0xe380);before=self.c.processorCycles
  call(self.c,0xe380)
  self.assertLess(self.c.processorCycles-before,400)
 def test_display_band_is_24_scanlines_with_two_matching_lists(self):
  for base in (0x6001,0x61c3):
   pc=base;lines=0;bitmap=[]
   while self.ram[pc]!=1:
    op=self.ram[pc];pc+=1
    if op&15==0:lines+=((op>>4)&7)+1
    else:
     if op&64:address=self.ram[pc]|self.ram[pc+1]<<8;pc+=2
     bitmap.append(address);address+=32;lines+=1
   self.assertEqual(lines,24);self.assertEqual(bitmap,list(range(0x4c50,0x4e50,32)))
if __name__=='__main__':unittest.main()

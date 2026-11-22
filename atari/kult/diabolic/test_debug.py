"""Test-only wave jumps: driven by the $2D7E request byte, never by keys."""
import unittest
from build import create_runtime
from py65.devices.mpu6502 import MPU
KEYS=(0x1f,0x1e,0x1a,0x18,0x1d,0x1b,0x33,0x35,0x30) # Atari 1-9
class DebugJump(unittest.TestCase):
 @classmethod
 def setUpClass(cls):_,cls.ram,_,_=create_runtime()
 def call(self,c):
  c.pc=0x3f50;c.stPushWord(0x1ff)
  for _ in range(200000):
   if c.pc==0x200:return
   c.step()
  self.fail(hex(c.pc))
 def test_number_keys_no_longer_jump(self):
  for key in KEYS:
   c=MPU(memory=list(self.ram));m=c.memory;m[0x4e75]=0;m[0xfb8a]=5;m[0x2d20]=0
   m[0xd20f]=0;m[0xd209]=key;m[0x74e0:0x74e8]=[16]*8
   self.call(c);self.assertEqual((m[0xfb8a],m[0x2d20],m[0x74e0]),(5,0,16))
 def test_request_jumps_once_and_clears_in_all_sectors(self):
  for stage in range(8):
   c=MPU(memory=list(self.ram));m=c.memory;m[0x4e75]=stage;m[0x74e0:0x74e8]=[16]*8;m[0x7482:0x748a]=[17]*8;m[0x2d10:0x2d14]=[1]*4;m[0x74e8:0x74ee]=[1]*6
   m[0x2d7e]=1;m[0x4e79]=40
   before=bytes(m[0x4000:0x4400])+bytes(m[0x6384:0x6684])
   self.call(c)
   self.assertEqual(m[0x2d20],4);self.assertEqual(m[0xfb8a],8);self.assertGreater(m[0x2d22],0);self.assertEqual(m[0x7482:0x748a],[0]*8);self.assertEqual(m[0x2d10:0x2d14],[0]*4);self.assertEqual(m[0x74e8:0x74ee],[0]*6);self.assertEqual(m[0xfd04],0)
   self.assertEqual(m[0x2d7e],0)
   m[0x2d22]=3;self.call(c);self.assertEqual(m[0x2d22],3)
   m[0x2d7e]=1;self.call(c);self.assertGreater(m[0x2d22],3)
   self.assertEqual(before,bytes(m[0x4000:0x4400])+bytes(m[0x6384:0x6684]))
 def test_out_of_range_request_is_ignored(self):
  c=MPU(memory=list(self.ram));m=c.memory;m[0xfb8a]=5;m[0x2d7e]=10;m[0x74e0:0x74e8]=[16]*8
  self.call(c);self.assertEqual((m[0xfb8a],m[0x2d7e]),(5,0))
 def test_reordered_wave_and_missing_boss(self):
  c=MPU(memory=list(self.ram));m=c.memory;m[0x4e75]=0;m[0x2d7e]=1;m[0x74e0:0x74e8]=[16]*8
  m[0x4400+7*4+1]&=31;m[0x4400+17*4+1]=(m[0x4400+17*4+1]&31)|128
  self.call(c);self.assertEqual(m[0xfb8a],18);self.assertEqual(m[0x2d20],4)
  c=MPU(memory=list(self.ram));m=c.memory;m[0x4e75]=0;m[0x2d7e]=1;m[0x74e0:0x74e8]=[16]*8;m[0xfb8a]=5
  for w in range(48):m[0x4401+w*4]&=31
  self.call(c);self.assertEqual(m[0xfb8a],5)
 def test_each_request_kind(self):
  for stage in range(8):
   c=MPU(memory=list(self.ram));m=c.memory;m[0x4e75]=stage
   for request,kind,wave in ((1,4,8),(2,1,3),(3,2,5),(4,3,7),(5,6,11)):
    m[0x74e0:0x74e8]=[16]*8;m[0x2d7e]=request
    self.call(c)
    self.assertEqual(m[0x2d20],kind);self.assertEqual(m[0xfb8a],wave)
    m[0x2d21]=77;self.call(c);self.assertEqual(m[0x2d21],77)
 def test_missing_meteor_kind_leaves_current_wave(self):
  for request in (2,3,4,5):
   c=MPU(memory=list(self.ram));m=c.memory;m[0x2d7e]=request;m[0xfb8a]=5;m[0x74e0:0x74e8]=[16]*8
   for wave in range(48):m[0x4401+wave*4]&=31
   self.call(c);self.assertEqual(m[0xfb8a],5)
 def test_mixed_request_from_every_encounter_and_sector(self):
  for stage in range(8):
   for previous in (1,2,3,4,5):
    c=MPU(memory=list(self.ram));m=c.memory;m[0x4e75]=stage;m[0x2d7e]=previous
    self.call(c)
    m[0x2d7e]=6;self.call(c)
    self.assertEqual(m[0xfd04],0);self.assertEqual(m[0x2d20],7);self.assertEqual(m[0xfb8a],12)
    self.assertEqual(m[0x74e8:0x74ee],[0]*6)
    m[0x2d21]=37;self.call(c);self.assertEqual(m[0x2d21],37)
    m[0x2d7e]=1;self.call(c);self.assertEqual(m[0x2d20],4)
if __name__=='__main__':unittest.main()

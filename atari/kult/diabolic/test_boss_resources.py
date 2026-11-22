"""All 16 frames, both framebuffers and sector schedules on the actual 6502."""
import unittest
from pathlib import Path
from py65.devices.mpu6502 import MPU
from boss_lab import call
from build import kult,create_runtime,package
from workshop import catalog,validate,default_project,pack
from boss_resources import ORDER,MAPS,LOW,HIGH,SCHEDULE,decode,tile_bytes
class BossResources(unittest.TestCase):
 @classmethod
 def setUpClass(cls):cls.ram=kult((Path(__file__).parent/'kult-diabolic.xex').read_bytes())[0]
 def scene(self,sector,guardian,frame,buffer=0):
  c=MPU(memory=list(self.ram));m=c.memory;base=0x8000+buffer*8192
  m[0x4e75]=sector;m[0xfd04]=guardian;m[0xfd0a]=100;m[0x2d20]=4;m[0x2d22]=32
  m[0x2dc0]=1;m[0x2dc8]=frame;m[0x2d23]=88;m[0x2d24]=48;m[0x7439]=buffer;m[0x7e:0x80]=[0,0x60]
  m[base:base+8192]=[0]*8192
  for y in range(128):m[0x6000+y*3:0x6002+y*3]=list((base+y*64).to_bytes(2,'little'))
  return c
 def test_all_four_bosses_and_frames_draw_exact_pixels_in_both_buffers(self):
  for sector in range(8):
   for guardian in range(2):
    boss_id=self.ram[SCHEDULE+guardian*8+sector]//64
    boss=catalog()['bosses'][boss_id]
    for frame in range(4):
     expected=pack(boss['frames'][frame],64,64)
     for buffer in range(2):
      c=self.scene(sector,guardian,frame,buffer);m=c.memory;base=0x8000+buffer*8192
      call(c,0x480)
      actual=bytes(v for y in range(64) for v in m[base+(32+y)*64+22:base+(32+y)*64+30])
      self.assertEqual(actual,expected,(sector,guardian,frame,buffer))
      call(c,0xfc7e);self.assertFalse(any(m[base:base+8192]))
 def test_schedule_change_invalidates_static_body_cache(self):
  c=self.scene(0,0,0);call(c,0x480);before=c.memory[0x8000:0xa000].copy()
  c.memory[0x4e75]=1
  call(c,0x1783);call(c,0x480)
  self.assertNotEqual(c.memory[0x8000:0xa000],before)
  self.assertEqual(c.memory[0x2dda],64)
 def test_tile_storage_survives_initialization_stars_and_menu(self):
  import json
  allocations=json.loads((Path(__file__).parent/'boss-memory.json').read_text())['allocations']
  c=self.scene(0,0,0);m=c.memory
  def snapshot():return [m[a['address']:a['address']+a['size']].copy() for a in allocations]
  before=snapshot();m[0xe9d6]=0x60;call(c,0x4000)
  for _ in range(8):
   m[0xf908]=0x60;call(c,0x4003)
  call(c,0xe469)
  self.assertEqual(snapshot(),before)
 def test_every_allocated_resource_survives_loader(self):
  from boss_resources import install
  p,ram,_,_=create_runtime()
  report=install(ram,validate(default_project()))
  restored=kult(package(p,ram))[0]
  occupied=set()
  for allocation in report['allocations']:
   start=allocation['address'];end=start+allocation['size']
   self.assertFalse(occupied.intersection(range(start,end)))
   occupied.update(range(start,end))
   self.assertEqual(restored[start:end],ram[start:end],hex(start))
 def test_schedule_validation_and_custom_export(self):
  p=validate(default_project());self.assertEqual(p['boss']['subbosses'],list(ORDER)*2)
  self.assertEqual(p['boss']['guardians'],list(reversed(ORDER))*2)
  p['boss']['subbosses'][3]=ORDER[1];p['boss']['guardians'][5]=ORDER[2]
  original,ram,_,_=create_runtime(p)
  ram=kult(package(original,ram))[0]
  self.assertEqual(ram[SCHEDULE+3],64);self.assertEqual(ram[SCHEDULE+13],128)
  for invalid in ([],['missing']*8,ORDER[0]):
   p['boss']['guardians']=invalid
   with self.assertRaises(ValueError):validate(p)
if __name__=='__main__':unittest.main()

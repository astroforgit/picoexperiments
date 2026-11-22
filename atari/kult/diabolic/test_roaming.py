"""Actual 6502 timing, feints, shooting, timeout, export and wave progression."""
import json,subprocess,shutil,unittest,re
from pathlib import Path
from py65.devices.mpu6502 import MPU
from build import create_runtime,package,kult
from workshop import load_project
from boss_lab import call,move
class Roaming(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.p,cls.ram,_,_=create_runtime(load_project());cls.ram[0xc0e9]=2
 def scene(self,which=0,sector=0):
  c=MPU(memory=list(self.ram));m=c.memory
  m[0x4e75]=sector;m[0xfd04]=0;m[0x80:0x82]=list((0x4400+sector*192).to_bytes(2,'little'))
  m[0xfb8a]=26+which;m[0xfb8b]=19|64|(32 if which else 0);m[0xfc09]=8;c.a=m[0xfb8b]
  call(c,0xdf00)
  m[0xe957:0xe959]=[12,56];m[0xf0bf]=255;m[0x2d00]=2;m[0xd20a]=0
  return c
 def enter(self,c):
  for _ in range(30):
   call(c,0xdac0)
   if c.memory[0x2dc0] in (1,2):break
  self.assertEqual(c.memory[0x2d23],88)
 def test_unused_designs_and_export(self):
  decoded=kult(package(self.p,self.ram))[0]
  for sector in range(8):
   used=set(decoded[0xc25c+i*8+sector] for i in range(2))
   extras=[decoded[0x4bf0+i*8+sector] for i in range(2)]
   self.assertEqual(len(set(extras)),2);self.assertFalse(used.intersection(extras))
   for which in range(2):
    c=self.scene(which,sector);call(c,0x48c);self.assertEqual(c.a,extras[which])
 def test_key_nine_from_every_sector_and_next_wave(self):
  for sector in range(8):
   c=MPU(memory=list(self.ram));m=c.memory;m[0x4e75]=sector;m[0x2d7e]=9;m[0x74e0:0x74e8]=[16]*8
   call(c,0x3f50)
   self.assertEqual(m[0xfb8a],27);self.assertEqual(m[0x4e6e],1);self.assertEqual(m[0x2d20],4)
   self.assertEqual(m[0x4e6f]+256*m[0x4e70],1500)
   m[0x2dc0]=3;m[0x2d23]=128;call(c,0xdac0)
   self.assertEqual(m[0x74e0:0x74e8],[0]*8)
   m[0xd20f]=4;call(c,0x3f50)
   self.assertEqual(m[0xfb8a],28);self.assertEqual(m[0x4e6e],2)
   self.assertEqual(m[0x4e6f]+256*m[0x4e70],750)
 def test_real_time_twenty_and_ten_moves_and_visible_exit(self):
  for which,frames,moves in ((0,1500,20),(1,750,10)):
   for cadence in (3,5,7):
    c=self.scene(which);m=c.memory;self.enter(c)
    for frame in range(frames):
     call(c,0xa90)
     if frame%cadence==0:call(c,0xdac0)
    self.assertEqual(m[0x4e6f]+m[0x4e70]*256,0)
    self.assertEqual(m[0x4e74],moves)
    old=m[0x2d23];call(c,0xdac0)
    self.assertEqual(m[0x2dc0],3);self.assertLessEqual(m[0x2d23]-old,3)
    for _ in range(40):call(c,0xdac0)
    self.assertEqual(m[0x2dc0],10);self.assertEqual(m[0x2d22],0);self.assertEqual(m[0x4e6e],0)
 def test_feint_returns_then_moves_and_stays_inside_playfield(self):
  for which in (0,1):
   c=self.scene(which);m=c.memory;self.enter(c)
   for point in range(16):
    m[0x4e73]=point;positions=[]
    for step in range(25):
     m[0x4e71]=step;call(c,0xdac0);positions.append(tuple(m[0x2d23:0x2d25]))
     self.assertTrue(8<=m[0x2d23]<=88);self.assertTrue(16<=m[0x2d24]<=80)
    # Every direction, including vertical-only legs, advertises exactly 25%.
    origin,destination=positions[0],positions[-1]
    quarter=tuple(a+(b-a)//4 for a,b in zip(origin,destination))
    self.assertNotEqual(origin,quarter)
    for step in range(2,6):self.assertEqual(positions[step],quarter,(point,step))
    for step in range(7,12):self.assertEqual(positions[step],origin,(point,step))
    self.assertNotEqual(positions[0],positions[4]);self.assertEqual(positions[0],positions[9]);self.assertNotEqual(positions[0],positions[-1])
    self.assertLessEqual(max(abs(a[0]-b[0]) for a,b in zip(positions,positions[1:])),10)
 def test_dash_covers_left_edge_and_requires_repositioning(self):
  c=self.scene();m=c.memory;self.enter(c);positions=[]
  for point in range(16):
   m[0x4e73]=point
   for step in range(25):
    m[0x4e71]=step;call(c,0xdac0);positions.append(tuple(m[0x2d23:0x2d25]))
  self.assertGreaterEqual(len(set(positions)),70)
  self.assertEqual(min(x for x,y in positions),8)
  self.assertGreaterEqual(max(abs(a[0]-b[0]) for a,b in zip(positions,positions[1:])),10)
  # The previous route left a permanent safe strip at x=0. Every stationary
  # vertical position in that strip is now threatened during a full route.
  for player_y in range(0,113,7):
   self.assertTrue(any(20>x and player_y+16>y-16 and player_y<y+48 for x,y in positions))
 def test_interrupt_at_waypoint_boundary_does_not_teleport(self):
  c=self.scene();m=c.memory;self.enter(c)
  m[0x4e71]=24;m[0x4e72]=2;m[0x4e73]=0
  code=(Path(__file__).parent/'boss-roam.bin').read_bytes()
  boundary=0xa8a+code.index(bytes.fromhex('ec734e'))
  c.pc=0xdac0;c.stPushWord(0x1ff);interrupted=False
  for _ in range(10000):
   if c.pc==0x200:break
   if c.pc==boundary and not interrupted:
    state=(c.pc,c.a,c.x,c.y,c.p)
    call(c,0xa90)
    c.pc,c.a,c.x,c.y,c.p=state;interrupted=True
   c.step()
  self.assertTrue(interrupted);self.assertEqual(c.pc,0x200)
  self.assertEqual(m[0x4e73],1);self.assertEqual(m[0x4e71],0)
  self.assertEqual(m[0x2d23:0x2d25],[8,16])
 def test_sparse_aimed_single_shots_and_close_range_safety(self):
  c=self.scene();m=c.memory;self.enter(c);m[0x4e73]=0;m[0x4e71]=11
  call(c,0xdac0);self.assertEqual(m[0x2d10:0x2d14],[1,0,0,0]);self.assertEqual(m[0x2d14],m[0x2d23]);self.assertEqual(m[0x2d18],m[0x2d24]+16)
  self.assertEqual(m[0x2d88],3)
  m[0x2d10]=0;call(c,0xdac0);self.assertEqual(m[0x2d10],0)
  m[0x4e71]=0;call(c,0xdac0);m[0xe957]=80;m[0x4e71]=11;call(c,0xdac0);self.assertEqual(m[0x2d10],0)
 def test_death_pause_slow_time_and_kill(self):
  c=self.scene();m=c.memory;self.enter(c);m[0xf398]=3
  for _ in range(100):call(c,0xa90)
  self.assertEqual(m[0x4e6f]+256*m[0x4e70],1500)
  m[0xf398]=0;m[0x2d90]=150
  for _ in range(150):call(c,0xa90)
  self.assertEqual(m[0x4e71],16);self.assertEqual(m[0x4e6f]+256*m[0x4e70],1350)
  m[0x2d22]=0
  for _ in range(26):call(c,0xdac0)
  self.assertEqual(m[0x2dc0],10)
 def test_death_restarts_route_from_first_waypoint_without_teleport(self):
  for which,start in ((0,0),(1,8)):
   c=self.scene(which);m=c.memory;self.enter(c)
   for frame in range(400):
    call(c,0xa90)
    if frame%3==0:call(c,0xdac0)
   self.assertNotEqual((m[0x4e73],m[0x4e71]),(start,0))
   life=m[0x4e6f]+256*m[0x4e70]
   m[0xf398]=3;call(c,0xdac0)
   for _ in range(30):call(c,0xa90)
   self.assertEqual((m[0x4e73],m[0x4e71],m[0x4e72]),(start,0,0))
   self.assertEqual(m[0x4e6f]+256*m[0x4e70],life) # the encounter timer is kept
   m[0xf398]=0;positions=[];phases=[]
   for tick in range(200):
    call(c,0xa90);call(c,0xdac0);positions.append(tuple(m[0x2d23:0x2d25]));phases.append(m[0x2dc0])
    if m[0x2dc0] in (1,2) and len([p for p in phases if p in (1,2)])>40:break
   first=phases.index(next(p for p in phases if p in (1,2)))
   self.assertEqual(positions[first],(88,48),(which,positions[first-3:first+3]))
   jumps=[abs(a[0]-b[0])+abs(a[1]-b[1]) for a,b in zip(positions,positions[1:])]
   self.assertLessEqual(max(jumps[first-5:]),16,(which,positions[first-5:]))
 def test_avoidable_with_actual_ship_motion_and_no_protection(self):
  listing=(Path(__file__).parent/'space.lst').read_text()
  shots=int(re.search(r'^\s*\d+\s+([0-9A-F]{4})\s+Shots\s*$',listing,re.M)[1],16)
  for which in (0,1):
   for cadence in (3,5,7):
    c=self.scene(which);m=c.memory;self.enter(c)
    m[0xe957:0xe959]=[0,56];m[0xf0bf]=m[0x2d61]=0;births=0
    for tick in range((750 if which else 1500)//cadence+50):
     # Replan a reachable vertical route against the current aimed missile.
     # Actual movement and final collisions are executed by the original CPU code.
     states={m[0xe958]:0}
     for ahead in range(1,40):
      future=min(m[0x4e6f]+256*m[0x4e70],ahead*cadence)
      advances=(m[0x4e72]+future)//3
      point=(m[0x4e73]+(m[0x4e71]+advances)//25)&15
      step=(m[0x4e71]+advances)%25
      points=[[88, 48], [8, 16], [88, 80], [40, 16], [72, 64], [8, 80], [56, 32], [88, 16], [88, 48], [24, 80], [72, 16], [8, 48], [88, 64], [40, 16], [8, 64], [72, 80]]
      ease=[0, 2, 4, 4, 4, 4, 2, 0, 0, 0, 0, 0, 2, 4, 6, 8, 10, 12, 14, 16, 16, 16, 16, 16, 16]
      origin,target=points[point],points[(point+1)&15]
      bossx=origin[0]+(target[0]-origin[0])*ease[step]//16
      bossy=origin[1]+(target[1]-origin[1])*ease[step]//16-16
      following={}
      for y,first in states.items():
       for direction in (0,-1,1):
        ny=max(0,min(112,y+6*direction))
        bx=m[0x2d14]-3*ahead
        vy=m[0x2d1c] if m[0x2d1c]<128 else m[0x2d1c]-256
        by=m[0x2d18]+vy*ahead
        if m[0x2d10] and 0<=bx<20 and ny<=by<ny+16:continue
        if 20>bossx and ny+16>bossy and ny<bossy+64:continue
        following.setdefault(ny,direction if ahead==1 else first)
      self.assertTrue(following,'No reachable safe route')
      states=following
     action=min(states.items(),key=lambda item:abs(item[0]-56))[1]
     for _ in range(cadence):call(c,0xa90)
     move(c,m[0xe957],m[0xe958],0,action)
     before=m[0x2d10];call(c,0xdac0);births+=bool(m[0x2d10] and not before)
     call(c,shots)
     self.assertEqual(m[0xf398],0,(which,cadence,tick))
     if m[0x2dc0] in (1,2):self.assertFalse(20>m[0x2d23] and m[0xe958]+16>m[0x2d24]-16 and m[0xe958]<m[0x2d24]+48)
     if m[0x2dc0]==10:break
    self.assertEqual(m[0x2dc0],10);self.assertGreater(births,0)
 def test_browser_native_timeline_parity(self):
  traces=[]
  for which,duration in ((0,1500),(1,750)):
   c=self.scene(which);m=c.memory;self.enter(c);frames=[]
   for tick in range(duration//3+40):
    for _ in range(3):call(c,0xa90)
    call(c,0xdac0)
    frames.append([m[0x4e6f]+256*m[0x4e70],m[0x4e71],m[0x4e73],m[0x4e74],m[0x2d23],m[0x2d24],m[0x2dc0]])
    if m[0x2dc0]==10:break
   traces.append(dict(which=which,frames=frames))
  result=subprocess.run([shutil.which('node'),str(Path(__file__).parents[1]/'editor/roaming-parity.cjs')],input=json.dumps(dict(project=load_project(),sine=list(self.ram[0x7164:0x7264]),traces=traces)),text=True,capture_output=True)
  self.assertEqual(result.returncode,0,result.stderr)
if __name__=='__main__':unittest.main()

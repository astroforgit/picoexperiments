#!/usr/bin/env python3
"""Exercise the standalone XEX with the project's headless VBXE emulator."""
import json,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT.parent/'tools'))
from emu import Atari,load_labels
L=load_labels(ROOT/'intro.lab');manifest=json.loads((ROOT/'data/manifest.json').read_text());raw=(ROOT/'data/vram.bin').read_bytes()
a=Atari(ROOT/'dusiolek-intro.xex');a.boot()
assert bytes(a.vram[:0x7e000])==raw[:0x7e000], 'XEX bank upload'
a.run_frames(10);r=a.mem.ram
assert r[L['SCENE']]==0
a.run_frames(18);assert r[L['SCROLL']]==0 and r[L['PAGE_TICKS']]>0
# Keyboard pause, holding a key must not toggle repeatedly.
a.kbcode=0x21;a.skstat=0xfb;a.run_frames(2);assert r[L['PAUSED']]==1
before=r[L['PAGE_TICKS']];a.run_frames(20);assert r[L['PAGE_TICKS']]==before
# Fire advances once even while held, and preserves paused status.
a.kbcode=0xff;a.skstat=0xff;a.run_frames(2)
a.set_input(trig=1);a.run_frames(2);assert r[L['SCENE']]==1
a.run_frames(12);assert r[L['SCENE']]==1
a.set_input();a.run_frames(2)
(ROOT/'screenshots').mkdir(exist_ok=True)
for i,m in enumerate(manifest['scenes']):
 r[L['SCENE']]=i;a.call(L['SCENE_START'])
 if i==1:
  for tick,page in [(0,1),(79,1),(80,5),(159,5),(0,1)]:
   r[L['SCROLL']]=tick;a.call(L['UPDATE_SCROLL'])
   assert int.from_bytes(bytes(a.vram[0x7e028:0x7e02b]),'little')==page*256*160
   if tick==80:a.screenshot(ROOT/'screenshots/flower.png',scale=3)
 a.call(L['SCENE_START'])
 for pos in range(0,m['scroll_end'],40):
  addr=0x7e000+i*32+16
  actual=int.from_bytes(bytes(a.vram[addr:addr+3]),'little')
  assert actual==m['text_base']+pos*256
  page=raw[actual:actual+48*256]
  assert set(page[:8*256]+page[-8*256:])=={1}
  assert 2 in page and all(row==1 for j,row in enumerate(page) if j%256<6 or j%256>=250)
  if pos==0:a.screenshot(ROOT/f'screenshots/scene-{i+1}.png',scale=3)
  for tick in range(40):
   assert r[L['SCROLL']]==pos
   a.call(L['ADVANCE_SCROLL'])
 assert r[L['SCENE']]==(i+1)%5 and r[L['SCROLL']]==0
print('PASS bank loading, all verse margins and timing, pause, debounce, flower, looping')

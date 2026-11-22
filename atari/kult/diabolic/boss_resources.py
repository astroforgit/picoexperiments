"""Four full-animation bosses in shared, lossless zero-mask tile storage."""
from pathlib import Path
ROOT=Path(__file__).resolve().parent
MAPS=0x0800
LOW=0x0900
HIGH=0x09c5
SCHEDULE=0xc25c
ORDER=('boss-bone-dragon','boss-iron-manta','boss-void-kraken','boss-insect-queen')
# Only padding after assembled code, before the next live resource.
PADDING=(('boss-art',0x480,0x680),('boss-cache',0x1780,0x1800),
 ('boss-tools',0x300,0x480),('space',0x4000,0x43ff),
 ('encounters',0x3b00,0x3f50),('debug',0x3f50,0x4000),
 ('mixed',0x2420,0x2500),('meteors',0x2360,0x2400),
 ('boss',0x6550,0x6630),('banner',0x6630,0x6684),('hud',0x6384,0x6550),
 ('clock',0x2e00,0x2f00),('clock-hud',0x2f88,0x3000),
 ('lasers',0xdf00,0xe300),('title',0xe460,0xe7a4),
 ('abilities',0xce00,0xd000),('abilities-hud',0xe380,0xe460))
def encode(tile):
 out=bytearray()
 for i in range(0,32,8):
  group=tile[i:i+8];out.append(sum((v!=0)<<(7-j) for j,v in enumerate(group)))
  out.extend(v for v in group if v)
 return bytes(out)
def decode(ram,address):
 out=bytearray()
 for _ in range(4):
  mask=ram[address];address+=1
  for bit in range(7,-1,-1):
   if mask&(1<<bit):out.append(ram[address]);address+=1
   else:out.append(0)
 return bytes(out)
def tile_bytes(frame,tile):
 from workshop import pack
 return pack([frame[(tile//4*16+y)*64+tile%4*16+x] for y in range(16) for x in range(16)],16,16)
def install(ram,settings,write_files=False):
 import json
 from workshop import catalog
 tiles=[];maps=[]
 for boss_id in ORDER:
  boss=next(b for b in catalog()['bosses'] if b['id']==boss_id)
  assert len(boss['frames'])==4
  for frame in boss['frames']:
   for t in range(16):
    raw=tile_bytes(frame,t)
    if not any(raw):maps.append(0);continue
    if raw not in tiles:tiles.append(raw)
    maps.append(tiles.index(raw)+1)
 assert len(tiles)<=197, 'Boss tile pointer allocation exceeded'
 ram[0x800:0xa8a]=bytes(0x28a)
 ram[MAPS:MAPS+256]=bytes(maps)
 holes=[(HIGH+197+(ROOT/'boss-roam.bin').stat().st_size,0x1780)]
 for name,start,end in PADDING:
  used=(ROOT/(name+'.bin')).stat().st_size
  assert start+used<=end,(name,used)
  if start+used<end:holes.append((start+used,end))
 # These code paths were already bypassed: old wait-for-fire, shield counter,
 # plus the original guardian animator/hit handler and obsolete terrain UI.
 # Active decoder sections within those ranges are excluded below.
 holes.extend(((0xc217,0xc23b),(0xf466,0xf475),(0xfd84+(ROOT/'boss-source.bin').stat().st_size,0xfda5),
  (0xf4ad+(ROOT/'boss-unpack.bin').stat().st_size,0xf51a),
  (0xfdb1+(ROOT/'boss-draw.bin').stat().st_size,0xfe27),(0xfe3f,0xfe83),(0xf844,0xf85b),
  (0xc163,0xc18a),(0xc190,0xc1a5),(0xc1c2,0xc1d2),(0xc1f4,0xc202),(0xf9ef,0xf9f9),
  (0xc23c,0xc25c),(0xc2c3,0xc303)))
  # Graphics of retired enemy slots (workshop.RETIRED_SLOTS); no wave uses them.
 from workshop import RETIRED_SLOTS
 # Slots 0-1 hold the bottom panel's weapon icons (hud_art.HUD_PATTERNS),
 # slot 3 the main-menu text, the others the high-score code (scores.asm).
 for slot in RETIRED_SLOTS:
  if slot in (0,1,3,5,6,11,21,25):continue
  start=0x4f80+slot*128;ram[start:start+128]=bytes(128);holes.append((start,start+128))
 holes.extend(((0xeb28,0xeb46),(0xed1d,0xed58),(0xf8df,0xf908)))
 original_holes=holes.copy();allocations=[]
 for index,raw in sorted(enumerate(tiles),key=lambda p:-len(encode(p[1]))):
  data=encode(raw)
  candidates=[(start>=0x8000,end-start,i) for i,(start,end) in enumerate(holes) if end-start>=len(data)]
  assert candidates, f'Boss tile {index} needs {len(data)} bytes; remaining {holes}'
  _,_,hole=min(candidates);start,end=holes[hole];holes[hole]=(start+len(data),end)
  ram[start:start+len(data)]=data;ram[LOW+index]=start&255;ram[HIGH+index]=start>>8
  allocations.append(dict(tile=index,address=start,size=len(data)))
  assert decode(ram,start)==raw
 ram[SCHEDULE:0xc271]=bytes(0xc271-SCHEDULE)
 ram[SCHEDULE:SCHEDULE+16]=bytes(ORDER.index(b)*64 for key in ('subbosses','guardians') for b in settings['boss'][key])
 for sector in range(8):
  used={settings['boss'][k][sector] for k in ('subbosses','guardians')}
  remaining=[b for b in ORDER if b not in used]
  for which in range(2):ram[0x4bf0+sector+which*8]=ORDER.index(remaining[which])*64
 report=dict(frames=16,uniqueTiles=len(tiles),rawTileBytes=len(tiles)*32,
  compressedTileBytes=sum(a['size'] for a in allocations),mapsBytes=256,pointerBytes=394,
  scratchBytes=0,scheduleBytes=32,remainingBytes=sum(b-a for a,b in holes),
  storageRanges=original_holes,allocations=allocations)
 if write_files:(ROOT/'boss-memory.json').write_text(json.dumps(report,indent=2)+'\n')
 return report

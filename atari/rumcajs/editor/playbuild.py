"""Build the editor's in-memory level snapshot without touching the saved game."""
import json
import re
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from terrain import rasterize
from cave import RELIEF_IDS

ORDER = (5,4,0,1,2,3)

def starting_position(root, area, records):
    if area == 0:
        return 380,1000
    tiles = rasterize(records)
    flags = (root/'insp/neatonexus/flags.bin').read_bytes()
    def solid(x,y):
        tile = tiles[y*256+x]
        return tile in RELIEF_IDS or bool(flags[tile]&1)
    _,bx,by,width,height = records[0]
    # Prefer the entrance from the previous area; the eastern areas enter low.
    candidates = ((x,y) for x in range(max(1,bx), min(255,bx+width-1))
                  for y in range(max(2,by), min(128,by+height-1))
                  if solid(x,y) and all(not solid(col,row) for col in (x-1,x)
                                       for row in (y-1,y-2)))
    point=min(candidates,key=lambda p:(p[0]-bx)*8+abs(p[1]-120),default=None)
    if point is None:
        raise ValueError('This area needs an open ledge for a playtest start.')
    return point[0]*8,point[1]*8

def build_preview(root, levels, area, solve=False, cave_demo=False):
    x,y=(170,984) if cave_demo else starting_position(root,area,levels[area])
    with tempfile.TemporaryDirectory(prefix='rumcajs-web-') as tmp:
        base=Path(tmp)
        stage=base/'atari/rumcajs'
        stage.mkdir(parents=True)
        (base/'scrip').symlink_to(root.parents[1]/'scrip')
        for folder in ('nexus','insp','sprites'):
            shutil.copytree(root/folder,stage/folder,ignore=shutil.ignore_patterns('__pycache__'))
        for name in ('build.sh','forest.png','vbxe-loader.asm'):
            (stage/name).symlink_to(root/name)
        (stage/'nexus/levels.json').write_text(json.dumps(levels,separators=(',',':')))
        env=dict(os.environ,RUM_PLAY_ZONE=str(ORDER.index(area)),RUM_PLAY_X=str(x),RUM_PLAY_Y=str(y))
        run=subprocess.run(['sh','build.sh'],cwd=stage,env=env,stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT,text=True,timeout=90)
        if run.returncode:
            raise ValueError('Playtest build failed. '+run.stdout[-1200:])
        image=(stage/'rumcajs.xex').read_bytes()
        if solve:
            labels=(stage/'gen/nexus.lbl').read_text()
            symbols={name:int(addr,16) for addr,name in re.findall(r'^al ([0-9A-Fa-f]+) \.(_\w+)$',labels,re.M)}
            fields=('update','zone','px','py','vy','ground','hp','respawn','winning','bombs','keys','switchdir')
            header={name:symbols['_'+name] for name in fields}
            return json.dumps(header).encode()+b'\n'+image
        return image

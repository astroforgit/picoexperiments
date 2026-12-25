"""Bundle the current VBXE build and its editable tables into an offline HTML file."""
import argparse
import base64
import io
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
from PIL import Image

HERE = Path(__file__).resolve().parent
GAME = HERE.parent
SLOTS = 16
ART = sorted(p.stem for p in (HERE/'art').glob('*.png'))


def encoded(data):
    return base64.b64encode(data).decode('ascii')


def png(image):
    stream = io.BytesIO()
    image.save(stream, 'PNG')
    return 'data:image/png;base64,' + encoded(stream.getvalue())


def template(directory):
    for path in GAME.glob('*.asm'):
        shutil.copy(path, directory)
    main=directory/'praxis.asm'
    main.write_text('CARTRIDGE_HULLS=1\n'+main.read_text())
    gen = directory/'gen'
    shutil.copytree(GAME/'gen', gen)
    for filename, columns in [
        ('tables.asm', ['worldlo','worldhi','spawnx','spawntype']),
        ('behaviour.asm', ['event_cfg','entry_dx','entry_dy','entry_dx_hi','entry_dy_hi'])
    ]:
        path = gen/filename
        source = path.read_text()
        for column in columns:
            source, n = re.subn(r'(?m)^('+column+r'\n(?: dta [^\n]*\n)+)',r'\g<1> :'+str(SLOTS)+' dta 0\n',source)
            assert n == 1, column
        if filename == 'tables.asm':
            # Only the stock port interprets epat. VBXE dispatches via event_cfg.
            source, n = re.subn(r'(?m)^pattern\n(?: dta [^\n]*\n)+','pattern = spawntype\n',source)
            assert n == 1
            source = re.sub(r'eventcount = (\d+)',lambda m:'eventcount = '+str(int(m[1])+SLOTS),source)
        path.write_text(source)
    assembler = os.getenv('MADS') or shutil.which('mads') or str(Path.home()/'.local/bin/mads')
    subprocess.run([assembler,'praxis.asm','-o:editor.xex','-t:editor.lab'],cwd=directory,check=True)
    labels = {key:int(addr,16) for addr,key in re.findall(r'^\w+\s+([0-9A-F]+)\s+(\w+)$',(directory/'editor.lab').read_text(),re.M)}
    return (directory/'editor.xex').read_bytes(),labels


def bundle(directory):
    data,labels = template(directory)
    cpu, video = {}, {}
    pos = 0
    bank = None
    while pos < len(data):
        start, = struct.unpack_from('<H', data, pos)
        if start == 65535:
            pos += 2
            continue
        end, = struct.unpack_from('<H', data, pos+2)
        pos += 4
        size = end-start+1
        assert size > 0 and pos+size <= len(data)
        if start == labels['BANKNUM'] and size == 1:
            bank = data[pos]
        if start == 0xa000 and size == 4096 and bank is not None:
            video[bank] = pos
        else:
            cpu.update((start+i,pos+i) for i in range(size))
        pos += size

    def offset(key):
        return cpu[labels[key.upper()]]

    def read(key,i=0):
        return data[offset(key)+i]

    def word(key,i):
        return read(key+'lo',i)+256*read(key+'hi',i)

    def signed(axis,i):
        raw = read('entry_'+axis,i)+256*read('entry_'+axis+'_hi',i)
        return raw-65536 if raw>=32768 else raw

    def pose(idx):
        addr = read('srclo',idx)+256*read('srcmid',idx)+65536*read('srchi',idx)
        w,h = read('widths',idx),read('heights',idx)
        return [addr,w,h]

    pal = list(data[offset('pal'):offset('pal')+192])
    def sprite_icon(idx):
        addr,w,h = pose(idx)
        pixels = bytes(data[video[a//4096]+a%4096] for a in range(addr,addr+w*h))
        im = Image.frombytes('P',(w,h),pixels)
        im.putpalette(pal+[0]*(768-len(pal)))
        im.info['transparency']=0
        return png(im)

    count = labels['EVENTCOUNT']-SLOTS
    events = [dict(scroll=word('world',i),x=read('spawnx',i),dx=signed('dx',i),dy=signed('dy',i),cfg=read('event_cfg',i)&127) for i in range(count)]
    configs = {}
    types = {}
    for i,event in enumerate(events):
        cfg = event['cfg']
        t = read('spawntype',i)
        configs[cfg] = dict(type=t,pattern=original_patterns[i],hp=read('cfg_hp',cfg)+256*read('cfg_hp_hi',cfg))
        if t==1:
            skin=read('fighter_skin',cfg)
            if skin:
                configs[cfg]['skin']=next(k for k in ART if labels.get('WAVE_'+k.upper().replace('-','_'))==skin)
        if t in types:
            continue
        base = read('enemytype',t)
        ids = {base} | {read('turretpose'+str(j),t) for j in range(3)}
        if t==1:
            ids.update(labels[k] for k in ('FIGHTERPOSE0','FIGHTERPOSE1'))
            ids.update(labels['WAVE_'+k.upper().replace('-','_')] for k in ART if 'WAVE_'+k.upper().replace('-','_') in labels)
        base_addr,w,h=pose(base)
        poses=[]
        for idx in sorted(ids):
            addr,pw,ph=pose(idx)
            overlay=[]
            # Preserve the moving cartridge gun barrel over replacement bases.
            if t in (2,3,10) and idx!=base and (pw,ph)==(w,h):
                for j in range(w*h):
                    a,b=addr+j,base_addr+j
                    ink=data[video[a//4096]+a%4096]
                    if ink and ink!=data[video[b//4096]+b%4096]:
                        overlay.append([j,ink])
            poses.append([pose(idx),pose(read('flash_pose',idx)),overlay])
        types[t] = dict(icon=sprite_icon(base),width=w,height=h,poses=poses)
    art = {}
    for name in ART:
        im = Image.open(HERE/'art'/(name+'.png'))
        art[name] = dict(icon=png(im),pixels=[0 if c==0 else c+31 for c in im.getdata()],width=im.width,height=im.height)
    keys = 'starting_pilot fighter_skin worldlo worldhi spawnx spawntype event_cfg entry_dx entry_dx_hi entry_dy entry_dy_hi cfg_hp cfg_hp_hi'.split()
    defaults=json.loads((HERE/'default-hulls.json').read_text())
    flight={axis:[[read('jet_phase'+str(phase),stick) for phase in range(2)] for stick in sticks]
            for axis,sticks in [('cruise',(11,15,7)),('up',(10,14,6)),('down',(9,13,5))]}
    flight['hit']=[[normal,labels['LOSS_HULL'+str(i)]] for i,normal in enumerate((0,3,5))]
    player_ships={}
    for name,frames in json.loads((GAME/'gen/player-frames.json').read_text()).items():
        previews={}
        for key,ink in frames.items():
            addr,w,h=pose(int(key))
            im=Image.frombytes('P',(w,h),base64.b64decode(ink))
            im.putpalette(pal+[0]*(768-len(pal)))
            im.info['transparency']=0
            previews[key]=png(im)
        player_ships[name]=dict(previews=previews)
    player_poses={key:pose(int(key)) for key in frames}
    import sys
    sys.path.insert(0,str(GAME/'tools'))
    from briefing import CREW
    crew={ship:dict(name=name,role=role,portrait=png(Image.open(GAME/'art/briefing'/(pic+'.png'))))
          for pic,name,role,ship,_ in CREW}
    player_ships={ship.lower().replace(' ','-'):player_ships[ship.lower().replace(' ','-')] for ship in crew}
    return dict(crew=crew,defaultPilot=list(player_ships)[read("starting_pilot")],playerShips=player_ships,playerPoses=player_poses,playerFlight=flight,player=sprite_icon(read("jet_phase0",15)),xex=encoded(data),cpu={k:offset(k) for k in keys},banks=video,types=types,art=art,configs=configs,events=events,capacity=count+SLOTS,
                defaults=defaults,map='data:image/png;base64,'+encoded((GAME/'pico/stage_map.png').read_bytes()))


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    args=parser.parse_args()
    # The padded template omits the redundant run-time pattern column.
    section=(GAME/'gen/tables.asm').read_text().split('\npattern\n')[1]
    original_patterns=[int(x) for row in re.findall(r' dta ([\d,]+)',section.split('\neventcount')[0]) for x in row.split(',')]
    with tempfile.TemporaryDirectory() as temp:
        model=bundle(Path(temp))
    html=(HERE/'editor.html').read_text().replace('/*__MODEL__*/',json.dumps(model,separators=(',',':'))).replace('/*__SCRIPT__*/',(HERE/'editor.js').read_text())
    args.output.write_text(html,encoding='utf8')

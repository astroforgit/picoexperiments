from pathlib import Path
import re, json, math
from PIL import Image
import pico_convert as pc

root = Path(__file__).resolve().parents[1]
out, build = root/'pico', root/'build'
build.mkdir(exist_ok=True)
raw = pc.cart_bytes(next(out.glob('*.p8.png')))
_, p8, code = pc.build_p8(raw)
glyph = dict(zip([131,139,142,145,148,151],['⬇️','⬅️','🅾️','➡️','⬆️','❎']))
glyph.update({21:'‖',22:'◀',29:'。',30:'゛',31:'゜'})
utf = ''.join(glyph.get(c,chr(c)) for c in code).encode()
music = []
for i in range(0x3100,0x3200,4):
    a=raw[i:i+4]
    music.append('%02x %s'%(sum((b>>7)<<n for n,b in enumerate(a)),bytes(b&127 for b in a).hex()))
(out/'feather.p8').write_bytes(p8.replace(code,utf,1).split(b'__music__\n')[0]+b'__music__\n'+'\n'.join(music).encode()+b'\n')
(out/'feather.lua').write_bytes(utf)
(out/'cart.bin').write_bytes(raw[:32768])
world = raw[8192:12288]+raw[4096:8192]
flags=raw[12288:12544]
pal=['000000','1d2b53','7e2553','008751','ab5236','5f574f','c2c3c7','fff1e8','ff004d','ffa300','ffec27','00e756','29adff','83769c','ff77a8','ffccaa']
def pixel(x,y):
    return raw[64*y+x//2]>>(4*(x%2))&15
sheet=Image.new('P',(128,128))
sheet.putpalette(bytes.fromhex(''.join(pal)))
sheet.putdata([pixel(x,y) for y in range(128) for x in range(128)])
sheet.save(out/'sprites.png')
atlas=Image.new('P',(1024,512)); atlas.putpalette(sheet.getpalette())
for i,t in enumerate(world):
    if t:
        x=t%16*8;y=t//16*8
        atlas.paste(sheet.crop((x,y,x+8,y+8)),(i%128*8,i//128*8))
atlas.save(out/'map.png')
for name,data in [('flags',flags),('map',world),('sfx',raw[0x3200:0x4300]),('music',raw[0x3100:0x3200])]:
    (out/(name+'.bin')).write_bytes(data)

# The author's key/value serializer nests tables between GS and RS.
def table(s):
    it=iter(s+'\x1e')
    def read():
        obj={}; token=''
        for c in it:
            if c=='\x1e': return obj
            if c=='\x1d': obj[token]=read()
            elif c=='\x1f':
                value=''.join(iter(lambda:next(it),'\x1f'))
                try: value=float(value)
                except ValueError: pass
                obj[token]=value
            else:
                token+=c
                continue
            token=''
    return read()
levels=[]
for key in [b'levels',b'tut_levels']:
    group=code.split(key+b'={',1)[1].split(b'}',1)[0]
    levels.extend(table(s.decode('latin1')) for s in re.findall(b'"([^"]*)"',group))
assert len(levels)==34
(out/'rooms.json').write_text(json.dumps(levels,indent=2))
records=[]; rooms=[]; points=[]; hints=[]
for lv in levels:
    x,y,w,h=[int(lv[k]) for k in ('x','y','w','h')]
    start=len(records); hint=[]
    for group in ('objects','objects2'):
        for obj in lv.get(group,{}).values():
            typ=obj['cr']; gx=obj['x']; gy=obj['y']
            if typ=='text':
                hint.append(obj['t']);continue
            if typ!='saw': gx*=8;gy*=8
            ax=round(gx-x*8);ay=round(gy-y*8)
            kind={'saw':1 if obj.get('sm') else 2,'collectable':3,'saw_cannon':4,'lavaflow':5}[typ]
            motion=rate=param=count=initial=0
            if 'l' in obj:
                motion=1;param=len(points)
                path=list(obj['l'].values());count=len(path)-1
                for p in path: points.append((int(p['x']-8*x),int(p['y']-8*y)))
                rate=round(obj['s']*2*4096)
            elif 'r' in obj:
                motion=2;param=int(obj['r']);rate=round(obj['s']*2*4096);initial=round(obj.get('ap',0)*4096)
            elif kind==4:
                param=int(obj['d']);count=int(obj.get('s',60));initial=int(obj.get('id',0))
            elif kind==5:
                param=0; entered=False
                for ty in range(int(gy/8),y+h+1):
                    solid=ty<64 and bool(flags[world[ty*128+int(gx/8)]]&1)
                    if entered and solid: break
                    entered|=not solid
                param=max(1,(ty-y)*8-ay-5);count=int(obj.get('flows',1))
                rate=max(1,round(obj.get('s',.11)*16/param*4096))
                initial=int(obj.get('p',0)*4096);motion=round(obj.get('fsize',1)*100)
            records.append((kind,ax,ay,motion,rate,param,count,initial,int(bool(obj.get('f')))))
    rooms.append((x,y,w,h,round(lv['px']*8+4),round((lv['py']+1)*8),int(bool(lv.get('facing_left'))),start,len(records)-start))
    hints.append(hint)
def array(name,typ,rows):
    return 'const '+typ+' '+name+'[]={\n'+',\n'.join('{'+','.join(map(str,row))+'}' for row in rows)+'\n};\n'
# Fixed saws share compact coordinate tables between collision and stock video.
fixed=[]; active=[]; runtime_rooms=[]; fixed_index=[]
for room in rooms:
    first,count=room[-2:]
    fixed_index.append(len(fixed));start=len(active);mobile=[]
    for record in records[first:first+count]:
        kind,x,y,motion=record[:4]
        if kind<=2 and not motion:
            fixed.append((x-8,y-6,19 if kind==1 else 0))
        else:
            mobile.append(record)
    leaders={}
    for record in sorted(mobile,key=lambda r:r[0]>2):
        kind,x,y,motion,rate,path,n,initial,flood=record
        follower=0
        if kind<=2 and motion==1:
            pts=points[path:path+n+1]
            if len({px for px,py in pts})==1:
                key=(rate,initial,tuple(py for px,py in pts))
                follower=leaders.get(key,0)
                leaders.setdefault(key,len(active)-start+1)
                if follower:record=(kind,pts[0][0],y,motion,rate,path,n,initial,flood)
        active.append((*record,follower))
    runtime_rooms.append((*room[:-2],start,len(active)-start))
fixed_index.append(len(fixed))
assert len(fixed)<256
def bytes_table(name,values):
    return 'const u8 '+name+'[]={'+','.join(str(v&255) for v in values)+'};\n'
header=array('rooms','Room',runtime_rooms)+array('actors','Actor',active)+array('points','Point',points)
header+=bytes_table('fixed_index',fixed_index)
for name,col,shift in [('leftlo',0,0),('lefthi',0,8),('toplo',1,0),('tophi',1,8),('radius_offset',2,0)]:
    header+=bytes_table(name,[r[col]>>shift for r in fixed])
(build/'rooms.h').write_text(header)
(build/'sine.bin').write_bytes(bytes(round(math.sin(i*math.pi/128)*127)&255 for i in range(256)))
# Store ordinary tiles and a compact set of reflected animated poses.
poses=[(t,0,0) for t in range(128)]
for t in [0,1,2,3,4,5,6,7,8,10,16,24,22,23]:
    for fx,fy in [(1,0),(0,1),(1,1)]: poses.append((t,fx,fy))
stock_colors=[0,1,1,2,2,1,3,3,2,2,3,0,3,1,3,3]
sprites=bytearray(); packed=bytearray()
for t,fx,fy in poses:
    for y in range(8):
        row=[pixel(t%16*8+(7-x if fx else x),t//16*8+(7-y if fy else y)) for x in range(8)]
        sprites.extend(0 if c==11 else (c or 16) for c in row)
        for k in (0,4): packed.append(sum(stock_colors[c]<<(6-2*j) for j,c in enumerate(row[k:k+4])))
(build/'tiles-color.bin').write_bytes(sprites)
(build/'tiles-stock.bin').write_bytes(packed)
opacity=bytes(sum((sprites[i+j]!=0)<<(7-j) for j in range(8)) for i in range(0,len(sprites),8))
(build/'opacity.bin').write_bytes(opacity[:32*8]+opacity[128*8:]+opacity[122*8:123*8]+opacity[85*8:86*8]+opacity[90*8:91*8])
(build/'palette.bin').write_bytes(bytes.fromhex(''.join(pal)+pal[0]))
(build/'pitch.bin').write_bytes(bytes(min(255,round(63921/(2*65.406*2**(p/12))-1)) for p in range(64)))
print(len(rooms),'rooms,',len(records),'actors,',len(points),'path points')

# Each back-reference stores a ten-bit distance and a five-bit length.
stream=bytearray(); offsets=[]
for lv in levels:
    x,y,w,h=[int(lv[k]) for k in ('x','y','w','h')]
    data=b''.join(world[r*128+x:r*128+x+w] for r in range(y,y+h))
    offsets.append(len(stream))
    i=0
    while i<len(data):
        best=distance=0
        for j in range(i):
            n=0
            while n<34 and i+n<len(data) and data[i+n]==data[j+n]: n+=1
            if n>best: best,distance=n,i-j
        if best>=3:
            stream.extend((128+((best-3)<<2)+(distance>>8),distance&255)); i+=best
        else: stream.append(data[i]);i+=1
(build/'maps.bin').write_bytes(stream)
(build/'map-index.h').write_text('const u16 mapoffset[]={'+','.join(map(str,offsets))+'};')

from views import compile_views
compile_views(build, rooms, records, world, sprites, stock_colors)

assert {r[5] for r in active if r[0]<=2 and r[3]==2} <= {10,16,18}
assert max(r[-1] for r in runtime_rooms)<=16

# Four alignments of each 16-pixel saw. Each row has five keep masks and
# five packed color bytes, ready to composite onto the ANTIC bitmap.
big=bytearray()
for phase in (0,1):
    for shift in range(4):
        for y in range(16):
            keep=[255]*5; paint=[0]*5
            for x in range(16):
                color=sprites[(22+phase)*64+min(y,15-y)*8+min(x,15-x)]
                if color:
                    col,bits=divmod(x+shift,4);bits=6-bits*2
                    keep[col]&=~(3<<bits)
                    paint[col]|=stock_colors[color%16]<<bits
            big.extend(keep+paint)
(build/'big-stock.bin').write_bytes(big)

"""Compile runtime map strips, composite sprite frames and scroll-triggered encounters."""
import base64
import json
import re
from pathlib import Path
from organic import organic_surface
from art import water_rgb, palette, terrain_tile, glyph, GLYPHS
from PIL import Image, ImageDraw
root = Path(__file__).resolve().parents[1]
out = root/'gen'
out.mkdir(exist_ok=True)
raw = (root/'pico/runtime.bin').read_bytes()
sheet = Image.new('L',(128,128))
sheet.putdata([c for b in raw[:8192] for c in (b&15,b>>4)])
def parse(text):
    # Tables mix positional fields with named fields and omit commas after braces.
    stack = [{}]
    positions = [1]
    for token in re.findall(r'[^,{}]*[{},]|[^,{}]+$',text+','):
        value, sep = token[:-1], token[-1]
        if value or sep == '{':
            key, eq, val = value.partition('=')
            if not eq:
                val,key=value,positions[-1]
                positions[-1]+=1
            v = {} if sep=='{' else val.strip()
            stack[-1][key]=v
            if sep=='{':
                stack.append(v)
                positions.append(1)
        if sep=='}':
            stack.pop()
            positions.pop()
    return stack[0]
defs=parse((root/'pico/definitions.txt').read_text('latin1'))
level=parse((root/'pico/level.txt').read_text('latin1'))['l1']
def ref(v):
    return defs[v[1:]] if isinstance(v,str) and v.startswith('$') else v
def items(d):
    return [v for k,v in d.items() if isinstance(k,int)]
vram=bytearray(0x80000)
tables={}
def table(name,values):
    tables[name]=list(values)
def put(addr,data):
    vram[addr:addr+len(data)]=data
# Reproduce the cart's MEMCPY row permutation and its 16-tile-wide map.
tile=raw[8192:12288]
rows=[bytes(128)]+[tile[(31-i)*128:(32-i)*128] for i in tile[:128]]
terrain={}
row_ids=[]
for block in rows:
    if block not in terrain:
        idx=len(terrain)
        terrain[block]=idx
        img=Image.new('L',(128,64))
        for n,t in enumerate(block):
            img.paste(terrain_tile(sheet,raw,defs,t,n%16),(n%16*8,n//16*8))
        put(0x20000+idx*8192,organic_surface(img,block).tobytes())
    row_ids.append(terrain[block])
stage=Image.new('P',(128,6464))
stage.putpalette(palette(defs)+[0]*(768-len(palette(defs))))
for n,idx in enumerate(row_ids[:101]):
    offset=0x20000+idx*8192
    strip=Image.frombytes('P',(128,64),bytes(vram[offset:offset+8192]))
    stage.paste(strip,(0,n*64))
stage.save(root/'pico/stage_map.png')
table('quarter_lo',[(i*i//4)&255 for i in range(512)])
table('quarter_hi',[(i*i//4)>>8 for i in range(512)])
table('pal',palette(defs))
table('water_phases',[b for phase in range(4) for b in water_rgb(phase)])
table('mapblock',row_ids)
for name,offset,size in [('shots',0,12),('bullets',12,64)]:
    addresses=[0x9800+(i+offset)*21 for i in range(size)]
    table(name+'_low',[a&255 for a in addresses])
    table(name+'_high',[a>>8 for a in addresses])
cursor=0x10000
sprites=[]
def sprite(img):
    global cursor
    w,h=img.size
    sprites.append((cursor,w,h))
    put(cursor,img.tobytes())
    cursor+=w*h
    return len(sprites)-1
def composite(frame):
    canvas=Image.new('L',(128,128))
    for piece in items(frame):
        if not isinstance(piece,dict) or 6 not in piece: continue
        x,y,w,h,dx,dy=[int(float(piece[k])) for k in range(1,7)]
        im=sheet.crop((x,y,x+w,y+h))
        if 'tA' in piece: im=im.transpose(Image.FLIP_LEFT_RIGHT)
        if 'tC' in piece: im=im.transpose(Image.FLIP_TOP_BOTTOM)
        canvas.paste(im,(64+dx,64+dy),im.point(lambda c:255 if c else 0))
    return canvas.crop(canvas.getbbox()) if canvas.getbbox() else Image.new('L',(1,1))
def art_sprite(name):
    # Editor artwork stores PICO-8 inks plus one; the game keeps them at palette 32-63.
    with Image.open(root/'editor/art'/(name+'.png')) as im:
        return Image.frombytes('L',im.size,bytes(c+31 if c else 0 for c in im.getdata()))
ship_palette=[0]+[int(defs['e1'][j]) for j in range(1,16)]+[0]*240
# Symmetric padding preserves the fighter's original centre in every bank pose.
def flight_frame(hull, plume):
    w,h=hull.size
    im=Image.new('L',(w,h+8))
    # The original engine mount is at x=-2, y=5 relative to the fighter.
    # Keep the hull's centre and the blit's existing bounding box.
    im.paste(plume,(w//2-2,min((h+8)//2+5,im.height-plume.height)))
    im.paste(hull,(0,4),hull.point(lambda c:255 if c else 0))
    return im
# A twin-boom interceptor drawn at native resolution. The six poses retain
# the renderer's existing bank indices and the centre-mounted exhaust.
def interceptor(rows):
    inks={'.':0,'d':33,'s':45,'t':44,'w':39,'g':42,'o':41}
    assert len({len(row) for row in rows})==1
    return Image.frombytes('L',(len(rows[0]),len(rows)),bytes(inks[c] for row in rows for c in row))

level_hull=interceptor([
    '..g......g..',
    '..w..ww..w..',
    '..s..tt..s..',
    '.dw.dttd.wd.',
    '.swdsoosdws.',
    'dsswgoogwssd',
    'swsssoosssws',
    'dsd.dssd.dsd',
    '.d..soos..d.',
])
bank_hull=interceptor([
    '...g......',
    '...w...g..',
    '...s.w.w..',
    '..dwtt.s..',
    '..swttdw..',
    '.dwsogsd..',
    'dswsooowd.',
    'swsssoosws',
    'dsd.dssd.d',
    '.d..soo...',
])
shallow_hull=interceptor([
    '..g.....g..',
    '..w..w..w..',
    '..s.tt..s..',
    '.dw.ttd.wd.',
    '.swdoosdws.',
    'dswgoogwssd',
    'swsssoossws',
    'dsd.dssd.ds',
    '.d..soo..d.',
])
interceptor_hulls=[bank_hull,shallow_hull,level_hull,level_hull,
       shallow_hull.transpose(Image.FLIP_LEFT_RIGHT),bank_hull.transpose(Image.FLIP_LEFT_RIGHT)]
plumes={direction:[composite(f) for f in items(frames)]
        for direction,frames in defs['tY'].items()}
player_hulls={'interceptor':interceptor_hulls}
ship_order=('kestrel','luna-ray','interceptor','sunhammer','needlefin','blue-wasp','lamplighter')
for name in ship_order:
    if name=='interceptor':continue
    sheet_path=root/'editor/player-art'/(name+'.png')
    with Image.open(sheet_path) as strip:
        left,neutral,right=[Image.frombytes('L',box.size,box.tobytes()) for box in
                          (strip.crop((0,0,10,10)),strip.crop((10,0,22,9)),strip.crop((22,0,32,10)))]
    player_hulls[name]=[left,left.resize((11,9),Image.NEAREST),neutral,neutral,
                        right.resize((11,9),Image.NEAREST),right]
player_frames={name:{} for name in ship_order}

def player_sprite(bank,plume=None):
    frames={}
    for name,poses in player_hulls.items():
        hull=poses[bank]
        frames[name]=flight_frame(hull,plume) if plume is not None else hull.point(lambda c:39 if c else 0)
    idx=sprite(frames['kestrel'])
    for name,im in frames.items():
        player_frames[name][idx]=base64.b64encode(im.tobytes()).decode('ascii')
    return idx

jet_poses={}
for phase in range(2):
    for pose in range(6):
        jet_poses[2,phase,pose]=player_sprite(pose,plumes[2][phase])
def pad_tower(im):
    # Room for a wider gun tower than the cartridge's seven columns.
    wide=Image.new('L',(11,im.height))
    wide.paste(im,((11-im.width)//2,0))
    return wide
enemy_sprites=[]
hp=[]
for i,ent in enumerate(items(defs['l0']),1):
    obj=ref(ent)
    frames=ref(obj.get('nw',{}))
    im=composite(ref(frames[1])) if 1 in frames else Image.new('L',(1,1))
    if i in (2,3,10):
        im=im.point([0]+[int(defs['oT'][j]) for j in range(1,16)]+[0]*240)
    if obj.get('R')=='$nG':
        mapping=[0]+[int(defs['e1'][j]) for j in range(1,16)]
        for k,v in defs['oP'][1].items(): mapping[int(k)]=int(v)
        im=im.point(mapping+[0]*240)
    if i==10: im=pad_tower(im)
    enemy_sprites.append(sprite(im))
    hp.append(max(1,min(120,int(float(obj.get('M',1) or 1)))))

# Cache the small fighter's other poses and the ground batteries with their gun
# barrels assembled from the cart's turret graphics. Each still takes one blit.
fighter=ref(defs['l0'][1])
for i,frame in enumerate(items(fighter['nw'])[1:]):
    tables['fighterpose'+str(i)]=sprite(composite(frame).point(ship_palette))
turret_sets={}
for t in (2,3,10):
    obj=ref(defs['l0'][t])
    frame=ref(obj['nw'])[1]
    if not any('tP' in piece for piece in items(frame) if isinstance(piece,dict)): continue
    base=composite(frame)
    if t==10: base=pad_tower(base)
    arr=[]
    for direction in (-1,0,1):
        im=base.copy()
        mount=items(obj.get('nb',{}))[0]
        cx=max(2,min(im.width-3,im.width//2+int(mount[1])))
        cy=max(2,min(im.height-5,im.height//2+int(mount[2])))
        barrel=sheet.crop((37+(direction+2)*4,18,41+(direction+2)*4,21))
        cap=sheet.crop((77,36,83,41))
        for j in range(3):
            im.paste(barrel,(cx-2+direction*j,cy+j),barrel.point(lambda c:255 if c else 0))
        im.paste(cap,(cx-2,cy-2),cap.point(lambda c:255 if c else 0))
        arr.append(sprite(im.point([0]+[int(defs['oT'][j]) for j in range(1,16)]+[0]*240)))
    turret_sets[t]=arr
for i in range(3):
    table('turretpose'+str(i),[0]+[turret_sets.get(t,[enemy_sprites[t-1]]*3)[i] for t in range(1,13)])
table('enemytype',[0]+enemy_sprites)
table('health',[0]+hp)
for name, label in [('shot',''),('pellet',''),('title','INFECTED SATURN'),('startmsg','FIRE TO LAUNCH'),('overmsg','GAME OVER'),('winmsg','STAGE CLEAR'),('warnmsg','WARNING')]:
    if name=='title':
        with Image.open(root/'art/infected-saturn-title.png') as title_art:
            im=Image.frombytes('L',title_art.size,title_art.tobytes())
            pen=ImageDraw.Draw(im)
            pen.fontmode='1'
            pen.rounded_rectangle((38,101,89,113),radius=3,fill=32,outline=130)
            pen.text((43,101),'CREDITS',fill=130)
            inactive=bytes((171,126,220))
            (out/'title-palette.bin').write_bytes(bytes(title_art.getpalette()[64*3:130*3])+inactive)
    elif label:
        if name=='startmsg': label='PRESS FIRE'
        im=Image.new('L',(len(label)*(7 if name=='warnmsg' else 6)+8,13),1)
        draw=ImageDraw.Draw(im)
        draw.fontmode='1'    # Blended edges would pick unrelated palette entries.
        draw.line((0,0,im.width-1,0),fill=5)
        draw.line((0,12,im.width-1,12),fill=2)
        draw.text((4,0),label,fill=7)
    elif name=='shot':
        im=composite(defs['oO']['nw'][1])
    else:
        im=Image.new('L',(5,5)); draw=ImageDraw.Draw(im); draw.ellipse((0,0,4,4),fill=8); draw.ellipse((1,1,3,3),fill=7); im.putpixel((2,2),10)
    tables[name]=sprite(im)
tables['shot_left']=sprite(composite(defs['lo']['nw'][1]))
tables['shot_right']=sprite(composite(defs['lt']['nw'][1]))
tables['gauge0']=len(sprites)
for charge in range(5):
    im=Image.new('L',(3,16),4)
    ImageDraw.Draw(im).rectangle((0,15-charge*3,2,15),fill=5 if charge<4 else 12)
    sprite(im)
tables['digit0']=len(sprites)
# Compact upper-left instrument panel. Draw the live digits and illuminated
# life markers over a cached plate with three recessed ship silhouettes.
digits=[
    (14,17,19,21,25,17,14),(4,12,4,4,4,4,14),
    (14,17,1,2,4,8,31),(30,1,1,14,1,1,30),
    (2,6,10,18,31,2,2),(31,16,16,30,1,1,30),
    (6,8,16,30,17,17,14),(31,1,2,4,8,8,8),
    (14,17,17,14,17,17,14),(14,17,17,15,1,2,12)]
for rows_ in digits:
    im=Image.new('L',(5,7))
    for y,bits in enumerate(rows_):
        for x in range(5):
            if bits & (16>>x):im.putpixel((x,y),55 if y==0 else 58)
    sprite(im)
plate=Image.new('L',(36,23))
pen=ImageDraw.Draw(plate)
pen.polygon([(0,0),(35,0),(35,12),(32,15),(20,15),(20,20),(18,22),(0,22)],fill=49)
pen.line([(35,0),(35,12),(32,15),(20,15),(20,20),(18,22),(0,22)],fill=45)
pen.line((0,0,13,0),fill=46)
# The last of the five digits is always zero, so it is part of the plate.
zero=sprites[tables['digit0']][0]
plate.paste(Image.frombytes('L',(5,7),bytes(ink or 49 for ink in vram[zero:zero+35])),(26,7))
# SCORE at three by five pixels per letter.
for col,letter in enumerate(('74717','74447','75557','65655','74647')):
    for y,row_ in enumerate(letter):
        for x in range(3):
            if int(row_) & (4>>x):plate.putpixel((2+col*4+x,1+y),39)
pen.line((2,15,18,15),fill=45)
life=Image.new('L',(5,5))
inks={'.':0,'w':39,'c':44,'s':45,'g':42}
life.putdata([inks[c] for row_ in ('..w..','.wcw.','wcccw','ssgss','.g.g.') for c in row_])
mask=life.point(lambda c:255 if c else 0)
for x in (2,8,14):plate.paste(33,(x,17,x+5,22),mask)
tables['panel_left']=sprite(plate)
# Retain the reserved sprite ID used by existing assets.
tables['panel_right']=sprite(Image.new('L',(1,1)))
tables['life_icon']=sprite(life)
# Boss energy: a dark trough and a two-tone fill, drawn to the wanted length.
back=Image.new('L',(87,4),33)
tables['bar_back']=sprite(back)
fill=Image.new('L',(85,2),40)
fill.paste(41,(0,0,85,1))
tables['bar_fill']=sprite(fill)
# The reticle follows the two smoothing filters in the cartridge update loop.
from math import sin, cos, floor, pi
focus, reach = 0., .05
distances, gauges, rings = [], [], []
tables['reticle0'] = len(sprites)
for radius in range(25):
    size = 2*radius+1
    im = Image.new('L',(size,size))
    pen = ImageDraw.Draw(im)
    pen.ellipse((0,0,size-1,size-1),outline=12)
    for x in range(size):
        for y in range(size):
            if (x-radius)**2+(y-radius)**2 <= (radius/2)**2 and (x+2*y)%4==0:
                im.putpixel((x,y),12)
    im.putpixel((radius,radius),12)
    sprite(im)
for tick in range(129):
    distances.append(round(80*reach))
    gauges.append(tables['gauge0']+round(4*focus))
    rings.append(tables['reticle0']+round(24*focus))
    focus = .9*focus+.1
    reach = .95*reach+.05*focus
table('bomb_range',distances)
table('gauge_frame',gauges)
table('ring_frame',rings)
# Projectile artwork is installed into the persistent blit command on allocation.
round_images=[tables['pellet']]
for key in ['msl','pod','ts','th','tp','t9','lY','lZ','t7']:
    if key in ('pod','ts'): im=art_sprite({'pod':'infected-pod','ts':'infected-drone'}[key])
    elif key=='t7':
        im=Image.new('L',(5,5))
        pen=ImageDraw.Draw(im)
        pen.ellipse((0,0,4,4),fill=3)
        pen.ellipse((1,1,3,3),fill=15)
        im.putpixel((2,2),7)
    else: im=composite(ref(defs[key]['nw'])[1])
    round_images.append(sprite(im))
table('round_images',round_images)
tables['beam_dot']=sprite(Image.new('L',(2,1),7))
table('bomb_progress',[round(256*(1-(1-i/20)**2)) for i in range(20)])
tables['bomb_sprite']=sprite(composite(defs['l2']['nw'][1]))
part_keys = ['tm','tu','tx','tv','t2','te','to','tt','pod']
def part_art(key):
    # The cartridge parts carry its debug outline ink, so the arms, claws and pods
    # wear artwork that matches the bosses. Right-hand parts mirror the left.
    im=composite(ref(defs[key]['nw'])[1])
    art={'tu':'walker-claw','tx':'walker-claw','t2':'walker-shoulder','te':'walker-shoulder',
         'to':'walker-arm','tt':'walker-arm','pod':'infected-pod'}.get(key)
    if art is None: return im
    new=art_sprite(art)
    if key in ('tx','te','tt'): new=new.transpose(Image.FLIP_LEFT_RIGHT)
    assert key=='pod' or new.size==im.size,(key,new.size,im.size)
    return new
table('part_sprite',[sprite(part_art(k)) for k in part_keys]+[round_images[3],sprite(Image.new('L',(1,1)))])
# Fighter skins occupy the original footprint, with a corresponding hit flash.
# Movement, shots and collisions continue to use the fighter configuration.
wave_hulls={}
wave_flashes={}
assert cursor<0x20000
cursor=0x65000    # A page of their own, above the impact frames.
# One hull per flight script. The engine flame alternates between consecutive sprites.
FIGHTERS={1:'infected-dart',2:'infected-manta',4:'infected-gunship',8:'infected-crescent',13:'infected-lance'}
for name in FIGHTERS.values():
    hull=art_sprite(name)
    w,h=hull.size
    poses=[]
    for flame in ((41,),(42,40)):
        im=Image.new('L',(w,h+4))    # Padding above and below keeps the hull centred.
        im.paste(hull,(0,2))
        # Engines sit on the hull's upper edge, as every flyer points down the screen.
        top=next(y for y in range(h+4) if im.getpixel((w//2,y)))
        for i,ink in enumerate(flame):
            for x in {w//2,(w-1)//2}:
                if top-1-i>=0:im.putpixel((x,top-1-i),ink)
        poses.append(sprite(im))
    wave_hulls[name]=poses[0]
    tables['wave_'+name.replace('-','_')]=poses[0]
    solid=Image.new('L',(w,h+4))
    solid.paste(hull.point(lambda c:39 if c else 0),(0,2))
    wave_flashes[poses[0]]=wave_flashes[poses[1]]=sprite(solid)
assert cursor<=0x66000
# Destructible ground groups. Each screen occurrence keeps its own hit points,
# even when the scrolling renderer reuses the same 64-pixel terrain strip.
cursor=0x68000
ground=[]
wrecks={}
for ty in range(760):
    for tx in range(16):
        tile_id=rows[ty//8][ty%8*16+tx]
        flags=raw[0x3000+tile_id]
        if not flags&31 or flags&28:
            continue
        side=2 if flags&30 else 1
        width=min(side,16-tx)
        im=Image.new('L',(8*width,8*side))
        broken_tiles=[]
        for yy in range(side):
            for xx in range(width):
                y=ty+yy
                original=rows[y//8][y%8*16+tx+xx]
                broken=original-1-int(bool(flags&32))
                broken_tiles.append(broken)
                im.paste(terrain_tile(sheet,raw,defs,broken,tx+xx),(xx*8,yy*8))
        key=(im.size,im.tobytes())
        if key not in wrecks:
            wrecks[key]=sprite(organic_surface(im,broken_tiles))
        ground.append((tx*8,ty*8,wrecks[key],4*side*side))
table('ground_x',[g[0] for g in ground])
table('ground_ylo',[g[1]&255 for g in ground])
table('ground_yhi',[g[1]>>8 for g in ground])
table('ground_art',[g[2] for g in ground])
# All occurrences of a wreck sprite have the same group size and HP.
wreck_health={}
for _,_,art,hp in ground:
    assert wreck_health.setdefault(art,hp)==hp
tables['first_wreck']=min(wreck_health)
table('wreck_health',[wreck_health[i] for i in range(min(wreck_health),max(wreck_health)+1)])
tables['ground_count']=len(ground)
for name,shift in [('ground_first_lo',0),('ground_first_hi',8)]:
    table(name,[next((i for i,g in enumerate(ground) if g[1]>=b*64-16),len(ground))>>shift&255 for b in range(96)])
# Cache moving jet and bomb effects after the terrain atlas. Runtime still
# submits one sprite command per ship or bomb, including impact frames.
for direction in (1,3):
    for phase,plume in enumerate(plumes[direction]):
        for pose in (0,3,5):
            jet_poses[direction,phase,pose]=player_sprite(pose,plume)
for phase in range(2):
    poses=[]
    for stick in range(16):
        vertical=int(not stick&2)-int(not stick&1)
        bank=5 if not stick&8 else (0 if not stick&4 else 3)
        poses.append(jet_poses[2-vertical,phase,bank])
    table('jet_phase'+str(phase),poses)

flight=[tables['bomb_sprite']]
flight.extend(sprite(composite(f)) for f in items(defs['l2']['nw'])[1:])
# The cart advances l2.A by 0.15 per update and holds the last frame.
bomb_frames=[flight[min(2,age*15//100)] for age in range(22)]
table('bomb_art_by_age',bomb_frames)

# Composite the shock front, five overlapping flame lobes and flying embers
# offline. The largest image matches the 22-pixel outer damage radius.
blast=[]
for phase,radius in enumerate((5,9,13,17,20,22,22)):
    c=radius
    im=Image.new('L',(2*c+1,2*c+1))
    pen=ImageDraw.Draw(im)
    # Use the fixed PICO palette in VBXE entries 32..47.
    white,yellow,orange,red,smoke=39,42,41,40,37
    for y in range(im.height):
        for x in range(im.width):
            dx,dy=x-c,y-c
            d2=dx*dx+dy*dy
            if (radius-1)**2<=d2<=radius**2 and (phase<3 or (x+2*y)%4>phase-4):
                im.putpixel((x,y),white if phase<2 else (yellow if phase<5 else orange))
    spread=(1,3,5,7,8,10,12)[phase]
    puff=(2,4,5,6,5,4,2)[phase]
    for n in range(5):
        angle=2*pi*n/5-.9
        x=c+round(cos(angle)*spread)
        y=c+round(sin(angle)*spread)
        pen.ellipse((x-puff,y-puff,x+puff,y+puff),fill=red if phase<5 else smoke)
        hot=max(1,puff-1)
        pen.ellipse((x-hot,y-hot,x+hot,y+hot),fill=yellow if phase<3 else orange)
    core=(3,5,6,5,4,2,0)[phase]
    if core:
        pen.ellipse((c-core,c-core,c+core,c+core),fill=white if phase<3 else yellow)
    for n in range(8):
        angle=n*pi/4+.16
        tip=radius-1
        tail=tip-(2 if phase>3 else 3)
        pen.line((c+round(tail*cos(angle)),c+round(tail*sin(angle)),
                  c+round(tip*cos(angle)),c+round(tip*sin(angle))),
                 fill=yellow if phase<5 else red)
    blast.append(sprite(im))
table('blast_frame',[0]+[blast[min(6,i//2)] for i in range(13)])
# e7 freezes the scene for flips 2..31, with an 80/n impact cross.
from art import player_burst
crosses={}
death_frames=[]
for n in range(2,32):
    r=80//n
    if n<28 and r not in crosses:
        h=int(80/n/3)
        im=Image.new('L',(2*r+1,2*h+1))
        pen=ImageDraw.Draw(im)
        pen.line((0,h,2*r,h),fill=39)
        pen.line((r,0,r,2*h),fill=39)
        crosses[r]=sprite(im)
    death_frames.append(crosses[r] if n<28 else 0)
# The cart inserts six progressively longer pauses immediately after the hit.
cloud_ids=[sprite(im) for im in player_burst(defs)]
for age in range(len(cloud_ids)*2):
    death_frames.extend([cloud_ids[age//2]]*(age+2 if age<6 else 1))
table('death_art',death_frames)
tables['death_end']=len(death_frames)+2
for bank,hull in enumerate((0,3,5)):
    tables['loss_hull'+str(bank)]=player_sprite(hull)
(out/'player-frames.json').write_text(json.dumps(player_frames))
# Cache the two choices with their original credit count. Only the countdown
# digit changes between seconds; the playfield remains visible around the box.
tables['continue_panel']=len(sprites)
for credits in range(1,int(defs['e2'])+1):
    for selected in (0,1):
        im=Image.new('L',(82,50),1)
        pen=ImageDraw.Draw(im)
        pen.rectangle((0,0,81,49),outline=37)
        # Index bytes are palette addresses; antialiasing would introduce
        # unrelated colours between the text ink and the panel background.
        pen.fontmode='1'
        pen.text((14,0),'CONTINUE?',fill=39)
        for opt,label in enumerate((f'CONTINUE ({credits})','GAME OVER')):
            y=24+opt*11
            if selected==opt:
                pen.polygon(((5,y+2),(5,y+8),(9,y+5)),fill=12)
            pen.text((13,y),label,fill=39 if selected==opt else 38)
        sprite(im)
tables['continue_digit']=len(sprites)
for rows in GLYPHS[:10]:
    sprite(glyph(rows,39).resize((6,10),Image.NEAREST))
tables['initial_credits']=int(defs['e2'])
assert cursor<=len(vram)
# Impact frames sit above the terrain and use the same silhouettes and sizes.
flash_ids=list(range(len(sprites)))
enemy_poses=set(enemy_sprites[:11])|{tables['fighterpose0'],tables['fighterpose1']}
enemy_poses.update(pose for group in turret_sets.values() for pose in group)
impact_inks=bytes([0,5,13,13,5,13,6,7,14,9,10,6,12,6,7,15]+[0]*240)
for pose in sorted(enemy_poses):
    addr,w,h=sprites[pose]
    target=addr+0x50000
    put(target,bytes(vram[addr:addr+w*h]).translate(impact_inks))
    flash_ids[pose]=len(sprites)
    sprites.append((target,w,h))
for pose,flash in wave_flashes.items():
    flash_ids[pose]=flash
table('flash_pose',flash_ids)
for name,v in zip(('srclo','srcmid','srchi','widths','heights'),zip(*[(a&255,a>>8&255,a>>16,w,h) for a,w,h in sprites])):table(name,v)
events=[]
encounters=[]
world=0
for entry in items(level):
    delta,x,dx,dy,t,pattern=[int(entry[i]) for i in range(1,7)]
    world-=delta
    if not 0<=world<=5988 or t > 12: continue
    encounters.append((world,entry))
from waves import tune
encounters=tune(encounters)
for world,entry in encounters:
    events.append((world,max(0,min(120,int(entry[2]))),int(entry[5]),int(entry[6])))
encounters=[entry for _,entry in encounters]
assert any(t == 11 for _, _, t, _ in events)
for name,v in zip(('worldlo','worldhi','spawnx','spawntype'),zip(*[(w&255,w>>8,x,t) for w,x,t,_ in events])):table(name,v)
# The game dispatches on event_cfg. Only the editor and the tests need the script number.
(out/'patterns.json').write_text(json.dumps([p for _,_,_,p in events]))
tables['eventcount']=len(events)
from behaviour import compile_behaviour
profiles=compile_behaviour(defs, encounters, out/'behaviour.asm')
last_fighter=max(i for i,(kind,_) in enumerate(profiles) if kind==1)
table('fighter_skin',[wave_hulls[FIGHTERS[p]] if t==1 else 0
                      for t,p in profiles[:last_fighter+1]])
for i in range(2):
    xdl=bytearray([0x24,8,7,0x10,255])
    for r in range(128):
        a=i*16384+r*128
        xdl+=bytes([0x62,0x20,1] if r%4!=3 else [0x42,0xa0 if r==127 else 0x20])
        xdl+=bytes([a&255,a>>8,0,0,0])
    put(0xc000+i*1024,xdl)
# Each switchable atlas fits in one 4 KiB VBXE page. Only pointers to
# player sprites change during a switch, so active blits keep their sizes.
flight_ids=sorted(set(jet_poses[d,p,b] for d in (1,2,3) for p in range(2) for b in (0,3,5))
                  | {tables['loss_hull'+str(i)] for i in range(3)})
ship_pages=(0x67,0x7b,0x7c,0x7d,0x7e,0x7f,0x0f)
frame_offsets=[]
for i,(name,page) in enumerate(zip(ship_order,ship_pages)):
    start=page*4096
    assert not any(vram[start:start+4096])
    assert all(addr+w*h<=start or addr>=start+4096 for addr,w,h in sprites)
    size=0
    for j,pose in enumerate(flight_ids):
        frame=base64.b64decode(player_frames[name][pose])
        if i==0:frame_offsets.append(size)
        assert size==frame_offsets[j] and size+len(frame)<=4096
        put(start+size,frame)
        size+=len(frame)
with (out/'player-switch.asm').open('w') as f:
    print('pilot_pose_count =',len(flight_ids),file=f)
    for label,values in [('pilot_pose',flight_ids),('pilot_low',[v&255 for v in frame_offsets]),
                         ('pilot_mid',[v>>8 for v in frame_offsets]),
                         ('pilot_page_mid',[(p<<4)&255 for p in ship_pages]),
                         ('pilot_page_hi',[p>>4 for p in ship_pages])]:
        print(label,'dta',','.join(map(str,values)),file=f)
with (out/'tables.asm').open('w') as f:
    for name,v in tables.items():
        if isinstance(v,int):print(name,'=',v,file=f)
        else:
            print(name,file=f)
            for i in range(0,len(v),32):print(' dta '+','.join(map(str,v[i:i+32])),file=f)
# Keep the cartridge banks for the editor and the stock port. The native
# release uploads fitted hulls into exactly the same blitter source rectangles.
defaults=json.loads((root/'editor/default-hulls.json').read_text())
def fleet_banks(alternate):
    native=vram.copy()
    for key,name in defaults.items():
        if alternate:
            family='abyss' if name.startswith('salvage-') else 'salvage'
            name=family+'-'+key
        kind=int(key)
        base,w,h=sprites[enemy_sprites[kind-1]]
        image=art_sprite(name)
        if kind==10 and image.width<w: image=pad_tower(image)
        assert image.size==(w,h)
        skin=image.tobytes()
        for idx in {enemy_sprites[kind-1],*turret_sets.get(kind,[])}:
            addr,pw,ph=sprites[idx]
            assert (pw,ph)==(w,h)
            pixels=bytes(old if old and old!=body else new for old,body,new in
                         zip(vram[addr:addr+w*h],vram[base:base+w*h],skin))
            native[addr:addr+w*h]=pixels
            flash=sprites[flash_ids[idx]][0]
            if flash!=addr:
                native[flash:flash+w*h]=bytes(39 if c else 0 for c in pixels)
    return native
from briefing import build_briefing, build_intro
build_briefing(root,out,vram,sprites,player_hulls)
build_intro(root,out)
primary=fleet_banks(False)
secondary=fleet_banks(True)
(out/'alternate').mkdir(exist_ok=True)
(out/'native').mkdir(exist_ok=True)
with (out/'load.asm').open('w') as f:
    for bank in range(128):
        data=vram[bank*4096:bank*4096+4096]
        if not any(data) and not (bank==32 or bank==33):continue
        p='bank%02x.bin'%bank
        (out/p).write_bytes(data)
        print(' org banknum\n dta',bank,'\n org $a000',file=f)
        release=primary[bank*4096:bank*4096+4096]
        alternate=secondary[bank*4096:bank*4096+4096]
        if release!=data or alternate!=data:
            (out/'native'/p).write_bytes(release)
            (out/'alternate'/p).write_bytes(alternate)
            print(' .ifdef CARTRIDGE_HULLS\n ins "gen/'+p+'"\n ini upload',file=f)
            print(' .else\n ins "gen/native/'+p+'"\n ini upload_primary',file=f)
            print(' org $a000\n ins "gen/alternate/'+p+'"\n ini upload_alternate\n .endif',file=f)
        else:
            print(' ins "gen/'+p+'"\n ini upload',file=f)

    # Initialize title-only colors from the transient XEX loading window.
    print(''' org $a000
title_palette_init
 jsr detect
 bne title_palette_done
 ldy #$45
 lda #1
 sta (vb),y
 dey
 lda #64
 sta (vb),y
 ldx #0
title_palette_loop
 ldy #$46
 lda title_colors,x
 sta (vb),y
 inx
 iny
 lda title_colors,x
 sta (vb),y
 inx
 iny
 lda title_colors,x
 sta (vb),y
 inx
 cpx #201
 bne title_palette_loop
title_palette_done rts
title_colors ins "gen/title-palette.bin"
 ini title_palette_init''',file=f)

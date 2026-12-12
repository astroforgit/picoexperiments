#!/usr/bin/env python3
"""Build a native Kult space variant, retaining the original RLE loader."""
import hashlib, json, os, random, struct, subprocess, sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT.parent/'editor'))
from assets import project,rle,word
from recover import kult

def packed(im):
    return bytes(sum(im.getpixel((x+i,y))<<(6-i*2) for i in range(4)) for y in range(im.height) for x in range(0,im.width,4))

def ship(frame):
    # Native ANTIC F is 40 hires pixels wide, not the web's 20 colour pairs.
    im=Image.new('1',(40,16));d=ImageDraw.Draw(im)
    d.polygon([(4,1),(15,3),(23,5),(36,0),(32,5),(24,8),(10,6)],fill=0,outline=1)
    d.polygon([(4,14),(15,12),(23,10),(36,15),(32,10),(24,7),(10,9)],fill=0,outline=1)
    d.polygon([(9,6),(17,4),(26,6),(38,8),(26,10),(17,11),(9,9),(12,8)],fill=1)
    d.line([(14,7),(25,7),(32,8)],fill=0)
    d.line([(14,9),(23,9)],fill=0)
    d.line([(1+frame%3,6),(8,6)],fill=1)
    d.line([(2+frame%2,9),(8,9)],fill=1)
    return im

def ship_bytes(im):
    return bytes(sum(int(im.getpixel((x+i,y)))<<(7-i) for i in range(8)) for y in range(16) for x in range(0,40,8))

def package(p,ram):
    # Keep a literal prefix in the retired tile bank: compressing empty space too
    # aggressively lets the in-place decoder overwrite its unread input.
    # Retired map resources stay literal, preserving the original input gap.
    # 3104 literal bytes plus the preceding sprite bank preserve the later gap;
    # the remaining star tables are compressed. Replay below checks every block.
    streams=[bytearray(),bytearray()];phase=0;old=p['banks']['ram']
    # New title resources bridge gaps absent from the original loader blocks.
    title_gaps=tuple((a,a+88) for a in (0x28a8,0x29a8,0x2aa8,0x38a8,0x39a8,0x3aa8))+((0x4000,0x4080),(0x4c50,0x4e75),(0xc7ea,0xc800),(0xda8c,0xdac0),(0xe45a,0xe460),(0xe460,0xe484),(0xe79a,0xe7a4))
    for block in p['blocks']:
        a=block['start'];data=bytearray(block['data'])
        for i in range(len(data)):
            if ram[a+i]!=old[a+i]:data[i]=ram[a+i]
        if a==0x2400:
            # Load helpers after the in-place first pass, preserving its input gap.
            for start in (0x28a8,0x29a8,0x2aa8,0x38a8,0x39a8,0x3aa8):
                data[start-a:start-a+88]=bytes(88)
            data[0x4000-a:0x4080-a]=bytes(128)
            streams[phase]+=rle(struct.pack('<HH',0x1780,0xc80))+rle(ram[0x1780:0x2400])
        streams[phase]+=rle(struct.pack('<HH',a,len(data)))
        literal=lambda values:b''.join(bytes([0xbf,v,1]) if v in (0xbf,0xcf) else bytes([v]) for v in values)
        if a==0x2400:encoded=literal(data[:3104])+rle(data[3104:])
        elif a==0x480:encoded=literal(data)
        else:encoded=rle(data)
        streams[phase]+=encoded
        if a==0xbb00:
            streams[0]+=rle(bytes(4));phase=1
    # A third pass loads the new resources from the unused tail of the first
    # pass's input. The loader restarts from the pointer at $BB00 on an empty
    # record, exactly as it does between the original two passes. Pass 1 writes
    # only below $75A1 and pass 2 only the low gaps and $C000+, so this input
    # stays intact; the OS ROM is already banked out after pass 2.
    streams.append(bytearray())
    third=(0x2400+len(streams[0])+15)&~15
    assert third>=0x75a1
    streams[1]+=rle(struct.pack('<HH',0xbb00,2))+rle(struct.pack('<H',third))+rle(bytes(4))
    for start,end in title_gaps:
        streams[2]+=rle(struct.pack('<HH',start,end-start))+rle(ram[start:end])
    streams[2]+=rle(struct.pack('<HH',0x7fee,0xffff))
    result=bytearray(p['original'])
    # Extend the compressed input segment up to (but never into) the loader.
    # The new title bitmap needs more room than the retired text screens.
    assert result[2:6]==bytes.fromhex('002bffb2')
    result[2:6]=bytes.fromhex('0024ffba')
    result[0x8806:0x8806]=bytes(0x800)
    result[6:6]=bytes(0x700)
    # Same decoder, with its first input 1792 bytes earlier. Both passes are
    # replayed below to catch any overlap with unread compressed input.
    loader=result.index(bytes.fromhex('00bb04bc002bd8'),6+0x9700)
    result[loader+4:loader+6]=bytes.fromhex('0024')
    for base,end,encoded in zip((0x2400,0x8000,third),(third,0xbb00,0x7fee),streams):
        assert len(encoded)<=end-base,(hex(base),len(encoded),end-base)
        offset=6+base-0x2400;result[offset:offset+len(encoded)]=encoded
    replay,_,_,_=kult(result)
    assert replay[0x1780:0x2400]==ram[0x1780:0x2400]
    for start,end in title_gaps:assert replay[start:end]==ram[start:end]
    for b in p['blocks']:
        a=b['start'];n=b['size']
        if a not in (0xd301,0xbb00):assert replay[a:a+n]==ram[a:a+n],hex(a)
    return bytes(result)

def scenery(ram,rng,write_files=True):
    # Every star has its own randomly placed horizontal position. No missile
    # columns, repeated diagonal grids or evenly spaced vertical sequences.
    # space.asm repositions the star sprites with one display-list interrupt per
    # star row, two lines above it. Every star starts on an odd scanline (the
    # interrupt computes it from VCOUNT), rows are 4-6 scanlines apart so the
    # interrupts never overlap, and the nearer layers reuse the far layer's
    # rows, so one interrupt serves all three layers.
    placed=[]
    stars=[]
    while True:
        rows=[45+rng.choice((0,2))]
        while len(rows)<24:rows.append(rows[-1]+rng.choice((4,4,6)))
        if rows[-1]<=163:break
    for lane,count,mask in ((0,8,(8,8)),(1,16,(8,8)),(2,24,(8,8))):
        height=len(mask)
        for y in rng.sample(rows,count):
            best=[]
            for x in range(62,188):
                distance=min(((x-px)**2+((y-py)*.7)**2 for px,py in placed),default=99999)
                best.append((distance,x))
            # Choose among dispersed candidates; do not force rows or columns.
            best.sort(reverse=True)
            x=rng.choice(best[:max(12,len(best)//3)])[1]
            placed.append((x,y));stars.append(dict(lane=lane,x=x,y=y,height=height))
            for dy,bits in enumerate(mask):
                ram[0x3400+lane*256+y+dy]=bits
                ram[0x3800+lane*256+y+dy]=x
    # Retain full round glyphs, then clip only pixels outside the sky's edges.
    for x in range(256):
        ram[0x2c00+x]=sum(0x80>>bit for bit in range(8) if 64<=x+bit<192)
    ram[0x2800:0x2c00]=ram[0x3400:0x3800]
    for lane in range(4):
        for y in range(256):
            x=ram[0x3800+lane*256+y]
            ram[0x3400+lane*256+y]&=ram[0x2c00+x]
    # space.asm Step walks only these rows; rows 0-44 of this table are never stars.
    assert min(rows)>44 and len(rows)==24
    ram[0x3800:0x3818]=bytes(sorted(rows));ram[0x3818]=0
    if write_files:(ROOT/'star-layout.json').write_text(json.dumps(stars,indent=2)+'\n')

def create_runtime(settings=None,assemble=False,write_files=False):
    p=project('kult');old=p['banks']['ram'];ram=bytearray(old)
    # Retire all building tiles, retaining black space in the scrolling buffers,
    # and reuse the remainder for PM DMA and the small 6502 extension.
    ram[0x2400:0x4400]=bytes(0x2000)
    ram[0x1800:0x2400]=bytes(0xc00)
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'mixed.asm'),'-o:'+str(ROOT/'mixed.bin')],check=True,stdout=subprocess.PIPE)
    mixed=(ROOT/'mixed.bin').read_bytes();assert len(mixed)<=224
    ram[0x2420:0x2420+len(mixed)]=mixed # Preserve the 32-byte black terrain tile at $2400.
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-sprites.asm'),'-o:'+str(ROOT/'boss-sprites.bin')],check=True,stdout=subprocess.PIPE)
    sprite_code=(ROOT/'boss-sprites.bin').read_bytes()
    assert len(sprite_code)<=0x380
    ram[0x1800:0x1800+len(sprite_code)]=sprite_code
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'meteors.asm'),'-o:'+str(ROOT/'meteors.bin')],check=True,stdout=subprocess.PIPE)
    meteor_code=(ROOT/'meteors.bin').read_bytes()
    assert len(meteor_code)<=0xa0
    ram[0x2360:0x2360+len(meteor_code)]=meteor_code
    # Reuse retired compressed terrain sources for guardian-format resources.
    ram[0x480:0x1781]=bytes(0x1301)
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-art.asm'),'-o:'+str(ROOT/'boss-art.bin')],check=True,stdout=subprocess.PIPE)
    art_code=(ROOT/'boss-art.bin').read_bytes()
    assert len(art_code)<=0x200
    ram[0x480:0x480+len(art_code)]=art_code
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-cache.asm'),'-o:'+str(ROOT/'boss-cache.bin')],check=True,stdout=subprocess.PIPE)
    cache=(ROOT/'boss-cache.bin').read_bytes()
    assert len(cache)<=0x80
    ram[0x1780:0x1800]=cache+bytes(0x80-len(cache))
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-tools.asm'),'-o:'+str(ROOT/'boss-tools.bin')],check=True,stdout=subprocess.PIPE)
    helpers=(ROOT/'boss-tools.bin').read_bytes()
    assert len(helpers)<=0x180
    ram[0x300:0x480]=helpers+bytes(0x180-len(helpers))
    rng=random.Random(0xD1AB)
    # Blank terrain eliminates competing sideways motion. Stars use PM DMA.
    scenery(ram,rng,write_files)
    frames=[]
    for f in range(4):
        im=ship(f);frames.append(im)
        base=word(old,0x7450+f*2)
        for shift in range(4):
            aligned=Image.new('1',(40,16));aligned.paste(im,(shift*2,0))
            ram[base+shift*80:base+(shift+1)*80]=ship_bytes(aligned)
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'space.asm'),'-o:'+str(ROOT/'space.bin'),'-l:'+str(ROOT/'space.lst')],check=True,stdout=subprocess.PIPE)
    code=(ROOT/'space.bin').read_bytes();ram[0x4000:0x4000+len(code)]=code
    assert 0x4000+len(code)<=0x43ff
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'encounters.asm'),'-o:'+str(ROOT/'encounters.bin'),'-l:'+str(ROOT/'encounters.lst')],check=True)
    extra=(ROOT/'encounters.bin').read_bytes();ram[0x3b00:0x3b00+len(extra)]=extra
    assert 0x3b00+len(extra)<=0x3f50
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'debug.asm'),'-o:'+str(ROOT/'debug.bin')],check=True,stdout=subprocess.PIPE)
    debug=(ROOT/'debug.bin').read_bytes()
    assert len(debug)<=0xb0
    ram[0x3f50:0x3f50+len(debug)]=debug
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss.asm'),'-o:'+str(ROOT/'boss.bin'),'-l:'+str(ROOT/'boss.lst')],check=True,stdout=subprocess.PIPE)
    boss_code=(ROOT/'boss.bin').read_bytes()
    assert len(boss_code)<=0x134
    # Model-redesigned weapon and shield collectibles, in native 3-byte rows.
    pickups=json.loads((ROOT/'art/pickups.json').read_text())
    for i,icon in enumerate(pickups):
        frame=icon['frames'][0];address=word(ram,0x7264+i*2)
        raw=bytes(sum(frame[y*16+x+k]<<(7-k) for k in range(8)) for y in range(16) for x in (0,8))
        ram[address:address+48]=b''.join(raw[y*2:y*2+2]+b'\x00' for y in range(16))
    ring=Image.new('1',(44,20));ImageDraw.Draw(ring).ellipse((0,0,43,19),outline=1)
    points=[(x,y) for y in range(20) for x in range(44) if ring.getpixel((x,y))]
    assert len(points)<128
    ram[0x2b00:0x2b00+len(points)]=bytes(x for x,y in points)
    ram[0x2b80:0x2b80+len(points)]=bytes(y for x,y in points)
    ram[0x2d68]=len(points)
    ram[0x4e7b]=0
    from hud_art import build_hud
    build_hud(ram)
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'hud.asm'),'-o:'+str(ROOT/'hud.bin'),'-l:'+str(ROOT/'hud.lst')],check=True)
    hud=(ROOT/'hud.bin').read_bytes()
    ram[0x6384:0x6684]=hud+bytes(768-len(hud))
    assert 0x6384+len(hud)<=0x6550
    ram[0x6550:0x6550+len(boss_code)]=boss_code
    assert 0x6550+len(boss_code)<=0x6630
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'banner.asm'),'-o:'+str(ROOT/'banner.bin')],check=True,stdout=subprocess.PIPE)
    banner=(ROOT/'banner.bin').read_bytes();assert len(banner)<=0x54
    ram[0x6630:0x6630+len(banner)]=banner
    from abilities_art import install as install_abilities_art
    install_abilities_art(ram)

    patches={
        0xE824:('bd004b','a900ea'), # blank terrain map: reclaim the unused map page

        0xC1F1:('ad754e','4c02c2'), # obsolete terrain-source selection; keep stage initialization
        0xE9FB:('a000a95f','207ee4ea'), # playfield lines: star-row interrupts (title.asm Opcode)

        0xFBD0:('8d09fc','20a828'), # difficulty-aware wave HP
        0xFBDA:('b9004a','20a829'), # optional extra-life drop
        0xF9EC:('a901f8','4cab29'), # extra-life pickup, replacing retired score bonus
        0xFE2E:('8d0afd','20ab38'), # Easy guardian HP

        0xF7FE:('2040f9','2009df'), # laser timing/collision or ordinary collision
        0xF7E5:('ad98f3','20002e'), # clock activation before movement; preserve death flag
        0xF831:('202ff2','20182e'), # player projectiles keep normal speed during the clock effect
        0xEBA9:('ce4474','20092e'), # formation entry/exit must slow with its path
        0xEBB3:('ce4474','20092e'),
        0xFA0D:('c906d0','4c122e'), # clock / bomb pickup inventory

        0xF914:('207efc','2012df'), # retain unchanged body pixels in each framebuffer
        0xEAAD:('ce8e75','4c152e'), # hold retired terrain scrolling during bosses
        0xF91C:('20f9e7','20a0de'), # avoid obsolete terrain copies in sub-boss fights
        0xEB52:('b9e074','208604'), # skip rendering invisible sub-boss collision targets
        0xFCAB:('ac08fd','4c8904'), # fast full-width boss erasure
        0xF80E:('2083fe','20062e'), # shared boss action controller
        0xF819:('203ffe','200c03'), # guardian damage gate and moving target
        0xFB8C:('a207a900','4c15dfea'), # retain active sub-boss while it retreats
        0xFC9B:('8d08fd','201803'), # clip guardian background erasure at right edge
        0xFDAD:('a210a000','4c8304ea'), # clip tile copies at right sky edge
        0xF925:('20d5fd','200cdf'), # shared 64x64 animated guardian/sub-boss renderer
        0xC1FF:('200003','eaeaea'), # retired terrain decoder: reserve 1800-23FF for full-size bullet sprites
        0xF8DE:('a0','60'), # retired progress-bar reset must not erase HUD/bomb code

        0xEB25:('a0008c','4c46eb'), # remove wave mini-map plotting
        0xED1C:('a0','60'), # remove mini-map clearing
        0xF801:('208cfb','20503f'), # TEMP DEBUG: 1 skips to sector's first skull wave
        0xF814:('d003','eaea'), # bombs also available during guardian encounters

        0xF891:('8d774e','208763'), # initialize independent bombs and shields
        0xFC64:('a203a0','4c7cfc'), # skip legacy guardian/player explosion
        0xF39D:('a2','60'), # obsolete four-weapon HUD renderer
        0xF81F:('2020f42066f42075f4208cf420adf420c1f4','eaeaeaeaeaeaeaeaeaeaeaeaeaeaeaeaeaea'),
        0xF48D:('90','0e'), 0xF491:('64','68'), # score at x80,y12
        0xF476:('a2','72'), 0xF47A:('64','69'), # stage at x112,y23

        0xEE11:('adbeed','20213b'), # clip enemy drawing at framebuffer bottom
        0xED7A:('aebeed','20243b'), # clip restoration identically
        0xF90B:('20a7ec','200018'), # erase old shield from current backbuffer
        0xF93C:('2005ec','200318'), # tight shield ellipse after sprites
        0xF92B:('adbff0','20183b'), # keep ship visible inside shield

        0xF7FB:('201af5','20123b'), # Space shield before collision, including guardians
        0xF890:('01','03'),         # start with three shields
        0xFA04:('05','0a'),         # shield pickup stock cap: nine
        0xF420:('a9','60'),         # remove old stacked bomb icons
        0xF46F:('76','77'),         # former bonus digits now display shield count

        0xF81C:('20e5f3','208463'), # boss HP in the former fuel meter

        0xF841:('aebcf8','4c5bf8'), # skip depletion and empty-fuel death
        0xF3E5:('ad','60'),         # remove gauge updater
        0xC1B4:('8d7b4e','eaeaea'), # no stage fuel refill
        0xF886:('8d7b4e','eaeaea'), # no new-game fuel refill
        0xFA13:('8d7b4e','eaeaea'), # obsolete pickup cannot restore fuel

        0xFC22:('206bf1','2000df'), # select wave encounter and graphics
        0xF7F2:('20a4e7','20032e'), # normal, meteor or sub-boss motion
        0xEB60:('bd3c74','20063b'), # composite boss tile selection
        0xFA64:('de8675','20093b'), # immunity / shared boss health
        0xF816:('2061f3','200c3b'), # bombs obey encounter rules

        0xEBB1:('d003','eaea'), # always advance formation twice per update
        0xFC1B:('80','60'),     # spawn closer to the right edge

        0xF764:('73','0c'),
        0xF769:('ea','40'),
        0xC2FF:('2087e4','eaeaea'), # retired title VBI must not interpret reused music data
        0xC000:('4ceec0','4c60e4'), # custom title/menu entry
        0xC0EE:('2009c3','4c60e4'), # game-over return to new menu
        0xC1AC:('4cf2c5','4c0352'), # completion: high-score check, then credits
        0xC160:('a000b9','4c0052'), # game over: high-score check, then the menu
        0xC18D:('ad754e','4ca5c1'), # retired stage text no longer writes into title art
        0xF529:('bd18f6','2003c0'), # sound option, preserving the SFX sequencer
        0xC23B:('20','60'),         # skip stage announcement / fire prompt
        0xC1AF:('203bc2','203066'), # sector card instead of the retired announcement
        0xFC40:('2027fe','203366'), # guardian start also raises the boss warning

        0xF746:('20d6e9','200040'), # graphics initialization
        0xF834:('2008f9','200340'), # per-game-frame parallax
        0xE843:('2005e9','200940'), # replace building tile selection
        0xF75F:('21','3d'),        # enable single-line player DMA
        0xF975:('c900','29aa'),    # pixel 01 stars cannot cause collisions
    }
    from sound_effects import patches as sound_patches
    patches.update(sound_patches(old))
    for at,(expected,new) in patches.items():
        assert old[at:at+len(bytes.fromhex(expected))]==bytes.fromhex(expected),hex(at)
        ram[at:at+len(bytes.fromhex(new))]=bytes.fromhex(new)
    from workshop import apply_project, default_project
    apply_project(ram,settings if settings is not None else default_project())
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-ai.asm'),'-o:'+str(ROOT/'boss-ai.bin')],check=True,stdout=subprocess.PIPE)
    ai=(ROOT/'boss-ai.bin').read_bytes()
    assert len(ai)<=0x440
    ram[0xdac0:0xdf00]=ai+bytes(0x440-len(ai))
    for name,base,limit in [('clock',0x2e00,256),('clock-hud',0x2f88,120)]:
        if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/(name+'.asm')),'-o:'+str(ROOT/(name+'.bin'))],check=True,stdout=subprocess.PIPE)
        code=(ROOT/(name+'.bin')).read_bytes();assert len(code)<=limit
        ram[base:base+len(code)]=code
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-defeat.asm'),'-o:'+str(ROOT/'boss-defeat.bin')],check=True,stdout=subprocess.PIPE)
    defeat=(ROOT/'boss-defeat.bin').read_bytes();assert len(defeat)<=0xc7
    ram[0xf39e:0xf39e+len(defeat)]=defeat
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'diagonal.asm'),'-o:'+str(ROOT/'diagonal.bin')],check=True,stdout=subprocess.PIPE)
    diagonal=(ROOT/'diagonal.bin').read_bytes();assert len(diagonal)<=0x8f
    ram[0xfe83:0xff12]=diagonal+bytes(0x8f-len(diagonal))
    laser_patterns=json.loads((ROOT.parent/'editor/laser-patterns.json').read_text())
    if assemble:
        (ROOT/'lasers-data.inc').write_text(f"WarningFrames = {laser_patterns['warningFrames']}\nLiveFrames = {laser_patterns['liveFrames']}\nMasks dta "+','.join(str(s['mask']) for s in laser_patterns['shapes'])+'\nTypes dta '+','.join(str(s['type']) for s in laser_patterns['shapes'])+'\nSequence dta '+','.join(str(step) for route in laser_patterns['routes'] for step in route['steps'])+'\n')
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'lasers.asm'),'-o:'+str(ROOT/'lasers.bin')],check=True,stdout=subprocess.PIPE)
    laser=(ROOT/'lasers.bin').read_bytes();assert len(laser)<=0x400
    ram[0xdf00:0xe460]=laser+bytes(0x560-len(laser))
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'approach.asm'),'-o:'+str(ROOT/'approach.bin')],check=True,stdout=subprocess.PIPE)
    approach=(ROOT/'approach.bin').read_bytes();assert len(approach)<=0x160
    ram[0xe300:0xe300+len(approach)]=approach
    from title_assets import install as install_title
    install_title(ram,write_files=write_files)
    from title_assets import install_banner,scores_data
    install_banner(ram)
    from title_assets import NAME_TEXT
    inc,table,name_text=scores_data();(ROOT/'scores-data.inc').write_text(inc)
    assert NAME_TEXT+len(name_text)<=0x5180
    ram[NAME_TEXT:NAME_TEXT+len(name_text)]=name_text
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'scores.asm'),'-o:'+str(ROOT/'scores.bin')],check=True,stdout=subprocess.PIPE)
    # Segmented file ($FFFF, then start/end/data): each segment is one retired slot.
    data=(ROOT/'scores.bin').read_bytes();assert data[:2]==b'\xff\xff';pos=2
    allowed=[(0x5040,0x5080),(0x5200,0x5300),(0x5500,0x5580),(0x5a00,0x5a80),(0x5c00,0x5c80)]
    while pos<len(data):
        if data[pos:pos+2]==b'\xff\xff':pos+=2
        start,end=struct.unpack_from('<HH',data,pos);pos+=4
        assert any(a<=start and end<b for a,b in allowed),(hex(start),hex(end))
        ram[start:end+1]=data[pos:pos+end-start+1];pos+=end-start+1
    ram[0xc309:0xc309+len(table)]=table;ram[0xc309+len(table):0xc35f]=bytes(0xc35f-0xc309-len(table))
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'title.asm'),'-o:'+str(ROOT/'title.bin')],check=True,stdout=subprocess.PIPE)
    title=(ROOT/'title.bin').read_bytes();assert len(title)<=0x344
    ram[0xe460:0xe7a4]=title+bytes(0x344-len(title))
    # Preserve sound timing while muting all POKEY register output.
    ram[0xc003:0xc010]=bytes.fromhex('ade0c0f004bd18f660a90060ea')
    ram[0xc0e0:0xc0e8]=bytes([1,0,0,0,0,0,0,0])
    for name,base,limit in [('abilities',0xce00,0x200),('abilities-hud',0xe380,0xe0)]:
        if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/(name+'.asm')),'-o:'+str(ROOT/(name+'.bin'))],check=True,stdout=subprocess.PIPE)
        code=(ROOT/(name+'.bin')).read_bytes();assert len(code)<=limit
        ram[base:base+len(code)]=code
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'difficulty.asm'),'-o:'+str(ROOT/'difficulty.bin')],check=True,stdout=subprocess.PIPE)
    data=(ROOT/'difficulty.bin').read_bytes();pos=2
    assert data[:2]==b'\xff\xff'
    while pos<len(data):
        start,end=struct.unpack_from('<HH',data,pos);pos+=4
        size=end-start+1
        assert any(start==a and end<b for a,b in [(0x28a8,0x2900),(0x29a8,0x2a00),(0x2aa8,0x2b00),(0x38a8,0x3900),(0x39a8,0x3a00),(0x3aa8,0x3b00)])
        ram[start:end+1]=data[pos:pos+size];pos+=size
    ram[0xc0e9]=0 # Easy on load; choice persists across games within this session.
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-unpack.asm'),'-o:'+str(ROOT/'boss-unpack.bin')],check=True,stdout=subprocess.PIPE)
    unpack=(ROOT/'boss-unpack.bin').read_bytes();assert len(unpack)<=0x6d
    ram[0xf4ad:0xf4ad+len(unpack)]=unpack
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-source.asm'),'-o:'+str(ROOT/'boss-source.bin')],check=True,stdout=subprocess.PIPE)
    source=(ROOT/'boss-source.bin').read_bytes();assert len(source)<=0x21
    ram[0xfd84:0xfd84+len(source)]=source
    if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'boss-draw.asm'),'-o:'+str(ROOT/'boss-draw.bin')],check=True,stdout=subprocess.PIPE)
    draw=(ROOT/'boss-draw.bin').read_bytes();assert len(draw)<=0x76
    ram[0xfdb1:0xfdb1+len(draw)]=draw
    for name,base,limit in [('boss-roam',0xa8a,512),('boss-roam-clock',0x4b00,256)]:
        if assemble:subprocess.run([os.environ.get('MADS','mads'),str(ROOT/(name+'.asm')),'-o:'+str(ROOT/(name+'.bin'))],check=True,stdout=subprocess.PIPE)
        code=(ROOT/(name+'.bin')).read_bytes();assert len(code)<=limit
        ram[base:base+len(code)]=code
    from hud_art import weapon_patterns,HUD_PATTERNS
    icons=b''.join(weapon_patterns());assert len(icons)<=0x5040-HUD_PATTERNS # scores.asm tables follow
    ram[HUD_PATTERNS:HUD_PATTERNS+len(icons)]=icons
    from boss_resources import install as install_boss_resources
    from workshop import validate
    install_boss_resources(ram,validate(settings if settings is not None else default_project()),write_files)
    assert len(ram)==65536
    return p,ram,patches,frames

def with_story(out):
    import intro_assets
    full=intro_assets.build((ROOT/'intro.bin').read_bytes())+out
    # The game overwrites the story buffers. Only INITAD may differ.
    release,game=kult(full)[0],kult(out)[0]
    if release[:0x2e2]!=game[:0x2e2] or release[0x2e4:]!=game[0x2e4:]:
        raise ValueError("Intro changed game memory")
    return full

def release_files(p,ram,patches,out):
    full=with_story(out)
    old=p['banks']['ram']
    manifest={'original_sha256':hashlib.sha256(p['original']).hexdigest(),'output_sha256':hashlib.sha256(out).hexdigest(),'release_sha256':hashlib.sha256(full).hexdigest(),'runtime_changed_bytes':sum(a!=b for a,b in zip(old,ram)),'patches':{f'{a:04X}':{'before':x,'after':y} for a,(x,y) in patches.items()},'cpu_depacker_verified':True}
    return {'kult-diabolic-nointro.xex':out, 'kult-diabolic.xex':full,
            'manifest.json':(json.dumps(manifest,indent=2)+'\n').encode()}

def main():
    from workshop import load_project
    p,ram,patches,frames=create_runtime(load_project(),assemble=True,write_files=True)
    subprocess.run([os.environ.get('MADS','mads'),str(ROOT/'intro.asm'),'-o:'+str(ROOT/'intro.bin')],check=True,stdout=subprocess.PIPE)
    for name,data in release_files(p,ram,patches,package(p,ram)).items():
        (ROOT/name).write_bytes(data)
    preview=Image.new('1',(164,20))
    for f,im in enumerate(frames):preview.paste(im,(f*41,2))
    preview.resize((656,80),Image.Resampling.NEAREST).convert('RGB').save(ROOT/'ship.png')
    laser_patterns=json.loads((ROOT.parent/'editor/laser-patterns.json').read_text())
    (ROOT.parent/'editor/laser-patterns.js').write_text('// Generated from laser-patterns.json.\n(function(root){const data='+json.dumps(laser_patterns,separators=(',',':'))+";if(typeof module!=='undefined')module.exports=data;else root.LaserPatterns=data;})(globalThis);\n")
    formations=json.loads((ROOT.parent/'editor/boss-formations.json').read_text())
    (ROOT.parent/'editor/boss-formations.js').write_text('// Generated from boss-formations.json by the native builder.\n(function(root){const formations='+json.dumps(formations,separators=(',',':'))+";if(typeof module!=='undefined')module.exports=formations;else root.BossFormations=formations;})(globalThis);\n")
    print('Built',ROOT/'kult-diabolic.xex','(intro + game) and kult-diabolic-nointro.xex with verified original-loader replay.')
if __name__=='__main__':main()

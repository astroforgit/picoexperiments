"""Exercise the assembled XEX in the repository's py65/VBXE model."""
import base64
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT.parent/'lair/tools'))
import emu
from PIL import Image


def verify(page, hz, capture=None):
    emu.FRAME_CYCLES = 32760 if hz == 50 else 27200
    m = emu.Atari(ROOT/'praxis.xex', pal=hz==50, vbxe_page=page)
    labels = emu.load_labels(ROOT/'praxis.lab')
    ram = m.mem.ram
    def get(name,i=0):
        return ram[labels[name.upper()]+i]
    def put(name,value,i=0):
        ram[labels[name.upper()]+i] = value & 255
    def word(name,value):
        put(name,value)
        put(name,value>>8,1)
    def call(name):
        m.call(labels[name.upper()],limit=60000)
    def velocity(i):
        # Signed 8.8 pixels per update for everything except guided missiles.
        return tuple(((get(hi,i)<<8|get(lo,i))+32768)%65536/256-128
                     for hi,lo in (('bdx','missile_vx_rem'),('bdy','missile_vy_rem')))
    count=labels['EVENTCOUNT']
    patterns=json.loads((ROOT/'gen/patterns.json').read_text())
    assert len(patterns)==count
    slots=labels['NEN']
    def frames(n,pot=0,**keys):
        def sample(_):
            for i,rest in enumerate(idle):
                ram[0x270+i]=229-rest if pot & (1<<i) else rest
            return keys
        m.run_frames(n,sample)
    def restart():
        call('reset')
        put('barrage_pending',0)  # Individual cartridge fixtures start after the heavy.
        word('event',count)
        put('mode',1)
        m.set_input()
        for i,rest in enumerate(idle):
            ram[0x270+i]=rest
    def update():
        put('iframes',90)
        call('update')
    def encounter(index):
        restart()
        word('barrage_event',index)
        word('event',index)
        word('world',get('worldlo',index)+256*get('worldhi',index))
        update()
        word('event',count)
    idle=(228,228)
    alternate=hz==60
    if alternate:m.consol=5  # Hold SELECT while loading.
    m.boot()
    m.consol=7
    fleets=json.loads((ROOT/'editor/default-hulls.json').read_text())
    for key,name in fleets.items():
        if alternate:name=('abyss' if name.startswith('salvage-') else 'salvage')+'-'+key
        pose=get('enemytype',int(key))
        addr=get('srclo',pose)+256*get('srcmid',pose)+65536*get('srchi',pose)
        with Image.open(ROOT/'editor/art'/(name+'.png')) as image:
            if key=='10' and image.width<11:  # The build centres the narrow towers.
                wide=Image.new('L',(11,image.height))
                wide.paste(Image.frombytes('L',image.size,image.tobytes()),((11-image.width)//2,0))
                image=wide
            expected=bytes(c+31 if c else 0 for c in image.getdata())
        assert bytes(m.vram[addr:addr+len(expected)])==expected,(hz,name)
    m.run_frames(8)  # OS shadows initially zero.
    frames(3)
    assert get('mode')==0
    frames(3,trig=1)
    frames(65,stick=13)  # Skip the council briefing to the pilot dossiers.
    frames(35)
    frames(4,trig=1)
    assert get('mode')==1
    put('barrage_pending',0)
    if get('barrage_slot')<slots:
        put('ehp',0,get('barrage_slot'))
    word('event',count)  # Isolate weapon input from enemy collisions.
    for i in range(labels['NB']):put('by',0,i)
    # Poll the actual POKEY keyboard path during flight and check every sprite
    # address, including the directional plumes and the death flash.
    skins=json.loads((ROOT/'gen/player-frames.json').read_text())
    for index,(name,key) in enumerate(zip(skins,(0x1f,0x1e,0x1a,0x18,0x1d,0x1b,0x33))):
        m.kbcode=key
        m.skstat=0xfb
        m.run_frames(3)
        assert get('active_pilot')==index and get('mode')==1
        for j in range(labels['PILOT_POSE_COUNT']):
            pose=get('pilot_pose',j)
            addr=get('srclo',pose)+256*get('srcmid',pose)+65536*get('srchi',pose)
            pixels=base64.b64decode(skins[name][str(pose)])
            assert bytes(m.vram[addr:addr+len(pixels)])==pixels,(name,pose)
    m.set_input()
    m.kbcode=0x1f
    m.run_frames(3)
    assert get('active_pilot')==6  # KBCODE retains the last key after release.
    # A mirrored second port trigger and the third-button paddle can both
    # accompany primary fire in an emulator profile.
    initial_volley=get('volley')
    for _ in range(20):
        frames(1,trig=1,trig1=1,pot=2)
        assert get('charge')==0 and get('bomb_age')==0
    assert get('volley')!=initial_volley
    for keys in ({'dash':1},{'pot':1}):
        frames(32)
        frames(12,**keys)
        assert get('charge')>0,(hz,keys)
        frames(2)
        assert get('charge')==0 and get('bomb_age')>0
    frames(32)
    frames(62,pot=1,trig=1)
    first=get('charge')
    frames(3,dash=1,trig=1)
    assert get('charge')>=first and get('volley')>0
    if capture:m.screenshot(capture)
    frames(2)
    assert get('bomb_age')>0 and get('bomb_distance')>70

    # Every effect plays exactly the segments of its table entry, then
    # leaves the channel silent and free.
    def offset(name):return labels[name.upper()]-labels['FX_TABLE']
    def expected(name):
        at=labels[name.upper()];frames=[]
        while ram[at]:
            head,freq,ctrl,delta=ram[at:at+4]
            count=head&31;every=(0,1,2,4)[head>>5]
            for age in range(count):
                if age:
                    freq=(freq+delta)&255
                    if every and (count-age)%every==0 and ctrl&15:ctrl-=1
                frames.append((freq,ctrl))
            at+=4
        return frames
    channels=dict(fx_primary=('laser','loss_dive'),
        fx_secondary=('charge_chirp','bomb_launch','siren','blast'),
        fx_impact=('impact','heavy_zap','menu_tick','menu_move','menu_select'),
        fx_heavy=('pop','boom','ship_loss','boss_boom'))
    assert m.pokey[8]==0
    for voice,(request,names) in enumerate(channels.items()):
        for name in names:
            call('silence');put(request,offset(name))
            steps=expected(name)
            assert 0<len(steps)<100
            for step in steps:
                call('sound_tick')
                assert tuple(m.pokey[2*voice:2*voice+2])==step,(name,step)
            call('sound_tick')
            assert m.pokey[2*voice+1]==get(request)==get(request,1)==0,name
        # A later entry interrupts an earlier one, never the other way round.
        call('silence')
        put(request,offset(names[-1]));call('sound_tick')
        put(request,offset(names[0]));call('sound_tick')
        assert get(request,1)==offset(names[-1])
    # The gun ends before the next PAL volley, so held fire stays a series of shots.
    assert len(expected('laser'))<=4
    # The driver runs from the deferred vertical blank.
    assert ram[0x224]+256*ram[0x225]==labels['SOUND_VBI']

    call('silence')
    put('charge',18)
    call('release_bomb')
    assert get('fx_secondary')==offset('bomb_launch')

    # The size of the wreck selects the explosion; one frame keeps the largest.
    for kind,name in ((1,'pop'),(2,'boom'),(7,'boom'),(9,'boss_boom'),(11,'boss_boom'),(25,'pop')):
        call('silence');put('barrage_slot',255)
        put('etype',kind);m.cpu.a=0;m.cpu.y=0;m.cpu.p|=2;call('record_hit')
        assert get('fx_heavy')==offset(name),kind
    put('fx_heavy',offset('boom'));put('etype',1)
    m.cpu.a=0;m.cpu.y=0;m.cpu.p|=2;call('record_hit')
    assert get('fx_heavy')==offset('boom')
    call('silence');put('barrage_slot',0)
    m.cpu.a=0;m.cpu.y=0;m.cpu.p|=2;call('record_hit')
    assert get('fx_heavy')==offset('boom')
    put('barrage_slot',255)
    call('silence')

    # Observe the blitter commands for an idle weapon, a held sight, the
    # three projectile poses and each impact frame at an unclipped position.
    put('px',64);put('py',110);put('bomb_x',64);put('bomb_y',64)
    def weapon_command(charge,age,splash=0):
        put('splash_clock',splash);put('splash_x',64);put('splash_y',64)
        put('splash_world',get('world'))
        put('charge',charge);put('bomb_age',age)
        word('list',0x9000)
        call('draw_target')
        end=get('list')+256*get('list',1)
        if end==0x9000:return None
        assert end==0x9015
        start=0xe000
        return tuple(int(m.vram[start+i]) for i in (0,1,2,12,14))
    assert weapon_command(0,0) is None
    assert weapon_command(65,0) is not None
    assert len({weapon_command(0,age) for age in (2,10,18)})==3
    assert [weapon_command(0,0,i)[-2:] for i in range(1,14,2)]==[(2*r,2*r) for r in (5,9,13,17,20,22,22)]

    # Follow the real campaign cursor from the opening through a full preset cycle.
    call('reset')
    m.set_input()
    seen=[]
    previous_event=-1
    anchors=[i for i in range(count) if get('event_cfg',i)&128]
    assert anchors[0]==0
    for tick in range(16000):
        update()
        slot=get('barrage_slot')
        if slot<slots:
            assert get('eny',slot)<=22
            assert all(i==slot or not get('ehp',i) or get('cfg_ground',get('cfg',i)) for i in range(slots))
        if slot>=slots or not get('barrage_volleys'):
            continue
        cursor=get('event')+256*get('event',1)
        if cursor==previous_event:
            continue
        pattern=get('barrage_pattern')
        assert pattern==len(seen)%6 and (anchors.index(cursor)-anchors.index(previous_event)>=5 if seen else cursor==0),(pattern,cursor,seen)
        assert any(get('by',i) and get('round_type',i)==128+pattern for i in range(labels['NB']))
        seen.append(pattern)
        previous_event=cursor
        if len(seen)==7:
            break
    assert seen==[0,1,2,3,4,5,0],seen
    # A continue during a heavy restarts its pattern. A cannon kill releases the wave.
    call('offer_continue')
    put('latch',0)
    m.set_input(trig=1)
    call('continue_input')
    update()
    assert get('barrage_pattern')==0 and get('barrage_volleys')==0
    slot=get('barrage_slot')
    assert slot<slots
    for _ in range(8):update()
    assert get('eny',slot)==22
    entry_x=get('enx',slot)
    for _ in range(16):update()
    assert get('enx',slot)!=entry_x
    m.set_input()
    put('ehp',1,slot)
    put('sx',get('enx',slot))
    put('sy',get('eny',slot)-15+6)
    update()
    assert get('ehp',slot)==0 and get('barrage_slot')==255
    update()
    assert get('event')+256*get('event',1)>previous_event
    print(f'{hz} Hz: all six moving barrages in clear airspace above the waves.',flush=True)
    restart()

    # Pending encounters wait even for a fighter that is still entering.
    put('barrage_pending',1)
    put('cfg',0);put('etype',1);put('ehp',5);put('visible',0)
    for _ in range(179):call('barrage_clock')
    assert get('barrage_slot')==255 and get('barrage_pending')==1
    call('barrage_clock')
    assert get('barrage_pending')==0 and get('waves_to_barrage')==1

    # Both wagon mounts keep seven ordinary shells, then aim three slow spokes.
    for kind,profile in ((2,4),(3,3)):
        restart()
        put('cfg',profile);put('etype',kind)
        put('enx',64);put('eny',32);put('px',64);put('py',110)
        for name in ('pos_xhi','pos_yhi','muzzle_dx','muzzle_dy','shot_kind'):
            put(name,0)
        put('shot_speed',23)
        for shot in range(8):
            m.cpu.x=0;m.cpu.a=192;call('spawn_round')
            bullets=[i for i in range(labels['NB']) if get('by',i)]
            assert len(bullets)==(3 if shot==7 else 1)
            if shot==7:
                # The enemy sits straight above the ship: one level spoke, two mirrored.
                dx,dy=zip(*(velocity(i) for i in bullets))
                left,middle,right=sorted(dx)
                assert abs(middle)<=1/256 and right>.2 and abs(left+right)<=2/256,dx
                assert all(v>0 for v in dy)
            for i in bullets:put('by',0,i)

    # Test input, launch, flight and both delayed splash regions in the live update.
    # Ground hulls are stationary here so the test isolates the impact geometry.
    restart()
    for i,(x,y) in enumerate(((64,18),(82,18),(64,60))):
        put('ehp',50,i);put('etype',2,i);put('cfg',3,i)
        put('parent_slot',255,i);put('enx',x,i);put('eny',y,i)
        put('visible',1,i);put('hitx',2,i);put('hity',2,i)
    m.set_input(dash=1)
    for _ in range(128):call('charge_bomb')
    m.set_input()
    call('release_bomb')
    assert get('bomb_distance')==80
    put('px',90)
    for _ in range(20):call('step_bomb')
    assert get('bomb_x')==64 and get('ehp')==50
    call('step_bomb')
    assert get('bomb_age')==0 and get('splash_clock')==1
    assert get('fx_secondary')==labels['BLAST']-labels['FX_TABLE']
    for _ in range(15):call('step_bomb')
    assert get('splash_clock')==0
    assert [get('ehp',i) for i in range(3)]==[30,40,50]

    # Hit one placement in a reused terrain strip. Other placements keep their HP.
    restart()
    i=labels['GROUND_COUNT']//2
    world=get('ground_ylo',i)+256*get('ground_yhi',i)-50
    word('world',world);put('bomb_y',52);put('bomb_x',get('ground_x',i)+2)
    m.cpu.a=10;call('set_radius')
    m.cpu.a=1;call('ground_blast')
    assert get('ground_damage',i)==10
    call('ground_reset')
    assert get('ground_damage',i)==0

    # Exercise the actual renderer dispatch, including the intact turret pose.
    for kind,pattern,skin in [(1,1,'WAVE_INFECTED_DART'),(1,4,'WAVE_INFECTED_GUNSHIP'),(1,2,'WAVE_INFECTED_MANTA'),
                              (1,8,'WAVE_INFECTED_CRESCENT'),(1,13,'WAVE_INFECTED_LANCE'),(2,3,None)]:
        event=next(i for i in range(count) if get('spawntype',i)==kind and patterns[i]==pattern)
        encounter(event)
        slot=slots-1
        assert get('etype',slot)==kind
        put('visible',1,slot);put('actor_vx',0,slot);put('enx',get('px'),slot)
        normal=labels[skin] if skin else get('enemytype' if kind==1 else 'turretpose1',kind)
        for flash,beat in ((0,0),(0,4),(1,0),(1,4)):
            put('hitflash',flash,slot);put('ticks',beat)
            drawn=normal+(beat>>2 if skin else 0)
            m.cpu.x=slot;m.cpu.pc=labels['DRAW_ENEMY']
            for _ in range(40):
                if m.cpu.pc==labels['POSE_READY']:break
                m.step()
            assert m.cpu.pc==labels['POSE_READY']
            assert m.cpu.y==(get('flash_pose',drawn) if flash else drawn)

    # Independently integrate the opening fighter's PICO-8 steering equations.
    # The first aimed shot must occur after its 100-update wait.
    encounter(0)
    x,y,h,p=126.,131.,0.,-2.
    goal_y=41.
    source_error=0.
    first_shot=None
    for age in range(1,107):
        if age>1:update()
        goal_y+=.75
        length=math.hypot(51-x,goal_y-y)
        h=(h+.04*(51-x)/length)*.99
        p=(p+.04*(goal_y-y)/length)*.99+.3333*.01
        x+=h;y+=p
        if age<=100:
            source_error=max(source_error,math.hypot(get('enx',slots-1)-x,get('eny',slots-1)-y))
        if first_shot is None and any(get('by',i) for i in range(labels['NB'])):
            first_shot=age
    assert first_shot==101,first_shot
    assert source_error<3.5,source_error
    print(f'{hz} Hz: opening shot on update {first_shot}, maximum opening trajectory difference {source_error:.2f} pixels',flush=True)

    if hz==60:
        # Observe the actual calls made by the cartridge-derived gun programs.
        # The spiral fires both edges of a narrow fan on each two-tick beat.
        def attempts(kind,pattern,ticks):
            event=next(i for i in range(count) if get('spawntype',i)==kind and patterns[i]==pattern)
            encounter(event)
            emitted=[]
            step=m.step
            try:
                for age in range(2,ticks+1):
                    def observe():
                        if m.cpu.pc==labels['SPAWN_ROUND']:
                            emitted.append((age,m.cpu.a,get('shot_kind')))
                        step()
                    m.step=observe
                    update()
            finally:m.step=step
            return emitted
        spiral=attempts(4,5,110)
        assert [a for a,_,_ in spiral]==[103,103,105,105,107,107,109,109],spiral
        assert all(kind==6 for _,_,kind in spiral)
        assert len(set(angle for _,angle,_ in spiral))==8
        battery=attempts(2,3,150)
        assert [a for a,_,_ in battery]==[142,145,148],battery
        missiles=attempts(5,6,65)
        assert [(a,k) for a,_,k in missiles]==[(61,1),(63,1)],missiles
        seen=set()
        for event in range(count):
            kind,pattern=get('spawntype',event),patterns[event]
            if (kind,pattern) in seen:continue
            seen.add((kind,pattern))
            encounter(event)
            for tick in range(760 if kind in (8,9,11) else 320):
                update()
                if not any(get('ehp',i) for i in range(slots)):break
        assert len(seen)==19
        print('Exercised all 19 enemy type and script combinations.',flush=True)

    # The score carries through all four live digits.
    restart()
    for i in range(4):put('score',9 if i<3 else 4,i)
    put('chain',0);call('add_score')
    assert [get('score',i) for i in range(4)]==[0,0,0,5]

    # A boss bar is an eighth of its energy, and a third of that sets the hull alight.
    for kind,energy,full,commands in ((11,680,85,2),(11,200,85,3),(9,390,48,2),(9,8,48,3)):
        restart()
        word('world',2600)
        put('ehp',energy&255 or 1);put('hp_at_zero',int(not energy&255));put('hp_high',energy>>8)
        put('etype',kind);put('visible',1);put('enx',64);put('eny',40)
        word('list',0x9000)
        m.vregs[0x5f]=0x8e
        call('boss_show')
        assert (get('boss_fill'),get('boss_full'))==(energy>>3,full)
        end=get('list')+256*get('list',1)
        assert end==0x9000+21*commands,(kind,energy,hex(end))
        widths=[int(m.vram[0xe000+21*(commands-2+i)+12])+1 for i in (0,1)]
        assert widths==[full+2,energy>>3],widths
    # The alarm sounds only while a boss is about to arrive.
    for scroll,down,sounds in ((1835,0,1),(1835,1,0),(1900,0,0),(300,1,1),(260,1,0)):
        restart()
        word('world',scroll);put('midboss_down',down);put('ticks',16);put('fx_secondary',0)
        word('list',0x9000)
        call('boss_show')
        assert (get('fx_secondary')>0)==bool(sounds),(scroll,down)

    # A fighter kill raises the difficulty by two and a battery by five. The range
    # that contains it climbs as the stage scrolls by.
    for kind,gain in ((1,2),(2,5)):
        restart()
        put('etype',kind);put('cfg',0);put('parent_slot',255);put('rank_value',30)
        m.cpu.x=0;m.cpu.y=0;call('cart_kill')
        assert get('rank_value')==30+gain
    for scroll,low,high in ((5988,10,58),(1300,28,76),(200,33,81)):
        for start,limit in ((0,low),(90,high)):
            restart()
            word('world',scroll);put('chain_timer',9);put('rank_value',start)
            call('rank_step')
            assert get('rank_value')==limit,(scroll,start,get('rank_value'))

    # Two shots overlapping the same missiles must kill the high slot first,
    # then skip that stale index and damage the surviving low slot.
    restart()
    for slot,hp in ((0,3),(63,1)):
        put('bx',60,slot);put('by',30,slot);put('round_type',1,slot)
        for name in ('bdx','bdy','round_fx','round_fy','missile_vx_rem','missile_vy_rem'):
            put(name,0,slot)
        put('missile_hp',hp,slot)
    for slot in (0,1):
        put('sx',60,slot);put('sy',36,slot)
    update()
    assert get('by',63)==0 and get('missile_hp',0)==2
    assert get('sy',0)==get('sy',1)==0

    # Deliver a live hostile round through the normal collision path.
    for remaining in (2,1):
        restart()
        put('lives',remaining)
        put('px',12);put('py',5)
        put('bx',13);put('by',5);put('bdx',0);put('bdy',0);put('round_type',0)
        put('missile_vx_rem',0);put('missile_vy_rem',0)
        put('iframes',0)
        call('update')
        assert get('death_age')==2 and get('fx_primary')==offset('loss_dive')
        assert (get('cross_x'),get('cross_y'))==(15,5)
        frozen_world=(get('world'),get('world',1))
        put('by',60,1)
        m.set_input(dash=1,trig=1,stick=7)
        dive=expected('loss_dive')
        for age in range(2,32):
            assert get('death_age')==age and get('lives')==remaining
            word('list',0x9000)
            call('sound_tick')
            assert tuple(m.pokey[:2])==dive[age-2]
            call('draw_death')
            # The cross is clipped at the top left, and disappears on flip 28.
            assert get('list')==21*(2 if age<28 else 1)
            call('update')
        assert frozen_world==(get('world'),get('world',1))
        assert get('by',1)==0 and get('lives')==remaining-1
        for age in range(32,labels['DEATH_END']):
            assert get('death_age')==age and get('mode')==1
            word('list',0x9000)
            call('sound_tick')
            assert m.pokey[1]==0
            if age==32:assert tuple(m.pokey[6:8])==expected('ship_loss')[0]
            call('draw_death')
            assert get('list')==21
            call('update')
        assert get('charge')==0 and get('death_age')==0 and get('px')==12
        assert frozen_world!=(get('world'),get('world',1))
        call('sound_tick')
        assert m.pokey[1]==0 and m.pokey[7]&15==0
        if remaining==2:assert get('py')==122 and get('iframes')==100
        else:assert get('mode')==4 and get('latch')==1
    print(f'{hz} Hz: collision, shrinking cross, debris, respawn and final loss passed.',flush=True)

    # A fire button held through death must be released before confirming.
    def menu(trig=0,stick=15,elapsed=1):
        m.set_input(trig=trig,stick=stick)
        put('elapsed_vbl',elapsed)
        call('continue_input')
    menu(trig=1)
    assert get('mode')==4 and get('credits_left')==3
    menu(stick=14)
    assert get('menu_choice')==1
    menu(stick=14)
    assert get('menu_choice')==1
    menu(trig=1)
    assert get('mode')==2 and get('credits_left')==3
    restart()
    # Replay the current wave, including cursors above 255 and compound bosses.
    def value(name):
        return get(name)+256*get(name,1)
    def spawn_at(index,after_heavy=False):
        if after_heavy:
            word('barrage_event',index)
        word('event',index)
        word('world',get('worldlo',index)+256*get('worldhi',index))
        call('update')
    # A formation past index 255, the midboss, its successor and the walker.
    late=next(i for i in range(count) if get('worldlo',i)+256*get('worldhi',i)==2092)
    midboss=patterns.index(10)
    assert late>255
    for index in (0,8,late,midboss,midboss+1,count-3):
        restart()
        if index==midboss+1:put('midboss_down',1)
        spawn_at(index,after_heavy=True)
        assert value('wave_event')==index
        start=value('wave_scroll')
        # Advance to another member of the wave before losing the ship.
        if index in (0,8,late,count-3):spawn_at(index+1)
        if index==count-3:spawn_at(count-1)
        assert value('wave_event')==index
        put('score',8);put('chain',7);put('by',80);put('charge',50)
        m.set_input()
        call('offer_continue')
        menu(trig=1)
        assert get('credits_left')==2 and get('lives')==3 and get('mode')==1
        assert all(get(k)==0 for k in ('score','chain','by','charge','death_age'))
        assert value('world')==start and value('event')==index
        assert get('midboss_down')==int(index==midboss+1)
        for _ in range(46):call('update')
        assert get('iframes')==104 and get('py')==109 and value('event')>index
        if index==count-3:
            active=[get('etype',i) for i in range(slots) if get('ehp',i)]
            assert active.count(12)==2 and 11 in active
        call('update')
        assert get('volley')==1
    # A new wave crossing during the fatal breakup cannot replace the anchor.
    restart()
    spawn_at(late,after_heavy=True)
    put('lives',0);spawn_at(late+2)
    assert value('wave_event')==late
    for left in (2,1,0):
        m.set_input();call('offer_continue');menu(trig=1)
        assert get('credits_left')==left and value('event')==late
    call('offer_continue')
    assert get('mode')==2
    restart()
    call('offer_continue')
    assert get('second_length')==hz
    for _ in range(9):menu(elapsed=hz)
    menu(elapsed=hz-1)
    assert get('mode')==4 and get('seconds_left')==0
    menu()
    assert get('mode')==2 and get('credits_left')==3
    print(f'{hz} Hz: wave retries, entry, credit exhaustion, decline and timeout passed.',flush=True)

    # Let both feet, the walker body, and its four weapon mounts spawn together.
    restart()
    word('barrage_event',count-3);word('event',count-3);word('world',271)
    for _ in range(720):update()
    boss=next(i for i in range(slots) if get('etype',i)==11 and get('ehp',i))
    assert get('visible',boss) and any(get('by',i) for i in range(labels['NB']))
    for i in range(slots):
        if get('parent_slot',i)==boss and get('ehp',i):
            m.cpu.y=i;call('cart_kill');put('ehp',0,i)
    assert get('global_t1')==4 and get('pc_hi',boss)*256+get('pc_lo',boss)==labels['WALKER_FINAL_PHASE']
    for _ in range(170):update()
    put('hp_high',0,boss);put('ehp',1,boss);put('var_nv',0,boss)
    put('sx',get('enx',boss));put('sy',get('eny',boss)+6)
    update()
    assert get('mode')==3
    # Same reset path used by fire after the victory screen.
    restart()
    assert get('lives')==3 and get('global_t1')==0 and get('charge')==0
    print(f'Passed bomb, terrain, walker and reset checks at ${page:02x}00.',flush=True)


if __name__=='__main__':
    # Optional arguments: a rate (50 or 60) to run alone, and a screenshot path.
    args=sys.argv[1:]
    rate=int(args.pop(0)) if args and args[0] in ('50','60') else None
    if rate!=60:verify(0xd6,50,args[0] if args else None)
    if rate!=50:verify(0xd7,60)

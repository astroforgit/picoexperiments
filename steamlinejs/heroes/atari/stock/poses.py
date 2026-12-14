"""Six native 16x10 poses for each of the 30 unit IDs.

The gait, bow draw, mounted charge, flying and casting silhouettes follow
art/pose-study.png. Row zero is free for the team bar. Sprites are compiled
once; no body parts are transformed by the 6502 during battle.
"""
from details import fighter

def pose(unit,phase):
    # The first ten source silhouettes form the allied equipment families.
    family=[0,1,2,3,4,4,5,5,6,7,7,7,8,9,9]
    source=family[unit] if unit<15 else unit-5
    flat=fighter(source)
    rows=[list(''.join('.gw+'[c] for c in flat[i:i+16])) for i in range(0,160,16)]
    def put(y,x,s):
        assert 0<=x<=16-len(s),(unit,phase,y,x,s)
        rows[y][x:x+len(s)]=s
    def line(y,s):
        put(y,0,s.center(16,'.'))
    def shift(y,n):
        rows[y]=(['.']*n+rows[y])[:16] if n>=0 else (rows[y]+['.']*(-n))[-16:]
    # Identity stays visible across tiers even on the army strip.
    if unit==1:
        put(1,12,'ww')
        put(2,12,'wg')
    if unit==5:
        line(1,'wwggwww..gw')
        line(2,'..wggwww..w')
        put(6,2,'www')
    if unit==7:
        put(1,2,'ggwwww')
        put(2,2,'g.w')
        put(5,1,'+++')
    if unit==8:
        put(2,10,'ggw')
        put(5,3,'wgwgw')
    if unit in (9,10,11):
        if unit==9:
            line(1,'..www.....g')
            line(2,'.w+++w...wgw')
            line(3,'.wwwww....g')
        if unit==10:
            put(1,4,'wwgww')
            put(2,4,'wgggw')
            put(3,4,'wwgww')
            put(8,3,'wwgww')
        if unit==11:
            line(1,'...w....g.')
            line(2,'..wgw..ggg')
            line(3,'.wwgww..g.')
            put(7,4,'wwgww')
            put(8,4,'wgggw')
    if unit==14:
        put(1,3,'wgwwwww')
        put(3,2,'wgggggggw')
        put(8,5,'wgwgw')
    if unit==19:
        put(5,1,'ggggwwg')
        put(6,2,'w..g')
    if unit==23:
        put(6,6,'gggg')
        put(8,9,'gg.g')
        put(9,11,'gg')
    if unit==24:
        put(3,7,'ggwggw')
        put(5,8,'ggggg')
    if unit==25:
        put(6,1,'gg++gg')
        put(8,1,'++gg')
        put(9,0,'ggg++')
    if unit==26:
        put(4,1,'g++')
        put(5,1,'gg+')
        put(6,2,'g+')
        put(8,2,'g')
    if unit==27:
        put(1,5,'ggggggg')
        put(2,4,'g+++++++g')
    enemy=unit>=15
    direction=-1 if enemy else 1
    armor='g' if enemy else 'w'
    flying=unit in (17,23,26)
    mounted=6<=unit<=8
    robed=unit in (9,10,11,12,13,14,22,25,27,28,29)
    beast=unit in (15,16,24)
    # Opposite contacts and passing positions. The engine raises the
    # passing feet; keep the stride inside the cell even on the top rank.
    if phase in (1,2,3):
        swing=[0,1,0,-1][phase]
        if mounted:
            for y in range(1,4):shift(y,swing)
            legs=[(),('...ww...www','...w.w.w.w.','....ww.w...'),
                  ('..www...ww.','..w..w...ww','ww....w...ww'),
                  ('..www..www.','..w.ww.ww..','...ww...ww.')][phase]
        elif beast:
            for y in range(2,7):shift(y,swing)
            legs=[(),('..ggggg..gg','..g..gg.gg.','...ww..ww..'),
                  ('...ggggggg.','..gg..g..gg','.ww....g..ww'),
                  ('..gg.ggggg.','...gg..gg.g','..ww....ww.')][phase]
        elif robed:
            for y in (1,2,3,4):shift(y,swing)
            for y in (7,8):shift(y,-swing)
            legs=[(),('..w+w+ww..','..wwg+ww..','..wwww.w..'),
                  ('.ww++w+w..','ww+gwg+ww.','wwww...ww.'),
                  ('..ww+g+w..','..w+ww+ww.','...w.wwww.')][phase]
        else:
            for y in (4,5,6):shift(y,swing)
            legs=[(),('..wwwww...','...ww.w...','...www....'),
                  ('..www.ww..','..w..w.w..','.ww....www'),
                  ('...wwww...','..w.ww....','....www...')][phase]
        for j,s in enumerate(legs):line(7+j,s.replace('w',armor) if not beast else s)
        if unit==1:
            for y in (7,8,9):put(y,13,'g')
        if unit in (3,4,5):
            put(7,12,'w')
            put(8,11,'w')
    if flying:
        # Keep the face and body clear of independently flapping wings.
        wings=[('gg..','g+g.','g++g','g+g+','.g.g','....','....'),
               ('....','....','ggg.','g++g','..g+','...g','....'),
               ('....','....','....','..gg','.g++','g+g.','g...'),
               ('....','....','..g.','.ggg','g++g','.g..','....'),
               ('.gg.','g+gg','g++g','.g++','..gg','....','....'),
               ('....','....','....','gggg','+g++','g.gg','....')][phase]
        for y,s in enumerate(wings,1):
            put(y,0,s);put(y,12,s[::-1])
        if unit==23:put(9,10,'gggg')
        if unit==17:
            put(4,6,'w..w')
            put(6,6,'gwwg')
        if unit==26:put(1,4,'g......g')
    if phase>=4:
        release=phase==5
        # The attack gesture is on the leading side, independent of travel.
        for y in range(1,7):shift(y,direction if release else -direction)
        if unit in (3,4,5,20,27):
            bow=['..w..','...w.','....w','.gggw','ggggw','....w','...w.','..w..']
            if release:bow=['.w...','..w..','...w.','...w.','ggggw','...w.','..w..','.w...']
            for y,s in enumerate(bow,1):
                put(y,0 if enemy else 11,s[::-1] if enemy else s)
            put(5,5,'wwggww' if release else 'wggggw')
            if unit==27:
                put(2,6,'ggggggggg')
                put(3,6,'g++++++gg')
                put(5,0,'wwwwggggg' if release else '..ggggggg')
        elif mounted:
            if release:
                put(3,7,'gggggggww')
                put(4,6,'wwg')
                line(8,'ww..ww....ww')
                line(9,'w....w.....ww')
            else:
                put(1,9,'..ww')
                put(2,9,'.wg')
                put(3,8,'wg')
                put(4,7,'wg')
        elif unit in (9,10,11,12,13,14,22,28,29):
            head=['.w.g.','..w..','gwgwg','..w..','.g.g.'] if release else ['..w..','.wgw.','..w..','..g..','..g..']
            for y,s in enumerate(head,1):put(y,0 if enemy else 11,s)
            put(5,4 if enemy else 9,'ggww' if release else 'wgg.')
            if unit==22:
                put(1,0,'w.g.w' if release else '.ggg.')
                put(2,0,'.wgw.' if release else '.w.w.')
                put(3,0,'gwwwg' if release else '..g..')
            if unit==28:
                put(1,0,'.w.w.' if release else '.....')
                put(2,0,'wwwww' if release else '...gg')
                put(3,0,'.www.' if release else '...wg')
                put(4,0,'..w..' if release else '....w')
            if unit==29:
                put(2,0,'gwwwg' if release else '.gwg.')
                put(3,0,'wwwww' if release else '.ggg.')
                put(4,0,'gwwwg' if release else '..g..')
            if unit in (9,10,11):
                put(1,13,'w')
                put(2,12,'www')
                put(3,13,'w')
            if release:put(6,3 if enemy else 10,'www')
        elif beast or flying:
            # Small jaws, long snout, diving wings, hooked tail, heavy
            # claws and a horned dive each break the silhouette differently.
            attacks={
                15: (('..gww','..ggg','...ww'), ('ggggg','w..w.','gggg.')),
                16: (('..gwgg','..gggg','..www.'),('wgggggg','ggggg..','.w..w..')),
                17: (('..wggw','...ggg','...ww.'),('ggwggg','ggggg.','.w.w..')),
                23: (('..g.wg','..gggg','....wg'),('w....g','wggggg','w....g')),
                24: (('..gggg','..wwww','...ggg'),('ggggggg','w..w..w','gggggg.')),
                26: (('w...gw','.ggggg','..gggw'),('wgggggg','.wggggg','wgggg..')),
            }
            for j,row in enumerate(attacks[unit][release]):put(4+j,0,row)
            if unit==16:put(7,9,'gg...gg')
            if unit==17:put(7,3,'wwg' if release else 'ggw')
            if unit==23:put(8,10,'gg..gg' if release else '.gggg.')
            if unit==24:put(8,0,'wwwgg' if release else '..www')
            if unit==26:put(2,2,'wg...gw' if release else '.w...w.')
        elif unit==1:
            if release:
                put(4,9,'......w')
                put(5,6,'wwggggggww')
                put(6,9,'......w')
                line(9,'www.....ww')
            else:
                put(1,10,'ww.')
                for y in range(2,9):
                    put(y,10+y//3,'g')
        elif unit==18:  # Bone shard
            for y,row in enumerate(('..w..','..ww.','.w.gw','wwggg','..gg.') if release
                                   else ('...w.','..ww.','...w.','...gg','....g'),1):
                put(y,0,row)
        elif unit==19:  # Zombie reaches with both hands
            put(4,0,'wwggggg' if release else '..wggg.')
            put(6,0,'.wwgggg' if release else '...wggg')
            put(7,9,'ggg..' if release else '.gggg')
        elif unit==21:  # Ogre holds this raised club while charging
            club=('......','......','..gggg','wwgggg','wggggg','wwwgg.','ggg...') if release else (
                '.wwwgg','gggggg','.gggg.','...g..','...gg.','...ggg','....gg')
            for j,row in enumerate(club):put(1+j,0,row)
        elif unit==25:  # Vampire spreads its cloak
            put(6,1,'g++++g')
            if release:
                put(4,0,'gggww')
                put(5,1,'w.wgg')
            else:put(4,1,'+g++')
        else:
            if release:
                put(4,9,'.g.....')
                put(5,8,'wggwwwww')
                put(6,9,'.g.....')
                line(9,'ww.......www')
            else:
                for y,s in enumerate(('ww...','.ww..','..ww.','..gg.','..wg.'),1):put(y,10,s)
    return [''.join(r) for r in rows]

def bank(pack):
    result=bytearray()
    for unit in range(30):
        frames=[]
        for phase in range(6):
            frame=pack(['.gw+'.index(c) for row in pose(unit,phase) for c in row])
            assert len(frame)==40
            frames.append(frame)
        assert len(set(frames))==6,unit
        result.extend(b''.join(frames)+bytes(16))
    return result

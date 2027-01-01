"""Run after quantum_tiles.py. Optional group argument: aliens, spy, doors, effects."""
from pathlib import Path
import sys
from PIL import Image
from spec import TILES,COLOURS
from check_art import check
dest=Path(__file__).parent/'tiles'
group=sys.argv[1] if len(sys.argv)>1 else 'all'
ink={c:COLOURS[k]+(255,) for c,k in zip('fbsago','floor black steel amber green orange'.split())}
ink['.']=(0,0,0,0)
char={v:k for k,v in ink.items()}
def get(name,n=0):
    with Image.open(dest/(name+'.png')) as im:
        im=im.convert('RGBA')
        return [''.join(char[im.getpixel((8*n+x,y))] for x in range(8)) for y in range(16)]
def sheet(name,frames):
    assert len(frames)==TILES[name][0],name
    im=Image.new('RGBA',(8*len(frames),16))
    for f,rows in enumerate(frames):
        assert len(rows)==16,(name,f,len(rows))
        for y,r in enumerate(rows):
            assert len(r)==8,(name,r)
            for x,c in enumerate(r): im.putpixel((8*f+x,y),ink[c])
    tmp=dest/(name+'.tmp')
    im.save(tmp,format='PNG')
    tmp.replace(dest/(name+'.png'))
    assert not check(name),check(name)
    print(name,len(frames))
def put(fr,x,y,c):
    fr[y]=fr[y][:x]+c+fr[y][x+len(c):]
def patch(fr,y,s):
    t=fr.copy()
    rows=s.split()
    t[y:y+len(rows)]=rows
    return t
def mirror(fr):return [r[::-1] for r in fr]
def low(s):
    t=s.split()
    return ['........']*(16-len(t))+t
if group in ('all','aliens'):
    e=get('enemy')
    idle=[e.copy() for i in range(6)]
    for i in (1,2,3):
        idle[i][:5]=e[1:5]+['gggggggg']
        put(idle[i],2,3,'ssss' if i==2 else 'gssg')
    idle[2][12:14]=['.gg..gg.','gg....gg']
    idle[4][6:8]=['.gffffg.','.gggggg.']
    idle[5][12]='ggg..ggg'
    sheet('enemy_idle',idle)
    legs=['ggfggfg. g.g..ggg ..g..g.. .g.....g','gffggfgg .gg..g.g g.....g. ......gg',
          '.gfggfgg ggg..g.g ..g..g.. g.....g.','ggfggffg g.g..gg. .g.....g gg......']
    for k,head in [('down','fggggggf .affffa. .gaffag. gggggggg ggfggfgg .faaaaf.'),
                   ('up','gggssggg gggssggg .gsggsg. gggssggg fgfggfgf .ggssgg.'),
                   ('side','gggsgggg gsgggffa .ggggfag gggggggg fgggfafa .gggggf.')]:
        frames=[]
        for i in range(4):
            crown=['.g....g. .gg..gg. gfggggfg gggssggg','........ gg....gg .gggggg. gggssggg'][i%2]
            if k=='side':crown=['..g.g... g.ggg.g. .ggggggg gggssgg.','........ .gg.g.g. g.ggggg. gggssggg'][i%2]
            t=['........']+crown.split()+head.split()+legs[i].split()+['........']
            if i%2:t[9]='ggfggfgg'
            frames.append(t)
        sheet('enemy_run_'+k,frames)
    sheet('enemy_bite',[e,low('g......g ggg..ggg .ggssgg. gggggggg faffffaf .faffaf. gggggggg gsassasg gffffffg gffffffg gffffffg gassssag .gggggg. gg....gg g......g ........'),
        low('g......g .gg..gg. ggssssgg fggggggf .aaffaa. gggggggg gssssssg gggggggg ggffffgg g.g..g.g g.g..g.g ..g..g.. ........'),
        patch(e,6,'.gffffg. .gffffg. gggggggg ggsggsgg gggggggg .gaaaag.')])

if group in ('all','spy'):
    rest=get('hero_idle')
    profile=get('hero_idle',1)
    back='..oooo.. .oaoooo. .oooooo. .ooaooo. .oooooo. .ooooos. ooobobs. oosbbbs. .bbsbb.b .bsbbbs.'.split()+rest[10:]
    for name,start in [('down',rest),('up',back)]:
        cycle=[start.copy() for i in range(4)]
        cycle[1]=patch(start,8,'.bsabb.. ..sbbbs. ..sbbb.. ..sbsb.. ..sbbs.. ..sbbs.. ..bb.... ..bbb...')
        cycle[2]=mirror(start)
        cycle[3]=mirror(cycle[1])
        for i,t in enumerate(cycle):
            if name=='up':t[8]=t[8].replace('a','s')
            if i in (1,3):
                t[4:8]=('ooobbo.. oosbbb.. osbsbsb. .sbbbsb.' if name=='down' else 'ooooooo. ooooobs. oobsbbs. .osbbbs.').split()
                if i==3:t[4:8]=mirror(t[4:8])
        sheet('hero_'+name,cycle)
    side=[]
    for i,pose in enumerate([
        '.osbbb.. o.sbsb.b ..sbsbbb .bsbab.. b.sbbb.. ..sbbbb. ..bb.sb. .sb..sb. bb...bb. b....bb. .....bbb',
        'oosbsb.. o.sbsb.. ..sbbb.. ..sbab.. ..sbbb.. ..sbbb.. ..sbsbb. ..sb.bb. ..bb.... ..bb.... ..bbb...',
        '.osbbb.. .bsbbs.. bsbbbs.. b.babbb. ..sbbb.b .sbbbb.. .sb..sb. .bb..sb. bb....bb ......bb .....bbb',
        '..sbbb.. .osbsb.. o.bbsbb. ..sbab.. ..sbbb.. ..sbbb.. .sbsbb.. .bb.sb.. ....bb.. ....bb.. ....bbb.']):
        t=profile[:5]+pose.split()
        if i in (1,2):t[3:5]=['ooob.ao.','o.obb...']
        side.append(t)
    sheet('hero_side',side)
    stride=['.sbbbb.. .sb.sb.. .bb.bb.. ....bb.. ....bbb.', '..sbbbb. ..sb.bb. ..bb.bb. ..bb.... .bbb....']
    for k,t in [('down',rest),('up',back),('side',profile)]:
        seq=[]
        for i in range(2):
            pose=['........']+t[:5]
            if k=='down':pose+='osbbbbso ssbbbbsb sbbaabbs bbbsbsbb .sbbbbb.'.split()
            if k=='up':
                pose[1:]=['b.oooo.b','bsoooosb','ssooooss','.boaoob.','.oooooo.']
                pose+='oosbbsb. oosbbsb. .sbsbb.. .sbbbb.. .sbbbbb.'.split()
            if k=='side':
                pose[1:]=['...oooo.','..ooaao.','.ooobbo.','ooob.ao.','o.obb..b']
                pose+='o.sbbssb .ssbbbbb .sbbs..b .babsssb .sbbb...'.split()
            pose+=stride[i].split()
            if k=='side':pose[11:]=['.sb.sbb. .sb..bb. sb...bb. b....bb. .....bbb','..sbbb.. .sb.bb.. .bb.bb.. .bb..... .bbb....'][i].split()
            seq.append(pose)
        sheet('hero_push_'+k,seq)
    hip=patch(rest,9,'.sbbbs.. .sbbbs.. .sb.bs.. .sb..bs. .bb..bb. .bb..bb. bbb..bbb')
    watch=patch(get('hero_idle',3),6,'osbbbsb. osbbsab. .sbbbbb. ..sbbbs.')
    sheet('hero_wait',[rest,hip,mirror(profile),get('hero_idle',2),profile,watch,patch(watch,2,'.oobbbo. .ooaaoo.'),rest])
    sheet('hero_caught',[patch(rest,3,'booaaoob boobboob sosbbsbs .sbsbbs.'),
        low('...oooo. ..ooaaoo ..oobabo .oooaaoo booobbos .bssbbb. ..bsbbbs ...bab.b ..sbbb.. .sb..sb. .bb..bb. bb...bb. .....bbb'),
        low('.....ooo ....ooao ....obbo ..osbbao .sbabboo sb..sbbb bb..bb.b'),
        low('......o. .....oo. .o..ooo.')])
    sheet('hero_win',[profile,hip,patch(hip,2,'.oobabob .ooaaobb ooobbosb .osbbss. osbsbbb.'),patch(rest,2,'.oobbbo. .ooaaobb ooobbosb .osbbss. osbsbbb.')])

if group in ('all','doors'):
    door=get('door')
    turned=patch(door,5,'baaaaaab baaaabab babbbbab baaaabab baaaaaab')
    def split(t,n):
        return [r[n:4]+'.'*(2*n)+r[4:8-n] for r in t]
    sheet('door_open',[turned,split(turned,1),split(turned,2),split(turned,3)])
    for k in ('gate_a','gate_b'):
        closed,opened=get(k),get(k,1)
        mid=[]
        for n in (1,2):
            rows=split(closed,n)
            mid.append([o[0]+r[1:7]+o[7] for r,o in zip(rows,opened)])
        sheet(k+'_move',mid)
    for name in ('cable','wall_cable'):
        frames=[]
        for shape in range(TILES[name][0]):
            original=get(name,shape)
            for phase in (0,1):
                t=original.copy()
                for y,r in enumerate(t):
                    for x,c in enumerate(r):
                        if c=='.':continue
                        pulse=((x if y in (7,8) else y//2)%4)==(2*phase+1)
                        if pulse:put(t,x,y,'a')
                        elif name=='wall_cable':put(t,x,y,'s')
                frames.append(t)
        sheet(name+'_on',frames)

if group in ('all','effects'):
    key=get('key')
    key=[r.replace('s','a') for r in key]
    frames=[key]
    for x,y in [(1,11),(3,7),(5,5),(6,2)]:
        t=key.copy()
        for u,v in [(x,y),(x,y-1),(x,y+1),(x-1,y),(x+1,y)]:
            if t[v][u] in 'ab' or (u==x and v==y):put(t,u,v,'s')
        frames.append(t)
    sheet('key_shine',frames+[key])
    box=get('crate')
    crates=[box.copy() for i in range(4)]
    for i in (1,2,3):put(crates[i],5,3,'sas'[i-1])
    put(crates[2],6,3,'s')
    put(crates[3],4,3,'s')
    sheet('crate_shine',crates)
    beams=[]
    pads=[]
    for i in range(4):
        t=['........']*16
        for x,y in enumerate([8,3,14,6,11,1,5,12]):
            for h in (0,8):
                py=(y+h-4*i+(x%3 if h else 0))%16
                put(t,x,py,'g' if h else 's')
                put(t,x,(py+1)%16,'g')
                if x%2:put(t,x,(py+2)%16,'g')
        assert sum(r.count('.') for r in t)>=64
        beams.append(t)
        t='ffggggff fggffggf ggffffgg gssssssg gfsfsfsg gfsfsfsg sffffffs gggggggg sfffffsf fssfssfs ffffffff fsfsfsfs ffffffff fggggffs ssssssss gggggggg'.split()
        x,y=[(1,1),(6,1),(7,12),(0,12)][i]
        put(t,x,y,'s')
        put(t,x,y+1,'g')
        put(t,[1,3,4,2][i],6,'gg')
        put(t,[1,4,5,3][i],[9,9,11,11][i],'g')
        put(t,[2,5,3,1][i],[11,11,9,9][i],'g')
        pads.append(t)
    sheet('beam',beams)
    sheet('hole',pads)

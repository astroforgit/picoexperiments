"""Hand-pixelled room studies. Run with python3 examples/studies.py."""
from pathlib import Path
from PIL import Image
import json,subprocess,sys
out=Path(__file__).resolve().parent
src=out.parent
colors=json.loads((src/'colours.json').read_text())
palettes={'01-a':'90,0C,06,28','01-b':'04,FC,F6,9A','05':'02,FC,26,28','09':'90,8E,78,3A'}
# . black, d recessed face, m mid, l light, a accent.
def rows(s):
    v=s.split()
    assert all(len(r)==8 for r in v),[r for r in v if len(r)!=8]
    return v
def wall(n,k):
    up,left,right,down=[bool(n&b) for b in (1,2,4,8)]
    if k=='01-a':
        t=rows("""
        mmmmmmmm lllllmmm mmmmmmmd
        mldmmmdd mmmmmmmd mmmmmmmd
        mmmmdmmd mmmmmmmd dddddddd .mmmmmm.
        d.d..d.d dmd..dmd d.d..d.d d.d..d.d ..d..d.. ........""")
        if down:
            t=rows("""mmmmmmmd lllllmmd mmmmmmmd mmdddmmd md...dmd mdm.mdmd
            mdl.mdmd mdm.mdmd mdm.mdmd mdm.mdmd mdm.mdmd md...dmd
            mmdddmmd mmmmmmmd dmmmmmdd ........""")
    elif k=='01-b':
        t=rows("""mmmmmmmd mllmmmmd mmmmmdmd dddddddd .dmmmmd. dmmddmmd mm....mm ml.m.m.d
        md.m.m.d md.m.m.d md.m.m.d md.m.m.d md.d.d.d md.d.d.d dmmmmmmd ........""")
        if down:t=rows("""mmmdmmmd mmmdmmmd dddddddd mmmmmmdm lmmmmmdm mmmmmmdm mmmmdmdm dddddddd
        mmdmmmmm mmdmlmmm mmdmmmmm dddddddd mmmmmmdm mlmmmmdm mmmmmmdm dddddddd""")
    elif k=='09':
        t=rows("""mmmmmmmd mlllllmd md..mldd md.mlmmd mdmlm.dd mmlm..md mlm..mmd mm..mmdd
        md.mmdmd mdmm..md mmmmmmmd dddddddd .mmmmmd. .ddmddd. ........ ........""")
        if down:t=t[:10]+rows('mdm..mld md..mlmd md.mlmdd mdmlm..d mmmmmmm d dddddddd'.replace('mmmmmmm d','mmmmmmmd'))
    if k=='05':
        t=rows("""mmmmmmmd mllmmmmd mdmmmmdd dddmmddm d...dd.d d..dd..d ..dd..dd ddd...dm
        mmdddmm. .mlmm... ..md..md d..d..dd dm...dd. .d.m..d. ........ ........""")
        if down:t=rows("""mmdddmmd .dmmdd.m dmd...dm md...dmd d..dd.mm .ddd.mld mdd..md. lm.dmd.d
        .mmm..dd .dd..dd. dd...dmd m..ddd.m dddmm..d .mmdd.dd .d..dd.. ..ddd...""")
    if up and not down:t[0]='dddddddd'
    if k=='01-b':
        if down and (left or right):t[0]='mmmmmmmm'
        return t
    if down and (left or right) and k!='01-a':
        for j in range(2,7):
            if left:t[j]='mm'+t[j][2:]
            if right:t[j]=t[j][:-2]+'mm'
    if not left and k!='05':
        for i in range(14 if down else 9):t[i]='m'+t[i][1:]
        t[2]='l'+t[2][1:]
    if not right and k!='05':
        for i in range(16):t[i]=t[i][:7]+'.'
    
    return t
def base(n,k):
    if n==0:return ['........']*16
    if 48<=n<64:return wall(n,k)
    t=['dddddddd']*16
    if k=='01-b':
        t=['........']*16
        t[6]='.dd.....'
        t[7]='...d....'
        t[14]='.....dd.'
    elif k=='05':
        t=['........']*16
        t[5]='..dd....'
        t[6]='.d......'
        t[12]='......dd'
    elif k=='09':
        t[11]='dddd.ddd'
        t[12]='ddd.dddd'
    else:
        t[4]='dd..dddd'
        t[12]='dddddd.d'
    if n in (2,3,35,39,43):
        t[:5]=['........','........','........','..d...d.','d...dd..']
    if k=='09' and n in (36,37,38,40,41,42,32,33,34):
        t[9]='dd.ddddd'
        t[10]='d.dddddd'
    if n==17 and k!='01-a':t[5:15]=rows('..llll.. ..mmmm.. .d....d. .mmmmmm. .dddddd. ........ mmmmmmmm dddddddd ........ ........')
    if n in (65,66) and k=='05':t[8:12]=rows('dddadddd ddaddddd dddddddd dddddadd')
    if n in (65,66) and k=='09':t[9:12]=rows('....m... ...md... ..m.....')
    return t
objects={
'pudłoń':"""llllllla laaaaada laaaaada llllllla adaaaada aadaadaa aaadaaaa aadaadaa adaaaada aaaaaaaa ........""",
'beczuchna':"""..llll.. .laaaad. .a.dd.a. .aaaaaa. .daaaad. llllllaa daaadaad daaadaad daaadaad daaadaad llllllaa .daaaad. .daaaad. ..aaaa.. ........""",
'dzban':"""..llla.. ...aa... ..daa... .daaaaa. .laaaa.a .laaaa.a alaadaaa aaaaada. aaaadda. daaaada. .daaaa.. ..aaa... .daaaa.. ........""",
'gąsiorek':"""...la... ...ad... ...ld... ..alaa.. .alllaa. laaalaaa llaaaaaa aaaaaaad daaaadaa .daaaad. ..dddd.. ........""",
'regał':"""........ aaaaaaad alllaaad ad...dad adaa.dad adla.dad aaaaaaad ad..daad ad..dlad ad..daad ad..daad aaaaaaad ad....ad a.....ad ........ ........""",
'drzwi':"""...aa... .aaaaaa. aaadaada aaadaada llllllaa aaadaada aaadaada aaad..da aaad.laa aaad..da aaadaada llalaaaa aaadaada daadaadd daadaadd ........""",
'tchnionek':"""l......l .l....l. ..aaaa.. .allala. .a.a..a. .alaala. ..aaaa.. .llddll. alllllla al.ll.la a.aaaa.a ..a..a.. .ad..da. ........""",
'popielacz':""".a....a. .la..al. aaaaaaaa ala..ala .aaaaaa. .dlllld. aa.aa.aa ..a..a.. .a....a. ........""",
'worzysko':"""..a..a.. ..aaaa.. ...ll... ..aaaa.. .llaaaa. .laaaad. llaaaaad laaaaadd aaaaaddd .aaaadd. ........""",
'skrzynia':"""..llll.. .laaaaa. laaaaaaa aaadaaaa aaaaaaaa dddllldd aaal.laa aaalaaad aadadaad adaadaad aaaaaaad ad....ad ........""",
'kolce':"""...l.... ...l..l. l..l..l. l..m..m. m..m..m. mmmmmmmm ........""",
'krata':"""mmmmmmmm llllmlmm .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m .m.m.m.m mmmmmmmm dddddddd ........""",
'biesiątko':"""a......a aa....aa .aaaaaa. .al..la. .aaaaaa. ..l..l.. a.aaaa.a aaaalaaa ..alla.. .aa..aa. .a....a. aa....aa ........""",
'ogarkuś':"""....a... ...aa... ...la... ..alla.. ...aa... ...ll... ...ll... ...la... ...la... ..laaa.. .aaaaaa. ........""",
'skrzynioł':"""..aaaa.. .allaaa. aaaaaaaa aa.la.la .d...d.. .l.l.l.. ........ .l..l.l. aaaaaaaa aaadaada aaaaaaaa .a....a. ........""",
'gnatołek':"""..llll.. .llllll. .l..l.l. .llldll. ..l.ll.. ...ll... .llllll. l..ll..l l.llll.l ...ll... ..llll.. .l....l. .l....l. ll....ll ........"""
}
def make(k):
    r=json.loads((src/'rooms'/(k[:2]+'.json')).read_text())
    pal={i:tuple(colors[j]) for i,j in zip('.dlma',['00']+palettes[k].split(','))}
    obj={(o['x'],o['y']):o['name'] for o in r['things']}
    im=Image.new('RGB',(160,176))
    for y,row in enumerate(r['tiles']):
        for x,n in enumerate(row):
            t=base(n,k)
            name=obj.get((x,y))
            if name in objects and not (k=='01-a' and name=='popielacz'):
                s=rows(objects[name])
                s=['........']*(16-len(s))+s
                for j in range(16):
                    edge=[u for u,c in enumerate(s[j]) if c!='.']
                    if edge:
                        a,b=max(0,min(edge)-1),min(8,max(edge)+2)
                        t[j]=t[j][:a]+s[j][a:b]+t[j][b:]
                t[-1]='........'
            assert len(t)==16
            for j,line in enumerate(t):
                for i,c in enumerate(line):im.putpixel((x*8+i,y*16+j),pal[c])
    im.save(out/(k+'.png'))
    subprocess.run([sys.executable,str(src/'check.py'),k[:2],str(out/(k+'.png')),'--colours',palettes[k]],check=True)
for k in palettes:make(k)

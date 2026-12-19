"""Generate a PAL preview from the running game. Menu palette and font are approximated."""
exec(open('drive.py').read().split('run(15)\npress')[0])
lab=L
import numpy as np
from PIL import Image
glyphs=dict(zip('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-:!%',('3c666e7666663c 1838181818187e 3c660c1830607e 7e0c180c06663c 0c1c3c6c7e0c0c 7e607c0606663c 1c30607c66663c 7e060c18303030 3c66663c66663c 3c66663e060c38 183c66667e6666 7c66667c66667c 3c66606060663c 786c6666666c78 7e60607c60607e 7e60607c606060 3c66606e66663c 6666667e666666 7e18181818187e 0606060606663c 666c7870786c66 6060606060607e 63777f6b636363 66767e7e6e6666 3c66666666663c 7c66667c606060 3c6666666e6c36 7c66667c786c66 3c66603c06663c 7e181818181818 6666666666663c 66666666663c18 6363636b7f7763 66663c183c6666 6666663c181818 7e060c1830607e 0000007e000000 00181800181800 18181818180018 62660c18306646').split()))
font=np.zeros((128,8),dtype='u1')
for ch,hx in glyphs.items():font[ord(ch)-32,1:]=list(bytes.fromhex(hx))
def textline(name):
    return np.unpackbits(font[np.frombuffer(r[lab[name]:lab[name]+40],dtype='u1')].T,axis=1)
def word(name):return int.from_bytes(r[lab[name]:lab[name]+2],'little')
def bitmap(a,h,mode):
    b=np.frombuffer(r[a:a+h*40],dtype='u1').reshape(h,40,1)
    return (((b>>np.array([6,4,2,0]))&3).reshape(h,160).repeat(2,axis=1)+mode).astype('u1')
terrain=['d87527','be4830','429637','3762b9']
def capture():
    data=np.vstack([textline('TITLE'),bitmap(word('SKYADR'),36,2),bitmap(word('ROADADR'),42,6).repeat(2,axis=0),bitmap(0x5b80,26,10),bitmap(0x6b80,26,10),textline('STATUS')])
    img=Image.fromarray(data,'P')
    # Resolve palette changes from the running game's staged GTIA colours.
    pal={0:'000000',2:'14111c',0x0e:'eeeeee',0x9c:'82dcff',0x3a:'ff9b67',
        0x46:'bf5469',0x84:'343378',0x58:'d58cb8',0x1e:'ffedbd',0x2c:'ffd18e',
        0x26:'c15a1f',0x24:'90320c',0x22:'651f05',0x72:'211843',
        0x34:'b53e27',0x32:'822712',0xc6:'429637',0xc4:'237036',0xc2:'12491c',
        0x86:'476dc7',0x1a:'e69d43',0x18:'c4822b',0x16:'916224',0x38:'de7346',
        0x36:'c15735',0x9a:'61b8ed',0x98:'308cd7',0x96:'216ab3',
        0xac:'6bdab4',0x64:'5529d0'}
    ink=[0,14]+[r[lab[key]+i] for i in range(3) for key in ('BG','PF0','PF1','PF2')]
    img.putpalette(bytes.fromhex(''.join(pal[c] for c in ink)))
    return img.resize((640,376),Image.NEAREST)
for ch,t in zip('/$+.',('02060c18306040','103c5038147810','0018187e181800','00000000001818')):
    font[ord(ch)-32,1:]=list(bytes.fromhex(t))
def menupic():
    b=lab['SCREEN']
    text=np.frombuffer(r[b:b+720],dtype='u1').reshape(18,40)
    pixels=np.unpackbits(font[text&127].transpose(0,2,1).reshape(144,40),axis=1)
    pixels^=(text>>7).repeat(8,axis=0).repeat(8,axis=1)
    data=np.vstack([bitmap(b+1024,25,2).repeat(2,axis=0),pixels])
    im=Image.fromarray(data,'P')
    c=v('card')
    ink=terrain[c-4] if 4<=c<8 else 'de553c'
    im.putpalette(bytes.fromhex('012d80 b5f6ff 040612 80e2fc eeeeee '+ink))
    return im.resize((640,388),Image.NEAREST).convert('RGB')
pics=[]
times=[]
def append(im,ms):
    pics.append(im);times.append(ms)
def menu(keys,delay=900):
    press(keys)
    append(menupic(),delay)
run(12)
menu('')
panels=[]
for key in ['','r','r','r','r','d','d','r','r','r','r']:
    press(key)
    panels.append(menupic().crop((0,0,640,100)))
press('uu')
menu('d',600)
menu('d',700)
menu('df')
menu('fdf',1100)
menu('uufdffddddddf',1100)
press('uuuuuu')
panels.extend([pics[3].crop((0,0,640,100)),pics[4].crop((0,0,640,100)),pics[5].crop((0,0,640,100))])
sheet=Image.new('RGB',(640,12*106))
for j,i in enumerate([0,1,2,3,5,11,12,13,6,7,8,9]):
    sheet.paste(panels[i],(0,j*106))
sheet.save(base/'build/cards.png')
press('ufddf')
for i in range(118):
    target=60 if i<62 else 195
    x=v('truckx')
    run(2,7 if x<target-3 else 11 if x>target+3 else 15,1)
    if i>=6:
        im=capture().convert('RGB') if xl else a.screenshot(None,2).convert('RGB')
        bg=Image.new('RGB',(640,388))
        bg.paste(im,(0,(388-im.height)//2))
        append(bg,40)
menu('d',1300)
pics[5].save(base/'build/shop.png')
pics[88].save(base/'build/race.png')
pics[0].save(base/'build/preview.gif',save_all=True,append_images=pics[1:],duration=times,loop=0,optimize=False)

# Separate visual test of the two checkpoint actions. Seed only distance.
press('uuf')
run(6)
r[L['DIST']:L['DIST']+3]=(32760).to_bytes(3,'little')
poke('speed',44)
run(12,fire=1)
run(8)
assert v('pitwindow')
capture().save(base/'build/fill.png')
press('d')
check(4,9)
menupic().save(base/'build/pit.png')
press('f')
run(8,fire=1)
capture().save(base/'build/ready.png')

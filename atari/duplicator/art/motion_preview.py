from pathlib import Path
from PIL import Image,ImageSequence
from spec import TILES
art=Path(__file__).parent
def cell(k,i):
    x=8*(i%TILES[k][0])
    return images[k].crop((x,0,x+8,16))
images={n:Image.open(art/'tiles'/(n+'.png')).convert('RGBA') for n in TILES}
frames=[]
for i in range(48):
    im=Image.new('RGBA',(80,94),(0,0,0,255))
    for j,key in enumerate(('hero_side','hero_push_side','hero_wait','hero_caught','hero_win',
         'enemy_idle','enemy_run_up','enemy_run_side','enemy_run_down','enemy_bite',
         'key_shine','crate_shine','hole','beam','door_open',
         'gate_a_move','gate_b_move','cable_on','wall_cable_on','hero_down')):
        f=i
        t=cell('floor',0)
        if key.endswith('_move'):
            f=[0,0,1,2,3,3,2,1][i%8]
            if f in (0,3):key=key[:-5];f=int(f==3)
            else:f-=1
        elif key.endswith('cable_on'):
            if key.startswith('wall'):t=cell('wall',0)
            f=(i//6*2+i%2)%TILES[key][0]
        elif key in ('hero_wait','enemy_idle','crate_shine'):f=i//2
        elif key=='door_open':f=[0,0,1,2,3,3,2,1][i%8]
        elif key=='beam':t.alpha_composite(cell('hero_down',0))
        elif key in ('hero_caught','hero_win','enemy_bite'):f=max(0,i%8-4)
        t.alpha_composite(cell(key,f))
        im.alpha_composite(t,(4+16*(j%5),2+20*(j//5)))
    frame=im.convert('RGB').resize((640,376),0)
    frame.paste(Image.open(art/'panel.png').resize((640,48),0),(0,328))
    frames.append(frame)
out=art/'animations.gif'
frames[0].save(out,save_all=True,append_images=frames[1:],duration=140,loop=0,disposal=1)
with Image.open(out) as im:
    assert im.n_frames==48
    for j,f in enumerate(ImageSequence.Iterator(im)):
        assert f.convert('RGB').tobytes()==frames[j].tobytes()

"""Export GrafX2 sheets or build a separate cinematic with returned sheets."""
from pathlib import Path
import argparse, io, zipfile
from PIL import Image,ImageDraw,ImageFont
import cinematic as c

def sheet(frames):
    w,h=frames[0].size
    result=Image.new('1',(w*len(frames),h))
    for i,f in enumerate(frames):result.paste(f,(w*i,0))
    return result

def sources():
    art={'fighter':sheet(c.ship),'kraken':sheet(c.alien),'title':c.title}
    for i,(pts,_,_) in enumerate(c.galaxies,1):
        bitmap=Image.new('1',(128,80))
        ImageDraw.Draw(bitmap).point([(x+64,y+40) for x,y in pts],1)
        art[f'galaxy-{i}']=bitmap
    return art

def encode(im):
    indexed=Image.new('P',im.size)
    indexed.putpalette([0,0,0,255,255,255]+[0]*762)
    indexed.putdata([int(bool(p)) for p in im.getdata()])
    data=io.BytesIO()
    indexed.save(data,'PNG',bits=8)
    return data.getvalue()

def load(folder):
    # Accept a partial return, validating visible colors regardless of palette order.
    expected=sources()
    for name,original in expected.items():
        path=folder/(name+'.png')
        if not path.exists():continue
        with Image.open(path) as src:
            if src.size!=original.size:raise ValueError(f'{path} needs {original.size}')
            rgba=src.convert('RGBA')
            if not set(rgba.getdata())<={(0,0,0,255),(255,255,255,255)}:
                raise ValueError(f'{path} requires opaque black and white only')
            im=rgba.convert('1',dither=Image.Dither.NONE)
        if im.tobytes()==original.tobytes():continue
        if name in ('fighter','kraken'):
            w=im.width//4
            frames=[im.crop((j*w,0,(j+1)*w,im.height)) for j in range(4)]
            if name=='fighter':c.ship=frames
            else:c.alien=frames
        elif name=='title':c.title=im
        else:
            i=int(name[-1])-1
            _,x,y=c.galaxies[i]
            pts=[(u-64,v-40) for v in range(80) for u in range(128) if im.getpixel((u,v))]
            c.galaxies[i]=(pts,x,y)
        print('Using edited',name)
    if not any((folder/(n+'.png')).exists() for n in expected):
        raise ValueError('Select the EDIT folder containing the returned PNG sheets.')

def board(art):
    result=Image.new('RGB',(1120,800),'#111820')
    draw=ImageDraw.Draw(result)
    def label(x,y,s,size=18,color='#8ce1d7'):
        draw.text((x,y),s,font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf',size),fill=color)
    label(32,18,'INTO THE DARK   /   INTRO SPRITES',29,'white')
    label(32,76,'01   TWIN-ENGINE FIGHTER    /    104 x 52 px per frame')
    label(32,240,'02   VOID KRAKEN            /    104 x 96 px per frame')
    for j in range(4):
        x=54+268*j
        for key,w,h,top,scale in [('fighter',104,52,112,2),('kraken',104,96,276,2)]:
            result.paste(art[key].crop((j*w,0,(j+1)*w,h)).resize((w*scale,h*scale),0),(x,top))
    label(32,510,'03   TITLE    /    196 x 77 px')
    result.paste(art['title'].resize((588,231),0),(32,548))
    label(656,510,'04   IN FLIGHT')
    result.paste(c.frame(82).resize((432,216),0),(656,548))
    return result

NOTES="""INTO THE DARK  /  GrafX2 artwork handoff

Open the PNGs in EDIT. Zoom in to draw. Save at original size, with the
same filenames, as opaque PNG. Use only black (#000000, index 0) and
white (#FFFFFF, index 1). No grey, transparency, smoothing or extra borders.

fighter.png   416 x 52    Four 104 x 52 cells starting at x = 0, 104, 208, 312.
kraken.png    416 x 96    Four 104 x 96 cells starting at x = 0, 104, 208, 312.
title.png     196 x 77    One wordmark, already separated from the menu.
galaxy-1.png through galaxy-3.png    128 x 80 each. Center at (64, 40).

Set the grid to the cell size. Frames run left to right with no gaps.
Keep the ship facing right and the alien facing left. Keep their centers
steady. Shots, engine trails and explosion are added by the animation.
The fighter cycles every four ticks. The alien holds each pose for three
ticks. The first alien pose is also used during the explosion.
The intro scales these sprites during playback. Black is empty around
the silhouettes. A dark outline is added automatically.

Return only the edited PNGs in EDIT. Changing one sheet is enough.
REFERENCE has individual poses and all 202 rendered frames (320 x 160).
The enlarged preview is for viewing only. Do not edit the reference files.
"""
def export(path):
    art=sources()
    preview=board(art)
    preview.save(path.with_suffix('.png'))
    with zipfile.ZipFile(path,'w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('READ-ME.txt',NOTES)
        z.write(path.with_suffix('.png'),'PREVIEW.png')
        for name,im in art.items():z.writestr('EDIT/'+name+'.png',encode(im))
        for name,poses in [('fighter',c.ship),('kraken',c.alien)]:
            for i,im in enumerate(poses,1):
                z.writestr(f'REFERENCE/poses/{name}-{i}.png',encode(im))
        for t in range(c.N):
            z.writestr(f'REFERENCE/frames/{t:03}.png',encode(c.frame(t)))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('output',type=Path,help='ZIP export, or new .xex or .mp4 with --art')
    p.add_argument('--art',type=Path,help='Folder of returned PNGs')
    args=p.parse_args()
    if args.art:
        load(args.art)
        if args.output.suffix=='.xex':args.output.write_bytes(c.build())
        elif args.output.suffix=='.mp4':
            from cinematic_preview import export as render
            render(args.output)
        else:p.error('Specify .xex or .mp4 for edited artwork')
    elif args.output.suffix=='.zip':export(args.output)
    else:p.error('Specify a .zip export or use --art')

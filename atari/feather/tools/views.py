"""Compile immutable viewport artwork into FX blitter lists at build time."""
from pathlib import Path
import struct
from PIL import Image

def compile_views(build, rooms, actors, world, pixels, stock_colors):
    sprites = [Image.frombytes('L',(8,8),bytes(pixels[i:i+64])) for i in range(0,len(pixels),64)]
    masks = [im.point(lambda c: 255 if c else 0) for im in sprites]
    blocks, lists, views, first = {}, [], [], []
    def offsets(size):
        if size<128: return [-((128-size)//16)*8]
        return sorted(set(range(0,size-127,32))|{size-128})
    crumble_tiles, exceptions = {}, []
    for ox,oy,w,h,_,_,_,start,count in rooms:
        base=Image.new('L',(128+w*8,128+h*8))
        for y in range(h):
            for x in range(w):
                t=world[(oy+y)*128+ox+x]
                if t: base.paste(sprites[125 if t==126 else t],(64+8*x,64+8*y))
        phases=[]
        overlays=[]
        for phase in range(2):
            overlay=Image.new('L',base.size)
            for kind,x,y,motion,*_ in actors[start:start+count]:
                x+=64;y+=64
                if kind==4:
                    overlay.paste(sprites[17],(x,y),masks[17])
                if kind<=2 and not motion:
                    if kind==1:
                        t=20+phase
                        overlay.paste(sprites[t],(x-4,y-4),masks[t])
                    else:
                        t=22+phase
                        for j,s in enumerate([t,164+3*phase,165+3*phase,166+3*phase]):
                            overlay.paste(sprites[s],(x-8+(j&1)*8,y-8+(j>>1)*8),masks[s])
            im=base.copy()
            im.paste(overlay,mask=overlay.point(lambda c: 255 if c else 0))
            phases.append(im)
            overlays.append(overlay)
        for y in range(h):
            for x in range(w):
                if world[(oy+y)*128+ox+x] not in (125,126): continue
                ids=[]
                for overlay in overlays:
                    left,top=64+8*x,64+8*y
                    art=overlay.crop((left,top,left+8,top+8))
                    if not art.getbbox():
                        ids.append(126)
                        continue
                    tile=sprites[126].copy()
                    tile.paste(art,mask=art.point(lambda c: 255 if c else 0))
                    colors=[stock_colors[c%16] for c in tile.tobytes()]
                    packed=bytes(sum(colors[k+j]<<(6-2*j) for j in range(4)) for k in range(0,64,4))
                    ids.append(crumble_tiles.setdefault(packed,len(pixels)//64+len(crumble_tiles)))
                if ids!=[126,126]: exceptions.append((len(first),x,y,*ids))
        first.append(len(views))
        for cy in offsets(h*8):
            for cx in offsets(w*8):
                views.append((cx,cy))
                commands=[("clear",)]
                previous={}
                for phase,im in enumerate(phases):
                    if phase:commands.append(('copy',))
                    for y in range(0,128,8):
                        for x in range(0,128,16):
                            data=im.crop((64+cx+x,64+cy+y, 64+cx+x+16,64+cy+y+8)).tobytes()
                            index=blocks.setdefault(data,len(blocks))
                            if phase and previous[x,y]==index:continue
                            previous[x,y]=index
                            if not phase and not any(data):continue
                            commands.append((index,phase*16384+128*y+x))
                lists.append(commands)
    # Stock patches include any fixed blade artwork covering the platform.
    assert (len(pixels)//64+len(crumble_tiles))*16<=0xbbc0-0xb100
    (build/'crumble-stock.bin').write_bytes(b''.join(crumble_tiles))
    (build/'crumble-stock.inc').write_text(''.join(
        name+': .byte '+','.join(str(row[i]) for row in exceptions)+'\n'
        for i,name in enumerate(('patch_stage','patch_x','patch_y','patch_a','patch_b'))))
    # First 256 KB holds framebuffers, sprites, the live command and two caches.
    # Room strips and linked blit commands occupy the remaining 256 KB.
    atlas=b''.join(blocks)
    vram=bytearray(atlas)
    def command(src,dst,ss,ds,width,height):
        return struct.pack('<HBHBHBHBHBBBBBBB',src&65535,src>>16,ss,1,dst&65535,dst>>16,ds,1,width-1,height-1,255,0,0,0,0,8)
    addresses=[]
    for cmds in lists:
        addresses.append(0x40000+len(vram))
        for entry in cmds:
            if entry==("clear",):
                data=bytearray(command(0,0x30000,128,128,128,128));data[15]=0;vram.extend(data)
            elif len(entry)==1:vram.extend(command(0x30000,0x34000,128,128,128,128))
            else:
                index,dest=entry
                vram.extend(command(0x40000+128*index,0x30000+dest,16,128,16,8))
        vram[-1]=0
    assert len(vram)<=0x40000,(len(atlas),len(vram))
    (build/'views.bin').write_bytes(vram)
    def array(name,typ,items):
        return 'static const '+typ+' '+name+'[]={'+','.join(map(str,items))+'};\n'
    (build/'views.h').write_text(array('view_first','u8',first)+array('view_x','int',[x for x,y in views])+array('view_y','int',[y for x,y in views]))
    (build/'view-address.inc').write_text(''.join(name+': .byte '+','.join(str(a>>shift&255) for a in addresses)+'\n' for name,shift in [('list_lo',0),('list_mid',8),('list_hi',16)]))
    print(len(views),'VBXE views,',len(atlas),'strip bytes,',len(vram)-len(atlas),'command bytes')

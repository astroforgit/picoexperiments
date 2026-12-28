"""Small pixel displacements confined to the painted silhouettes at game resolution."""
import numpy as np
from PIL import Image,ImageDraw

def scene_frames(base, jail):
    base=np.array(base)
    def mask(points):
        alpha=Image.new('1',(160,96))
        ImageDraw.Draw(alpha).polygon(points,1)
        return np.asarray(alpha)
    cat=mask([(73,52),(74,47),(79,42),(85,40),(88,41),(94,42),(97,40),(97,45),(98,51),(95,54),(82,57),(75,56)])
    ear=mask([(93,43),(97,40),(96,45)])
    shirt=mask([(72,58),(82,55),(95,52),(104,54),(97,60),(88,68),(77,62)])
    cup=mask([(99,33),(103,30),(106,31),(117,34),(116,42),(115,48),(108,48),(104,45),(99,45)])
    mouse=mask([(130,68),(134,66),(136,64),(140,68),(140,72),(137,74),(137,77),(133,77),(132,72)])
    yy,xx=np.indices((96,160))
    def move(region,dy,dx=0):
        # Exposed outline pixels continue the local background on each scanline.
        y,x=np.where(region)
        by,bx=y.copy(),x.copy()
        if dy or dx:
            for _ in range(max(abs(dy),abs(dx))):
                inside=region[by,bx]
                by[inside]+=np.sign(dy);bx[inside]+=np.sign(dx)
            out[y,x]=base[by,bx]
        out[y-dy,x-dx]=base[y,x]
    for i,rise in enumerate([0,1,2,2,1,0]):
        out=base.copy()
        if jail:
            move(cup,[0,1,2,1,0,-1][i])
            move(mouse,[0,0,1,2,1,0][i],int(i in (1,2)))
        else:
            # Anchor lower shirt edge to the blanket; translate the entire curled cat.
            rise=min(1,rise)
            height=np.clip((65-yy)/9,0,1)
            dy=np.rint(height*rise).astype(int)
            y,x=np.where(shirt)
            out[y,x]=base[y+dy[y,x],x]
            move(cat,rise)
            if i in (3,5):
                shifted=np.roll(ear,-rise,axis=0)
                y,x=np.where(shifted)
                out[y,x]=base[y+rise-1,x+1]
                out[y,x-1]=base[y+rise,x]
            if i in (2,3):
                # Hold the leading edge and the tail shadow. Move only the inner fur.
                out[45:50,97:104]=base[45:50,97:104]
                out[55:58,73:84]=base[55:58,73:84]
                out[46:51,85:89]=out[46:51,86:90].copy()
                out[44:49,80:84]=out[45:50,80:84].copy()
        yield Image.fromarray(out).convert('RGBA')

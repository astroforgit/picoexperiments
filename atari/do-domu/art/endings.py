"""Small pixel displacements confined to the painted silhouettes at game resolution."""
import numpy as np
from PIL import Image,ImageDraw

def scene_frames(base, jail):
    base=np.array(base)
    def mask(points):
        alpha=Image.new('1',(160,96))
        ImageDraw.Draw(alpha).polygon(points,1)
        return np.asarray(alpha)
    cat=mask([(56,52),(56,45),(59,39),(65,35),(72,34),(73,30),(77,33),(82,32),(86,28),(88,35),(90,40),(89,43),(91,45),(86,47),(77,49),(67,56),(59,56)])
    shirt=mask([(64,56),(78,45),(94,45),(101,50),(105,55),(101,61),(98,73),(96,74),(84,64),(76,59)])
    ear=mask([(81,33),(86,28),(87,35),(83,34)])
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
            height=np.minimum(1,np.maximum(0,(57+np.maximum(0,xx-75)*.7-yy)/12))
            dy=np.rint(height*rise).astype(int)
            y,x=np.where(shirt)
            out[y,x]=base[y+dy[y,x],x]
            move(cat,rise)
            if i in (3,5):
                shifted=np.roll(ear,-rise,axis=0)
                y,x=np.where(shifted)
                out[y,x]=base[y+rise-1,x+1]
                out[y,x-1]=base[y+rise,x]
        yield Image.fromarray(out).convert('RGBA')

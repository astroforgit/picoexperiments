"""Street texture atlas conversion. Coordinates are relative to the 24px cells."""
from PIL import Image,ImageFilter,ImageOps
import numpy as np
# 3x5 neon type, aligned to physical pixels even on the tiny kiosk.
TYPE={'A':'25755','B':'65656','I':'72227','K':'55655','M':'57755','N':'57775','O':'75557','P':'75744','R':'75655','S':'74717','T':'72222'}
def lettering(a,text,x,y,ink,bg):
 a.paste(bg,(x-1,y-1,x+len(text)*4,y+6))
 for c in text:
  for row,bits in enumerate(TYPE[c]):
   for col in range(3):
    if int(bits)&(4>>col):a.putpixel((x+col,y+row),ink)
  x+=4

def street():
    atlas=Image.open('source/tiles.png').convert('L')
    facades=Image.open('source/facades.png').convert('RGB')
    for d in range(4):
        # Remove the light baked into the illustrated paving before VBXE's lighting pass.
        w=atlas.width//4
        tile=atlas.crop((20,d*w+20,w-20,(d+1)*w-20)).resize((24,24))
        tex=np.array(tile,float)-np.asarray(tile.filter(ImageFilter.GaussianBlur(2)))
        pavement=[120,118,127,114][d]
        road=[70,72,69,60][d]
        frames=[]
        for i in range(8):
            lane=i>=2
            upper=i in (2,3,6)
            v=(road if lane else pavement)-(i%2)*[17,10][lane] if i<6 else road
            texture=tex if d in (0,1) else np.rot90(tex,d)
            m=v+texture.clip(-35,35)*[.19,.46,.12,.23][d]
            m[[0,-1],:]=m[:,[0,-1]]=v*.58
            if lane:
                m[:3]=np.array([134,106,38])[:,None]
                m[:3,::12]=54
                if i>=6:
                    for x in (2,9,16):m[4:,x:x+5]=175+texture[4:,x:x+5]*.18
                else:m[22:,6:18]=191
                if not upper:m=m[::-1]
            frames.append(Image.fromarray(m.astype('uint8')).convert('RGB'))
        # Two yard tiles, using the original grass, masonry and dock textures.
        r=[2,1,2,3][d]
        patch=atlas.crop((20,r*w+20,w-20,(r+1)*w-20)).resize((24,24))
        detail=np.array(patch,float)-np.asarray(patch.filter(ImageFilter.GaussianBlur(2)))
        tint=np.array([(89,126,82),(132,106,94),(64,100,69),(131,107,82)][d])
        for j in range(2):
            surf=tint+(detail[:,:,None]*[.55,.65,.65,.76][d])-j*15
            if d==0:surf[::6]+=5
            if d==1:
                surf=tint-j*15+np.clip(detail[:,:,None]*.16,-3,3)
                surf[::6]=tint-j*15-6
                for row in range(4):surf[6*row:6*row+6,5*(row%2)::11]=tint-j*15-6
            if d==3:
                surf=tint-j*15+np.clip(detail[:,:,None]*.14,-4,4)
                surf[::6]=tint-j*15-7
            surf[[0,-1],:]=surf[:,[0,-1]]=(tint-j*15)*.57
            frames.append(Image.fromarray(surf.clip(0,255).astype('uint8')))
        sheet=Image.new('RGB',(240,24))
        for i,f in enumerate(frames):sheet.paste(f,(24*i,0))
        sheet.save('ground%d.png'%(d+1))
        s=facades.height//4
        strip=facades.crop((8,d*s+5,facades.width-8,(d+1)*s-4)).resize((160,15))
        front=np.array(strip.convert('L'),float)
        hue=np.array([.56,.60,.84])
        rgb=front[:,:,None]*hue*.56+np.array([10,10,16])
        lit=front>176
        rgb[lit]=front[lit,None]*np.array([.82,.54,.25])
        edge=np.zeros((208,320,4),np.uint8)
        edge[:16,:,3]=255
        edge[:15,:,:3]=np.concatenate((rgb,rgb[:,::-1]),axis=1)
        edge[15,:,:3]=(61,64,78)
        for x in [0,304]:
            edge[:,x:x+16,3]=255
            wall=np.tile(tex[:12,:16],(16,1))
            edge[16:,x:x+16,:3]=np.clip(wall[:,:,None]*.17+[24,26,43],0,255)
            edge[16::12,x:x+16,:3]=[16,18,31]
            for j in (0,1):
                y=88+24*j
                band=np.asarray(frames[2+2*j])[:,4:20,:]*[.45,.49,.69]
                edge[y:y+24,x:x+16,:3]=band
        im=Image.fromarray(edge)
        lettering(im,['BAR','SAM','KINO','PORT'][d],[131,146,193,70][d],4,[(190,87,86),(86,170,152),(164,103,170),(85,148,183)][d]+(255,),(20,21,40,255))
        im.save('edge%d.png'%(d+1))
if __name__=='__main__':street()

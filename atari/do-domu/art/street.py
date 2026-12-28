"""Street texture atlas conversion. Coordinates are relative to the 24px cells."""
from PIL import Image,ImageFilter,ImageOps
import numpy as np
def street():
    atlas=Image.open('source/tiles.png').convert('L')
    facades=Image.open('source/streets.png').convert('RGB')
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
        sheet=Image.new('RGB',(192,24))
        for i,f in enumerate(frames):sheet.paste(f,(24*i,0))
        sheet.save('ground%d.png'%(d+1))
        s=facades.height//4
        # Crop out character, use the lower storeys only. Side walls have no windows.
        strip=facades.crop((int(facades.width*.405),d*s+s//3,facades.width-4,(d+1)*s-6)).resize((160,15))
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
        Image.fromarray(edge).save('edge%d.png'%(d+1))
if __name__=='__main__':street()

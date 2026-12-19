"""Small native four-colour silhouettes. Dots are transparent."""
from PIL import Image
rock = [
'......00000.....',
'....00333300....',
'...0333322220...',
'..033222211120..',
'.0322222111110..',
'.02221111111110.',
'021111111100110.',
'0111111100000000',
'.00000000000000.']
barricade = [
'..00........00..',
'..33........33..',
'0000000000000000',
'0330033300333000',
'0300333003330030',
'0000000000000000',
'..00........00..',
'.0000......0000.',
'000000....000000']
def hazard(rows,i):
    a=Image.frombytes('L',(16,9),bytes('0123.'.index(c) for r in rows for c in r))
    w,h=[(3,2),(5,3),(7,4),(10,6),(13,8),(16,9)][i]
    b=a.resize((w,h),Image.NEAREST)
    if i<3:
        for x in range(w):b.putpixel((x,h-1),0)
        b.putpixel((w//2,0),3)
    return b

def pool(i):
    w,h=[(4,1),(7,2),(10,3),(13,4),(17,5),(21,6)][i]
    b=Image.new('L',(w,h),4)
    for y in range(h):
        inset=round(w*.19*(2*y/max(1,h-1)-1)**2)
        for x in range(inset,w-inset):
            # White ripples over dark water read even on a sand palette.
            ink=0
            if y<h-1:
                ink=2 if y%2 else 0
                if (y==0 or (y==1 and x<w*.42) or
                    (y==2 and w*.42<x<w*.90) or (y==3 and w*.1<x<w*.35)
                    or (y==4 and w*.66<x<w*.84)): ink=3
            if h==1:ink=3
            b.putpixel((x,y),ink)
    return b

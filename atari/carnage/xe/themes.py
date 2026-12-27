"""Small industrial wall panels. Encoded by the same converter as the field."""
import numpy as np

def panels(original):
    out=[]
    for s in range(8):
        tile=[a.copy() for a in original]
        for k in (0,1,2):
            a=tile[k]
            if s==0:continue
            a[:]=0
            a[1,1:11]=a[10,1:11]=1
            a[1:11,1]=a[1:11,10]=1
            a[1,2:4]=3
            if s==1: # industrial ribs
                a[3:9:2,2:10]=1
                a[3:9:2,2+k]=3
            elif s==2: # hive
                for y in range(2,10):
                    left=2+abs(5-y)//2
                    a[y,left]=a[y,11-left]=1
                a[2,3:9]=a[9,3:9]=1
                a[5:7,5:7]=2 if not k else 1
            elif s==3: # conduits
                a[:,3]=a[:,8]=1
                a[2:10,5:7]=1
                a[2+k*2,4:8]=3
            elif s==4: # windowed tower
                a[2:10,2:10]=1
                a[3:10:2,3:9:2]=0
                a[3+k*2,5]=3
            elif s==5: # diagonals
                for i in range(2,10):
                    a[i,11-i]=a[i,10-i]=1
                    if i>5:a[i,15-i]=2
            elif s==6: # relay bank
                a[2:10,2:5]=1
                a[2:10,7:9]=1
                a[3:10:3,2:5]=0
                a[3+k*2,7:9]=3
            else: # reactor
                a[2:10,2:10]=1
                a[3:9,3:9]=0
                a[4:8,4:8]=1
                a[5:7,5:7]=2
                a[5:7,:]=1 if k==1 else a[5:7,:]
        out.append(tile)
    return out

"""Six status tiles in service order. ANTIC E pixels are twice as wide as tall."""
from PIL import Image,ImageDraw

def paint_dashboard(dash):
    panel=Image.frombytes('L',(160,52),bytes(dash))
    draw=ImageDraw.Draw(panel)
    # Pump and hose above the two-digit fuel readout.
    draw.rectangle((6,7,28,47),fill=0,outline=2)
    draw.rectangle((10,11,19,29),fill=3)
    draw.rectangle((11,13,18,19),fill=0)
    draw.rectangle((12,15,17,17),fill=1)
    draw.rectangle((9,29,20,31),fill=3)
    draw.line([(19,22),(21,22),(21,26),(22,28),(24,28),(25,26),(25,17),(22,11)],fill=1,width=2)
    draw.rectangle((23,15,25,19),fill=3)
    draw.rectangle((78,6,153,49),0)
    # A two-line stroke keeps horizontal and vertical strokes equally legible.
    for i in range(6):
        x,y=80+i%3*24,7+i//3*21
        draw.rectangle((x-1,y,x+22,y+19),outline=2)
        draw.rectangle((x+15,y+2,x+21,y+17),fill=2)
        icon=Image.new('L',(14,18))
        d=ImageDraw.Draw(icon)
        def rect(x0,y0,x1,y1,c=3):d.rectangle((x0,y0,x1,y1),fill=c)
        if i==0: # check engine
            rect(4,1,8,2);rect(6,3,6,4)
            rect(0,7,0,13);rect(1,9,2,10)
            d.polygon([(2,6),(4,6),(4,4),(9,4),(9,6),(11,6),(11,15),(6,15),(5,13),(2,13)],3)
            rect(11,9,12,11);rect(13,6,13,14)
            rect(4,8,8,9,1)
        elif i==1: # wheel
            d.ellipse((2,0,11,17),fill=3)
            d.ellipse((3,2,10,15),fill=0)
            d.ellipse((4,4,9,13),fill=1)
            rect(6,7,7,10,0)
        elif i==2: # coolant thermometer
            rect(5,0,7,10);rect(6,2,6,6,0)
            d.ellipse((4,7,8,12),fill=3)
            for t in (1,4,7):rect(9,t,10,t)
            for j in range(1,13):
                t=14+((j//2)%2)*2
                rect(j,t,j,t+1,1)
        elif i==3: # battery
            rect(2,2,4,4);rect(9,2,11,4)
            rect(0,5,13,15);rect(1,7,12,13,0)
            rect(2,10,5,11,1);rect(8,10,11,11);rect(9,8,9,13)
        elif i==4: # oil can and drop
            rect(3,1,7,2);rect(5,3,5,5)
            rect(0,5,2,10);rect(1,7,2,8,0)
            rect(3,5,7,13)
            d.polygon([(7,7),(11,3),(12,4),(8,12),(7,13)],3)
            rect(4,7,6,8,0)
            d.polygon([(12,9),(13,14),(13,16),(11,16),(11,14)],1)
        else: # gearbox
            for j in (2,6,10):
                rect(j,2,j,15);rect(j-1,1,j+1,4,1);rect(j-1,13,j+1,16,1)
            rect(2,8,10,9)
        panel.paste(icon,(x,y+1))
    return panel.tobytes()

def service_tiles(dash):
    # Square pixels on ANTIC D. Use the same symbols as the dash but
    # change the aspect ratio and use the menu's white and cyan inks.
    data=bytearray(160*25)
    for k in range(6):
        x0=80+k%3*24
        y0=8+k//3*21
        x=8+24*k
        for y in range(16):
            for i in range(18):
                c=dash[(y0+y*18//16)*160+x0+i*14//18]
                data[(y+2)*160+x+i+1]=(0,1,3,2)[c]
        for y in range(1,24):
            for xx in (x-2,x+21):data[y*160+xx]=1
    return data

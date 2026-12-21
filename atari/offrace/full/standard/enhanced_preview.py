"""Gameplay reel from seeded starts in the XE executable, PAL palette estimate."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
assert xe
run(15)
press('dddfddf')
images=[]
contact=[]
for course,model,section,x,mph,rank,lead,count in [
    (0,0,0,128,0,17,0,54),
    (1,1,18,170,56,10,1550,48),
    (0,2,4,158,58,1,0,48),
    (2,3,12,128,56,1,0,47),
    (3,1,20,128,52,1,0,48),
    (0,0,63,128,52,1,0,39)]:
    distance=section*4096+(2048 if section==63 else 0)
    for name,val in [('course',course),('truck',model),('oldframe',255),('oldcurve',255),('grade',255),('speed',mph),('truckx',x),('place',rank),('segment',section),('checkpoint',16*(section//16+1)),('passed',0),('hurt',0),('pitwindow',0),('splash',0),('mire',0),('flight',0),('slide',0),('fuel',47),('mins',0),('secs',round(section*1.25)%60)]:
        poke(name,val)
    r[L['DAMAGE']:L['DAMAGE']+6]=bytes(6)
    r[L['DIST']:L['DIST']+3]=distance.to_bytes(3,'little')
    r[L['LEAD']:L['LEAD']+2]=(lead*2).to_bytes(2,'little')
    for i in range(count):
        tx=v('truckx')
        target=x if section!=18 else 166+min(i,44-i)
        run(2,7 if tx<target-3 else 11 if tx>target+3 else 15,1)
        if v('state')!=1:break
        if i<2:continue
        im=capture().convert('RGB')
        images.append(im)
        if i==(32 if section in (4,12,20) else 19):contact.append(im.resize((320,188),Image.NEAREST))
    print(course,section,len(images),flush=True)
sheet=Image.new('RGB',(640,3*188))
for i,im in enumerate(contact):sheet.paste(im,(320*(i%2),188*(i//2)))
sheet.save(base/'build/xe-reel.png')
images[0].save(base/'build/xe-reel.gif',save_all=True,append_images=images[1:],loop=0,duration=40,optimize=False)

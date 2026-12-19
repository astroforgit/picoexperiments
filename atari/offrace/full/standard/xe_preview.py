"""Record a seeded approach on Baja using the real 6502 driving loop."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
assert xe
run(15)
press('ddrrdfddf')
poke('speed',55)
poke('truckx',155)
poke('place',1)
r[L['DIST']:L['DIST']+3]=(3*2048+1800).to_bytes(3,'little')
images=[]
peak=0
for n in range(57):
    x=v('truckx')
    run(2,7 if x<154 else 11 if x>160 else 15,1)
    if n<2:continue
    im=capture().convert('RGB')
    images.append(im)
    peak=max(peak,v('flight'))
    if v('flight')==6:im.save(base/'build/xe-jump.png')
assert peak>6,peak
images[0].save(base/'build/xe-jump.gif',save_all=True,append_images=images[1:],loop=0,duration=40)
print('Baja log jump',peak,len(images))

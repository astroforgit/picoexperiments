"""Native pixel patterns for the first quest, using the existing two palettes."""
from grid8 import base, strip
from PIL import Image
frames = [
'.6....6. .6d..d6. 66d66d66 d1a11a1d 6dd11dd6 d171171d .d1881d. .66..66.',
'6......6 66.66.66 .6d66d6. 61a11a16 d6d11d6d 61711716 .d1881d. 66...66.',
'.6....6. .6d..d6. d6d66d6d 61a11a16 d6d11d6d .171171. 6d1881d6 ..66.66.',
'........ 6.6776.6 d6d66d6d 661dd166 d1a11a1d 6dd11dd6 d171171d .66..66.'
]
strip(frames).save(base/'kurzolak.png')
path=base.parent/'items/source'
colors=dict(zip('012345678',['0d0809','241c22','322b2d','64595a','a39598','c1c7d5','e9dfde','5d6697','9ca8d8']))
rows=[
'.............33',
'............36.3',
'...........35',
'...........35',
'............4',
'...........04200',
'......000.0565540',
'.....05650056544300',
'...00565556544344550',
'..046554465554375440',
'..055446655445854330',
'...04356545855323440',
'..0455654485443547330',
'.0345543554334437740',
'..043435543874337330',
'..034355374473247230',
'...0434377443327330',
'..03233734423373320',
'....02343323327320',
'.....023223732220',
'....03.001223100.30',
'.........00000',
]
icon=Image.new('RGBA',(24,24))
for y,line in enumerate(rows):
 for x,k in enumerate(line):
  if k!='.':icon.putpixel((x,y),tuple(bytes.fromhex(colors[k]))+(255,))
icon.save(path/'paproch.png')

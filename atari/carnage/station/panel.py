"""Panel picture, letters, bars and weapon pictures for the status panel. Writes gen/panel.inc."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
import look
# Three by five letters. Rows two and four are doubled, which makes them seven lines high.
FONT={'A':'757 55','B':'656 56','C':'744 47','D':'655 56','E':'746 47','F':'746 44','G':'745 57','H':'557 55','I':'722 27','J':'111 57',
 'K':'556 55','L':'444 47','M':'577 55','N':'655 55','O':'755 57','P':'757 44','Q':'755 71','R':'756 55','S':'747 17','T':'722 22',
 'U':'555 57','V':'555 52','W':'557 75','X':'552 55','Y':'557 22','Z':'712 47','!':'222 02','-':'007 00',' ':'000 00',
 '0':'755 57','1':'262 27','2':'717 47','3':'717 17','4':'557 11','5':'747 17','6':'747 57','7':'711 11','8':'757 57','9':'757 17'}
GUNS=['''
.......................T
.TTTTTTTTTTTT..........T
WWWWWWWWWWWWWWWWWWWWWWWT
WAAWAAAAAAAAWAAAAAAAAA..
WAAWAAWAAWAAWW..........
.WAAW..WAW..............
.WWW....WWW.............''','''
......TTTTTTTT..........
.WWWWWTWTWTWTWWWWW......
WWAAAATWTWTWTAAAAWWWWTTT
WAAAAATWTWTWTAAAAAAAWTTT
WAAWWWTWTWTWTWWWWWWWWTTT
WAAW..TTTTTTTT..........
WWWW....WAAW............''','''
...WWWWWWW.............T
..WTTTTTTTW..........T.T
..WTTTTTTTWWWWWWWWWWTTT.
WWWTTTTTTTWAAAAAAAAWTWTT
WAAWWWWWWWAAWWWWWWWWTTT.
WAAW...WAAW..........T.T
WWWW...WWWW............T''']
def pack(a):
 a=np.asarray(a,np.uint8);return (a[:,::4]<<6)|(a[:,1::4]<<4)|(a[:,2::4]<<2)|a[:,3::4]
CODE=np.array([0,3,1,2])      # black, accent, metal, light: background, PF2, PF0, PF1
def cells():
 out=np.zeros((84,7),np.uint8)
 for c,rows in FONT.items():
  r=[int(v) for v in rows.replace(' ','')]
  for y,v in enumerate((r[0],r[1],r[1],r[2],r[3],r[3],r[4])):
   out[ord(c)-32,y]=sum(2<<(6-2*x) for x in range(3) if v>>(2-x)&1)
 # Bar cells: lit and empty.
 out[64]=[0b10101000]+[0b11111100]*5+[0b01010100]
 out[65]=[0]+[0b01010100]*5+[0]
 for g,text in enumerate(GUNS):
  a=np.array([['.TAW'.index(c) for c in row] for row in text.split()])
  out[66+6*g:72+6*g]=pack(CODE[a]).T
 return out
art=look.inks(Image.open(look.ART/'panel'/'panel.png'));assert art.shape==(26,160)
for y0,y1,spans in ((3,10,((28,32),(40,80),(84,120),(128,152))),(15,22,((28,32),(40,80),(84,116),(124,132),(136,152)))):
 for x0,x1 in spans:art[y0:y1,x0:x1]=0
def lines(b,f):
 b=list(map(int,b))
 for i in range(0,len(b),24):print(' dta '+','.join(map(str,b[i:i+24])),file=f)
with open(sys.argv[1],'w') as f:
 print('panelart',file=f);lines(pack(CODE[art]).ravel(),f)
 for y,row in enumerate(cells().T):print(f'glyph{y}',file=f);lines(row,f)

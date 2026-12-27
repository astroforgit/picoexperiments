"""Seven-pixel pictograms. T = metal, W = light, A = orange."""
import numpy as np
labels=['HEALTH','TRIPLE','DAMAGE','RAPID','PLASMA','FLAME','BOMB','SHIELD']
symbols=[
['..WWW..','..WWW..','WWWWWWW','WWWAWWW','WWWWWWW','..WWW..','..WWW..'],
['...W...','A.WWW.A','AA.W.AA','A.AWA.A','..AWA..','...W...','...A...'],
['...W...','..WWW..','.WWAWW.','WWAAAWW','..AAA..','..AAA..','..AAA..'],
['..W..W.','...W..W','W..W..W','.W..W..','W..W..W','...W..W','..W..W.'],
['....WWW','...WWA.','..WWA..','.WWWWWW','...AWW.','..AWW..','..WW...'],
['...A...','..AA...','..AAA.A','A.AAWAA','AAWWWAA','AAWWWAA','.AAAAA.'],
['.....AW','....A..','..WWW..','.WWAAA.','WWAAAAA','WAAAAAA','.AAAAA.'],
['..WWW..','WWWAWWW','WAAWAAW','WAAWAAW','.WAWAW.','..WWW..','...W...']]
def icon11(k,glint=False):
 a=np.zeros((11,11),np.uint8)
 a[0,2:9]=a[10,2:9]=a[2:9,0]=a[2:9,10]=1
 for x in [1,9]:
  for y in [1,9]:a[y,x]=1
 a[0,2:5]=3 if not glint else 1
 a[10,6:9]=1 if not glint else 3
 if glint:a[8:10,9]=3
 else:a[1:3,1]=3
 for y,row in enumerate(symbols[k]):
  assert len(row)==7
  for x,c in enumerate(row):a[y+2,x+2]='.TAW'.index(c)
 return a

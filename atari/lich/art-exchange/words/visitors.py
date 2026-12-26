from pathlib import Path
import json,re,sys
here=Path(__file__).resolve().parent
root=here.parents[1]
sys.path.insert(0,str(root/'tools'))
import lichdata as ld
width={k:w for k,_,w in ld.parse_font(ld.lua_source())}
out={'pl':{},'en':{}}
def page(lang,key,name,ask,thx):
 h=name+':'
 out[lang][key]=dict(name=name.replace('^',''),ask=[h]+ask.split('|'),thx=[h]+thx.split('|'))
page('pl','latacz','^łatacz ^dziur','^łatam portki, łatam fraki,|w brzuchu dziurę mam na flaki.|^daj mi strawy choć odrobinę,|nim przez dziurę się wywinę!','^brzuch załatany! ^masz, zuchu,|niedoguzik po mym brzuchu.|^gdy go przyszyć do kubraka,|sam odpada, bestia taka!')
page('pl','polszept','^półszept','^pół mam gęby, pół mam ucha,|pół mnie gada, pół mnie słucha.|^daj mi strawę, turę czasu,|nazwę rzecz bez ambarasu.','^już ma imię rzecz bez miana.|^pół je szepcę dziś od rana,|drugie pół, choć siedzę cicho,|wyszeptało za mnie licho.')
page('pl','bezczaszek','^bezczaszek','^łeb mi z karku wczoraj prysnął,|pod regałem ząb mi błysnął.|^daj mi rondel, nim się zmyję,|bo mi deszcz napada w szyję.','^już mi w kark nie pada z nieba,|brukwi zatem mi nie trzeba.|^bierz! ^służyła mi za głowę,|lecz poglądy ma surowe.')
page('en','latacz','^mister ^patch','^i mend a cuff, ^i mend a knee,|but who will mend the hole in me?|^a bite of food to plug the gap,|a little stitch, a little nap.','^an unbutton for your coat!|^sew it snugly at the throat.|^when it falls, as buttons do,|the hole will still belong to you.')
page('en','polszept','^halfwhisper','^half a mouth and half an ear,|half ^i say and half ^i hear.|^spend one turn and feed me too,|^i will name one thing for you.','^now it has a name to keep.|^say it softly in your sleep.|^if it answers, let it be.|^that is just the rest of me.')
page('en','bezczaszek','^sir ^nohead','^rain runs down my hollow neck.|^all my shirts are now a wreck.|^give a sword to cut the rain,|let me wear dry socks again!','^take this apple, once my head.|^i shall wear a blade instead.|^mind the pips and mind the skin,|all my thoughts are still within.')
bad=[];mx=0
for lang,d in out.items():
 allowed=set((root/'data/locales'/(lang+'.json')).read_text())
 for obj in d.values():
  assert len(obj['ask'])==5 and 3<=len(obj['thx'])<=5
  for s in obj['ask']+obj['thx']:
   w=sum(width.get(k.ljust(2),999) for k in re.findall(r'\^.|.',s))
   mx=max(mx,w)
   if len(s)>45 or w>113 or set(s)-allowed:bad.append((s,w,set(s)-allowed))
assert not bad,bad
print('PASS',mx)
(here/'visitors.json').write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n')

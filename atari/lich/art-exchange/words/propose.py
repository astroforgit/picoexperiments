from pathlib import Path
import json
root=Path(__file__).resolve().parent
d=json.loads((root/'../../data/locales/pl.json').read_text())
alphabet=set(json.dumps({k:v for k,v in d.items() if k!='previous'},ensure_ascii=False))
out=[]
def p(k,new,why):
 w='texts' if isinstance(k,str) else 'lines'
 old=d[w][k]
 a,b=old.split('|'),new.split('|')
 if len(a)!=len(b) or any(len(y)>len(x) or y.count('^')!=x.count('^') for x,y in zip(a,b)) or set(new)-alphabet:
  print(k,old,new,[len(y)-len(x) for x,y in zip(a,b)],set(new)-alphabet)
  return
 out.append(dict(where=w,key=k,old=old,new=new,why=why))
p('s_a_carry','^wór aż stęka!','Ciężar słychać w skardze samego worka.')
p('s_a_dizzy','^łeb ci tańczy kołomyję!','Zawrotom głowy przybywa ludowego rytmu.')
p('s_a_glup','^łyk! ^i wrosłeś w ziemię!','Krótki łyk i nagłe zakorzenienie tłumaczą bezruch.')
p('s_a_rotten','^fe! ^już łazi!','Robactwo można sobie dopowiedzieć.')
p('s_a_stuck',': przyrosło do łapy!','Klątwa staje się częścią ciała.')
p('s_a_noident','^wór nie ma tajemnic.','Wór wie już wszystko o swojej zawartości.')
p('s_q_wrong','^rym ci się potknął!','Kulawy wiersz dostaje własne nogi.')
p('s_q_locked','^krata łaknie klucza.','Głodna krata podpowiada, czym ją nakarmić.')
p('fx_freeze_1','^zastygłeś|aż po głos.','Mróz dosięga nawet żabiego głosu.')
p('fx_blind_1','^noc wlazła ci w łeb.','Noc zachowuje się jak natrętny owad.')
p('fx_xp_1','^rozum cię dopadł!','W lochu nawet rozum poluje.')
p('fx_monster_1','^nic się|oszczeniło.','Nicość rodzi potwora jak suka szczenię.')
p('fx_food_2','^byle co do gęby|samo lezie.','Jedzenie samo podejmuje wyprawę.')
p(15,'^byleco jest.|^byle jak.','Dwa znaczenia słowa byle spinają nazwę i puentę.')
p(16,'^nicostka znika.|^zostało po niej pół nic.','Nawet nic można przepołowić.')
p(19,'^mgłotkę licho zwiało.','Podmiana czasownika w utartym przekleństwie.')
p(21,'^szeptucha szepce:|sza, słyszę!','Szeptucha ucisza własny głos.')
p(22,'^zaśniedź obrosła|drugą zaśniedzią.','Śniedź obrasta samą siebie.')
p(24,'^niedoguzik dopiął|swego.','Guzikowi wreszcie udało się coś dopiąć.')
p(26,'^pustka ma grzechotkę.','Pustka dostaje dziecięcą zabawkę.')
p(27,'^ogończyk szuka|reszty ciała.','Sam ogon tęskni za resztą stworzenia.')
print(len(out))
assert 20<=len(out)<=40
(root/'proposals.json').write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n')

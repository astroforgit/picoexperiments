'use strict';
function setGameLanguage(code,keepCustom=false){
 const pack=GAME_LANGUAGES[code];if(!pack)return;
 const known=(kind,key,value)=>Object.values(GAME_LANGUAGES).some(p=>(key===null?p[kind]:p[kind][key])===value);
 for(const kind of ['texts','windows'])for(const [key,value] of Object.entries(pack[kind])){
  if(keepCustom&&!Object.values(GAME_LANGUAGES).some(p=>JSON.stringify(p[kind][key])===JSON.stringify(G[kind][key])))continue;
  G[kind][key]=clone(value);
 }
 if(!keepCustom||known('name',null,G.name))G.name=pack.name;
 const lines=pack.lines||[];
 G.items.forEach((it,i)=>{if(it.type===2&&lines[i]&&(!keepCustom||Object.values(GAME_LANGUAGES).some(p=>p.lines?.[i]===it.line)))it.line=lines[i];});
 for(const kind of ['monsters','items'])G[kind].forEach((entry,i)=>{if(pack[kind][i]!==undefined&&(!keepCustom||known(kind,i,entry.name)))entry.name=pack[kind][i];});
 G.language=code;save();
}
const textsBeforeLanguage=VIEWS.texts;
VIEWS.texts=()=>{
 const actions=h('div',{class:'actions'});
 for(const code of ['pl','en'])actions.append(h('button',{class:G.language===code?'primary':'',onclick:()=>{setGameLanguage(code);render();}},code==='pl'?'Polski':'English'));
 return h('div',{},h('section',{class:'panel'},h('h2',{},'Game language / Język gry'),h('p',{class:'note'},'Changes game text, story and names. Restart Play to use the selected language.'),actions),textsBeforeLanguage());
};
if(!G.language)setGameLanguage('pl',true);
// Older saves: add the junk items and their texts, and give creatures, event
// windows, hero and logo their Dusiołek versions unless they were edited.
function upgradeToDusiolek(game){
 if(game.dusiolek_revision>=17)return false;
 const pack=GAME_LANGUAGES[game.language]||GAME_LANGUAGES.pl,old=GAME_LANGUAGES.pl.previous,same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
 for(const [key,text] of Object.entries(pack.texts))if(!(key in game.texts))game.texts[key]=text;
 if(!game.items.some(it=>it.type===2)){
  DEFAULT_GAME.items.forEach((it,i)=>{if(it.type!==2||game.items.length>=META.maxItems)return;const copy=clone(it);copy.name=pack.items[i]||it.name;copy.line=pack.lines?.[i]||it.line;game.items.push(copy);});
  if(same(game.start_items,[8,1])&&game.items[15]?.type===2)game.start_items=clone(DEFAULT_GAME.start_items);
 }
 if(game.language==='pl'){
  if(game.name===old.name)game.name=pack.name;
  old.monsters.forEach((name,i)=>{if(game.monsters[i]?.name===name)game.monsters[i].name=pack.monsters[i];});
  for(const [key,lines] of Object.entries(old.windows))if(same(game.windows[key],lines))game.windows[key]=clone(pack.windows[key]);
 }
 // Missions: verses of the speaking characters (their rules come with newGame).
 for(const [key,lines] of Object.entries(pack.windows))if(!(key in game.windows))game.windows[key]=clone(lines);
 // Containers: mark the old pots, add the new kinds where ids and codes are free.
 for(const i of [3,17,20])if(game.monsters[i]&&!game.monsters[i].container){game.monsters[i].container='pot';if(i!==20)game.monsters[i].decor=true;}
 DEFAULT_GAME.monsters.forEach((m,i)=>{
  if(i<25||!(m.container||m.role==='npc'||['fetch','thief','grave'].includes(m.role))||game.monsters.length>=META.maxEntities||game.monsters.some(o=>o.code===m.code||o.anim===m.anim))return;
  game.monsters.push({...clone(m),name:pack.monsters[i]||m.name});
 });
 // Hero frames and logo: replace only tiles that still show the previous art.
 for(const [n,before] of Object.entries(old.sprites)){
  const x=n%16*8,y=(n>>4)*8,cut=sheet=>Array.from({length:8},(_,r)=>sheet[y+r].slice(x,x+8));
  if(!same(cut(game.sheet),before))continue;
  cut(DEFAULT_GAME.sheet).forEach((row,r)=>{const line=game.sheet[y+r];game.sheet[y+r]=line.slice(0,x)+row+line.slice(x+8);});
 }
 // Title: the author replaces both credits.
 if(['^autor: @^johan^peitz','^created by @^johan^peitz'].includes(game.texts.s_credit1))game.texts.s_credit1=pack.texts.s_credit1;
 delete game.texts.s_credit2;
 // Balance (tools/balance.cjs): fewer items, the added monsters fitted to the original game.
 const was=old.balance;
 for(const [i,stats] of Object.entries(was.monsters)){const m=game.monsters[i],now=DEFAULT_GAME.monsters[i];
  if(m&&m.anim===now.anim&&same([m.hp,m.atk,m.depth],stats)){m.hp=now.hp;m.atk=now.atk;m.depth=now.depth;}}
 if(same(game.treasure_rooms,was.treasure_rooms))game.treasure_rooms=clone(DEFAULT_GAME.treasure_rooms);
 if(game.params.junk_chance===was.junk_chance)game.params.junk_chance=DEFAULT_GAME.params.junk_chance;
 // Sprites of art-exchange/sprites: hero, wizard and twelve monsters.
 for(const [n,before] of Object.entries(old.sprites2)){
  const key=n>255?'sheet2':'sheet',x=n%16*8,y=((n&255)>>4)*8;
  if(!game[key]||!same(Array.from({length:8},(_,r)=>game[key][y+r].slice(x,x+8)),before))continue;
  for(let r=0;r<8;r++)game[key][y+r]=game[key][y+r].slice(0,x)+DEFAULT_GAME[key][y+r].slice(x,x+8)+game[key][y+r].slice(x+8);
 }
 for(const n of ['85','87'])if(game.overhangs&&!game.overhangs[n])game.overhangs[n]=clone(DEFAULT_GAME.overhangs[n]);
 // New wordings and the visitors (tools/make_visitors.py).
 if(game.language==='pl'){
  for(const [key,text] of Object.entries(old.wording.texts))if(game.texts[key]===text)game.texts[key]=pack.texts[key];
  for(const [i,line] of Object.entries(old.wording.lines))if(game.items[i]?.line===line)game.items[i].line=pack.lines[i];
  for(const [key,lines] of Object.entries(old.wording.windows))if(same(game.windows[key],lines))game.windows[key]=clone(pack.windows[key]);
  if(same(game.windows.ml_intro,old.wording.intro))game.windows.ml_intro=clone(pack.windows.ml_intro);
 }
 if(!game.visitors)game.visitors=clone(DEFAULT_GAME.visitors);
 if(same(game.budget,was.budget))game.budget=clone(DEFAULT_GAME.budget);
 // Piece 27 could wall a door into a pocket: its side stones move down a row.
 if(String(game.pieces?.[27])==='0,5,0,12,15,15,0,5,0')game.pieces[27]=[0,0,5,12,15,15,0,0,5];
 // Floor 1 now asks for a paproch, and a searched bookcase stays the same bookcase.
 for(const [key,before] of Object.entries(old.sprites3)){
  const n=+key,x=n%16*8,y=(n>>4)*8;if(!same(Array.from({length:8},(_,r)=>game.sheet[y+r].slice(x,x+8)),before))continue;
  for(let r=0;r<8;r++)game.sheet[y+r]=game.sheet[y+r].slice(0,x)+DEFAULT_GAME.sheet[y+r].slice(x,x+8)+game.sheet[y+r].slice(x+8);
 }
 if(game.overhangs&&!game.overhangs[14])game.overhangs[14]=clone(DEFAULT_GAME.overhangs[14]);
 const lost=DEFAULT_GAME.items.findIndex(it=>it.found==='fetch');
 if(!game.items.some(it=>it.found==='fetch')&&game.items.length<META.maxItems)game.items.push({...clone(DEFAULT_GAME.items[lost]),name:pack.items[lost],line:pack.lines[lost]});
 const gaoler=game.npcs?.[0];
 if(gaoler?.wants==='smash'&&game.items.some(it=>it.found==='fetch')&&game.monsters.some(m=>m.role==='fetch')){
  gaoler.wants='fetch';gaoler.count=1;for(const part of ['ask','thx'])game.windows[`ml_npc1_${part}`]=clone(pack.windows[`ml_npc1_${part}`]);
 }
 // Larger floors with as many boxes as before; the kurzołak roams the whole floor.
 if(Object.entries(old.size).every(([key,v])=>game.params[key]===v))for(const key of Object.keys(old.size))game.params[key]=DEFAULT_GAME.params[key];
 if(same(game.windows.ml_npc1_ask,old.gaoler))game.windows.ml_npc1_ask=clone(pack.windows.ml_npc1_ask);
 // Twelve floors instead of eight: later characters and visitors, a gentler climb and a second chamber.
 if(game.params.last_floor===8&&game.npcs?.length===8){
  game.params.last_floor=DEFAULT_GAME.params.last_floor;
  if(game.npcs[7].floor===8)game.npcs[7].floor=game.params.last_floor;
  game.npcs.push(...clone(DEFAULT_GAME.npcs.slice(8)));
  for(const c of DEFAULT_GAME.visitors.slice(3))if(!game.visitors.some(o=>o.floor===c.floor))game.visitors.push(clone(c));
  for(const key of ['floor_level','second_vaults'])game[key]=clone(DEFAULT_GAME[key]);
  for(const [key,before] of Object.entries(old.floors8))if(same(game[key],before))game[key]=clone(DEFAULT_GAME[key]);
 }else if(game.npcs?.length<9){game.floor_level=game.floor_level.map((_,i)=>i+1);game.second_vaults=[];}
 if(Array.from({length:8},(_,r)=>game.sheet[72+r].slice(80,88)).every(row=>row==='00000000'))   // the gravestone
  for(let r=0;r<8;r++)game.sheet[72+r]=game.sheet[72+r].slice(0,80)+DEFAULT_GAME.sheet[72+r].slice(80,88)+game.sheet[72+r].slice(88);
 // Revision 16: levels come as fast as in the original game and floor 5 is less of a wall.
 const climb={floor_level:[1,2,2,3,4,4,5,5,6,7,7,8,8,8,8],budget:[5,11,16,24,34,44,55,64,71,80,92,108,120,132,144],xp_req:[0,0,6,24,60,115,190,285,400,540,700,890,1110,1360,1640,1950,2290,2716,3191,3719,4300,4939,5638,6400,7227,8122,9087,10125,11240,12433,13707,15065,16509,18043,19669,21389,23206,25123,27143,29268,31501,33844,36300,38873,41564,44375,47311,50373,53565,56888,60345,63940,65535,65535,65535,65535,65535,65535,65535,65535,65535,65535,65535,65535]};
 if(Object.entries(climb).every(([key,before])=>same(game[key],before)))for(const key of Object.keys(climb))game[key]=clone(DEFAULT_GAME[key]);
 // Revision 17: three difficulties and a wizard who can be beaten.
 if(!game.difficulties)game.difficulties=clone(DEFAULT_GAME.difficulties);
 const mage=game.monsters[game.params.boss_id-1],now=DEFAULT_GAME.monsters[DEFAULT_GAME.params.boss_id-1];
 if(mage.hp===45&&mage.anim===now.anim&&game.params.boss_heal===2&&game.params.boss_near_atk===5){
  mage.hp=now.hp;for(const key of ['boss_heal','boss_near_atk'])game.params[key]=DEFAULT_GAME.params[key];
 }
 game.dusiolek_revision=17;return true;
}
if(upgradeToDusiolek(G)){loadSheets();save();render();}

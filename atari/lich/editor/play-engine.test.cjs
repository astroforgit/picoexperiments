const test=require('node:test');
const assert=require('node:assert/strict');
const {Game,Random,generate,DIR}=require('./play-engine.js');
const fs=require('node:fs'),path=require('node:path');
const data=()=>JSON.parse(fs.readFileSync(path.join(__dirname,'../data/game.json')));
function fixture(placements=[],edit=()=>{}){
 const g=data();edit(g);const raw=Array.from({length:32},()=>Array(128).fill(0));
 for(let y=1;y<12;y++)for(let x=1;x<18;x++)raw[y][x]=(x===1||y===1||x===17||y===11)?48:1;
 raw[5][5]=g.params.tile_start;raw[9][15]=g.params.tile_exit;
 for(const [id,x,y] of placements)raw[y][x]=g.monsters[id-1].code;
 g.floors=[{name:'test',tiles:raw.map(r=>r.map(v=>v.toString(16).padStart(2,'0')).join(''))}];g.floor_plan=Array(15).fill(0);
 return new Game(g,{seed:42});
}
const LAST=data().params.last_floor;
// the gate of chamber k (0 or 1)
const gateOf=(run,k)=>run.entities.find(e=>(e.id===10||e.id===12)&&Math.max(Math.abs(e.x-run.vaults[k][0]),Math.abs(e.y-run.vaults[k][1]))<=2);
// a floor whose character has a mission, and the talk with it
const meeting=(g,depth,seed=1)=>{for(;;seed++){const run=new Game(g,{seed,depth});if(!run.mission)continue;
 const who=run.entities.find(e=>e.role==='npc'&&!e.visitor);return {run,who,m:run.mission,talk:()=>{run.closeModal();run.hero.confusion=0;run.interact(who.x,who.y);}};}};
const mob=(g,id)=>g.entities.find(e=>e.id===id);
test('all generated floors: repeatable, bounded, populated, source data unchanged',()=>{
 const g=data(),before=JSON.stringify(g);
 for(let seed=1;seed<=30;seed++)for(let depth=1;depth<=LAST;depth++){
   const run=new Game(g,{seed,depth});assert.equal(run.state,'playing');assert.ok(run.entities.length<=224);
   assert.equal(run.entities.filter(e=>e===run.hero).length,1);
   if(depth===LAST)assert.ok(mob(run,g.params.boss_id));
   else assert.ok(run.map.includes(g.params.tile_exit));
 }
 assert.deepEqual(generate(g,5,new Random(42)),generate(g,5,new Random(42)));
 assert.equal(JSON.stringify(g),before);
});
test('blocked movement does not spend a turn; doors open on bump and block sight',()=>{
 const g=fixture([[7,6,5]]);
 assert.equal(g.los(g.hero,{x:7,y:5},4),false);
 g.act(1);assert.equal(g.hero.x,5);assert.equal(g.turn,1);assert.equal(mob(g,7),undefined);
 assert.equal(g.los(g.hero,{x:7,y:5},4),true);g.act(1);assert.equal(g.hero.x,6);
 g.hero.x=2;g.hero.y=2;const t=g.turn;assert.equal(g.act(0),false);assert.equal(g.turn,t);
});
test('awareness costs a turn before chase; melee uses fixed damage and equips without a turn',()=>{
 const g=fixture([[3,6,5]]);const ghoul=mob(g,3);
 g.act(4);assert.equal(ghoul.logic,'chase');assert.equal(g.hero.hp,6);
 g.itemAction(0,'equip');assert.equal(g.turn,1);assert.equal(g.damage(g.hero),4);
 g.act(1);assert.equal(ghoul.hp,2);assert.equal(g.hero.hp,5);
 g.act(1);assert.equal(g.hero.xp,1);assert.equal(g.hero.hp,5);assert.equal(mob(g,3),undefined);
});
test('poison ticks at end of hero turn; paralysis decrements at end of same turn',()=>{
 const g=fixture([[22,6,5],[23,5,6]],x=>{x.params.paralyze_chance=1;});
 mob(g,22).logic=mob(g,23).logic='chase';g.act(4);
 assert.equal(g.hero.poison,2);assert.equal(g.hero.paralysis,1);assert.equal(g.hero.hp,4);
 const x=g.hero.x;g.act(0);assert.equal(g.hero.x,x);
});
test('ranged bolts confuse along a clear row and blink changes positions',()=>{
 const g=fixture([[14,8,5],[15,5,6]]);mob(g,14).logic=mob(g,15).logic='chase';
 g.act(4);assert.equal(g.hero.confusion,1);assert.ok(g.events.some(e=>e.type==='bolt'));
 const imp=mob(g,15);assert.ok(imp.x!==5||imp.y!==6);assert.ok(g.map[imp.y*128+imp.x]);
});
test('slow skips movement, not melee attacks; still never moves',()=>{
 const g=fixture([[3,6,5]],x=>{x.monsters[2].abilities=['slow','still'];});const e=mob(g,3);e.logic='chase';
 g.act(4);g.act(4);assert.equal(g.hero.hp,4);assert.equal(e.x,6);
});
test('summoning, pouncing, theft, blindness and hunter awareness',()=>{
 const summon=fixture([[3,8,5]],x=>{x.monsters[2].abilities=['summon'];});mob(summon,3).logic='chase';summon.act(4);assert.ok(mob(summon,2));
 const pounce=fixture([[3,8,5]],x=>{x.monsters[2].abilities=['pounce'];});mob(pounce,3).logic='chase';pounce.act(4);assert.equal(mob(pounce,3).x,6);
 const steal=fixture([[3,6,5]],x=>{x.monsters[2].abilities=['steal_weapon','blind'];});steal.itemAction(0,'equip');mob(steal,3).logic='chase';steal.act(4);assert.equal(steal.hero.weapon,null);assert.equal(steal.hero.hp,6);steal.act(4);assert.equal(steal.blind,4);
 const hunter=fixture([[3,15,8]],x=>{x.monsters[2].abilities=['hunter'];});hunter.act(4);assert.equal(mob(hunter,3).logic,'chase');
});
test('food spends a turn, cursed weapons cannot be removed, well removes curse',()=>{
 const g=fixture([[25,6,5]]);g.hero.hp=3;g.itemAction(1,'use');assert.equal(g.hero.hp,4);assert.equal(g.turn,1);
 const w=g.inventory[0];w.trait=2;g.itemAction(0,'equip');assert.equal(g.itemAction(0,'unequip'),false);assert.equal(g.itemAction(0,'discard'),false);
 g.act(1);assert.ok(g.modal);g.modal=null;g.act(1);assert.equal(w.trait,1);assert.equal(mob(g,25).used,true);assert.equal(g.itemAction(0,'unequip'),true);
});
test('altar identifies; anvil consumes cursed food and enchants a normal weapon',()=>{
 const g=fixture([[9,6,5],[20,5,6]]);g.inventory[1].identified=false;g.tried.add(9);g.act(1);assert.equal(g.inventory[1].identified,true);
 g.itemAction(0,'equip');g.inventory[1].trait=2;g.tried.add(20);g.rng.chance=()=>true;g.act(3);
 assert.equal(g.inventory[1],null);assert.ok(g.hero.weapon.status>=2);assert.ok(g.hero.weapon.status<=5);
});
test('spikes fire once, stairs retain inventory and hero stats, boss death wins',()=>{
 const g=fixture([[13,6,5]]);g.act(1);assert.equal(g.hero.hp,1);g.act(0);g.act(1);assert.equal(g.hero.hp,1);
 const weapon=g.inventory[0];g.hero.x=14;g.hero.y=9;g.act(1);assert.equal(g.depth,2);assert.equal(g.hero.hp,1);assert.equal(g.inventory[0],weapon);
 const boss=fixture([[24,6,5]]);mob(boss,24).hp=1;boss.act(1);assert.equal(boss.state,'won');
});
test('zero-HP enemies cannot attack after poison; death ends player input',()=>{
 const g=fixture([[3,6,5]]),e=mob(g,3);e.hp=1;e.poison=1;e.logic='chase';g.act(4);assert.equal(g.hero.hp,6);
 g.hero.poison=10;g.hero.hp=1;g.act(4);assert.equal(g.state,'dead');const t=g.turn;assert.equal(g.act(4),false);assert.equal(g.turn,t);
});
test('XP levels restore health; cursed weapons wear and break',()=>{
 const g=fixture([[3,6,5]]);g.hero.xp=g.g.xp_req[2]-1;g.hero.hp=2;mob(g,3).hp=1;g.act(1);assert.equal(g.hero.level,2);assert.equal(g.hero.hp,9);
 const w=fixture([[3,6,5]]);w.inventory[0].trait=2;w.itemAction(0,'equip');w.act(1);assert.equal(w.hero.weapon,null);assert.equal(w.inventory[0],null);
});
test('invalid room settings fail rather than hang',()=>{
 const g=data();g.move_weights=[0,0,0,0];assert.throws(()=>generate(g,1,new Random(1)),/weight/);
 g.move_weights=[1,3,1,1];g.params.room_w_min=200;assert.throws(()=>generate(g,1,new Random(1)),/dimensions/);
});
test('matches captured VBXE entities, HP, map and fog over five joystick moves',()=>{
 const crypto=require('node:crypto'),ref=require('./fixtures/vbxe-melee.json');
 const g=fixture([[2,6,5],[3,8,5],[13,5,6],[7,5,4]]);
 const hash=arr=>crypto.createHash('sha256').update(Buffer.from(arr)).digest('hex');
 ref.states.forEach((s,i)=>{
   const entities=g.entities.filter(e=>e.hp>0).map(e=>[e.id,e.x,e.y,e.hp]).sort((a,b)=>a[0]-b[0]||a[1]-b[1]||a[2]-b[2]);
   assert.deepEqual(entities,s.entities,`entities at checkpoint ${i}`);assert.equal(g.hero.hp,s.hp);
   assert.equal(hash(g.map),s.mapHash,`map at checkpoint ${i}`);assert.equal(hash(g.fog),s.fogHash,`fog at checkpoint ${i}`);
   if(i<ref.directions.length)g.act(ref.directions[i]);
 });
});

test('disabled roster excludes procedural, custom-map, pot and summoned enemies',()=>{
 const data0=data();
 data0.monsters.forEach((m,i)=>{if(i&&!m.prop)m.enabled=false;});
 for(const depth of [1,4,8]){
  const run=new Game(data0,{seed:1,depth});
  assert.ok(run.entities.every(e=>e.id===1||e.prop||e.id===data0.params.boss_id));
 }
 const custom=fixture([[2,6,5]],g=>{g.monsters[1].enabled=false;});
 assert.equal(mob(custom,2),undefined);assert.equal(custom.tile(6,5),1);
 const pot=fixture([[4,6,5]],g=>{g.monsters[1].enabled=false;g.monsters[2].enabled=false;g.params.pot_mob_chance=1;g.monsters[3].itemchance=0;});
 pot.act(1);assert.equal(mob(pot,2),undefined);assert.equal(mob(pot,3),undefined);
 const summon=fixture([[3,7,5]],g=>{g.monsters[2].abilities=['summon'];g.monsters[g.params.summon_id-1].enabled=false;});
 for(let i=0;i<8;i++)summon.act(4);
 assert.equal(mob(summon,summon.p.summon_id),undefined);
});

test('additive bestiary preserves original definitions and has unique new slots and codes',()=>{
 const g=data();assert.equal(g.monsters.length,64);
 assert.equal(new Set(g.monsters.map(m=>m.code)).size,64);
 const added=g.monsters.filter(m=>m.catalog_key);assert.equal(added.length,30);
 assert.equal(new Set(added.flatMap(m=>[m.anim,m.anim+1,m.anim+2,m.anim+3])).size,120);
 assert.ok(added.every(m=>m.anim>=256&&m.anim+3<384&&!m.abilities.includes('boss')));
 const seen=new Set();for(let depth=1;depth<=LAST;depth++)for(let seed=1;seed<=15;seed++){
   const run=new Game(g,{depth,seed});run.entities.forEach(e=>seen.add(e.id));
 }
 added.forEach(m=>assert.ok(seen.has(g.monsters.indexOf(m)+1),m.name+' must be spawnable'));
});
test('junk: every effect, its own line for nothing, and never a blocked backpack',()=>{
 const use=(fx,edit)=>{const g=fixture([]);const item=g.g.items.find(i=>i.type===2),id=g.g.items.indexOf(item)+1;item.fx=[fx];
  g.inventory.fill(null);g.inventory[0]=g.makeItem(id);g.hero.maxHp=20;g.hero.hp=10;edit?.(g);assert.equal(g.itemAction(0,'use'),true);return {g,item};};
 let {g,item}=use('nothing');assert.equal(g.inventory[0],null);assert.ok(g.messages.some(m=>m.message===item.line.replace('|',' ')));assert.equal(g.turn,1);
 assert.equal(use('heal').g.hero.hp,13);assert.equal(use('hurt').g.hero.hp,9);assert.equal(use('xp').g.hero.xp,2);assert.equal(use('maxhp').g.hero.maxHp,21);
 for(const fx of ['poison','dizzy','freeze','blind','forget'])assert.equal(use(fx).g.inventory[0],null);
 assert.equal(use('monster').g.entities.length,2);assert.equal(use('food').g.inventory[0].type,0);
 const hop=use('hop').g;assert.ok(hop.walkable(hop.hero.x,hop.hero.y)||hop.entity(hop.hero.x,hop.hero.y,true)===hop.hero);
 // an empty pot gives junk; a full backpack just breaks it
 for(const full of [false,true]){const p=fixture([[4,6,5]]);const pot=mob(p,4);pot.hasitem=false;p.inventory.fill(null);if(full)p.inventory=p.inventory.map(()=>p.makeItem(1));
  p.rng.chance=c=>c!==p.p.pot_mob_chance;p.interact(6,5);assert.equal(pot.used,true);assert.equal(p.inventory.filter(i=>i&&i.type===2).length,full?0:1);}
});
test('containers: every kind breaks into walkable debris, all kinds are generated',()=>{
 const g=data(),kinds=g.monsters.map((m,i)=>m.container?i+1:0).filter(Boolean);assert.equal(kinds.length,8);
 for(const id of kinds){const p=fixture([[id,6,5]]),e=mob(p,id),anim=e.anim;e.hasitem=true;p.depth=4;p.inventory.fill(null);assert.equal(p.walkable(6,5),false);
  p.interact(6,5);assert.equal(e.anim,anim-1);assert.equal(p.walkable(6,5),true);assert.equal(p.inventory[0].found,g.monsters[id-1].container);}
 const seen=new Set();for(let seed=1;seed<=40;seed++)for(const e of new Game(g,{seed,depth:4}).entities)if(e.container)seen.add(e.id);
 assert.deepEqual([...seen].sort((a,b)=>a-b),kinds);
});

test('missions: every wish can be granted, the key opens the chamber, its chest is blessed',()=>{
 const g=data(),npc=g.monsters.findIndex(m=>m.role==='npc')+1;
 for(let depth=1;depth<=7;depth++)for(let seed=1;seed<=12;seed++){
  const run=new Game(g,{seed,depth}),m=run.mission;if(!m){assert.ok(!mob(run,npc));continue;}
  const gate=gateOf(run,0),who=run.entities.find(e=>e.id===npc&&!e.visitor);assert.ok(gate,'gate');
  run.interact(gate.x,gate.y);assert.ok(gate.hp>0,'locked');
  run.inventory.fill(null);run.interact(who.x,who.y);assert.equal(m.state,'asked');assert.ok(run.modal);assert.equal(run.act(0),false);
  if(m.npc.wants==='rhyme'){run.answer=m.npc.answer%3;run.pickAnswer();assert.equal(m.state,'asked');assert.equal(run.hero.confusion,4);
   assert.equal(run.interact(who.x,who.y),true);assert.equal(run.modal,null);run.hero.confusion=0;
   run.interact(who.x,who.y);run.answer=m.npc.answer-1;run.pickAnswer();
  } else {
   run.closeModal();const type={junk:2,food:0}[m.npc.wants];
   if(type!==undefined)run.giveItem(run.makeItem(g.items.findIndex(i=>i.type===type)+1),true);
   else if(m.npc.wants==='fetch'){
    const beasts=()=>run.entities.filter(e=>e.role==='fetch'&&e.hp>0),paproch=g.items.findIndex(i=>i.found==='fetch')+1;
    for(const full of [true,false]){            // with a full bag it is lost, and the monster comes back
     run.interact(who.x,who.y);run.closeModal();assert.equal(beasts().length,1);assert.equal(m.state,'asked');
     {const [b]=beasts(),n=b.y*128+b.x;assert.ok(run.openTiles().has(n)&&run.fog[n]!==0,'it hides somewhere the hero can go');}
     run.inventory.fill(full?run.makeItem(1):null);const e=beasts()[0];e.hp=1;run.interact(e.x,e.y);
     assert.equal(run.inventory.some(it=>it?.id===paproch),!full);assert.equal(beasts().length,0);}
   } else for(let i=0;i<m.npc.count;i++){assert.equal(m.state,'asked');
    const e=m.npc.wants==='smash'?run.entities.find(e=>e.container&&!e.used):run.entities.find(e=>e!==run.hero&&!e.prop&&e.hp>0);
    if(m.npc.wants==='slay')e.hp=1;run.inventory.fill(null);run.interact(e.x,e.y);}
   run.interact(who.x,who.y);
  }
  assert.equal(m.state,'paid');run.closeModal();run.inventory.fill(null);
  assert.equal(run.interact(gate.x,gate.y),true);assert.ok(gate.hp<=0);
  const chest=run.entities.filter(e=>e.id===5&&!e.used).sort((a,b)=>Math.hypot(a.x-gate.x,a.y-gate.y)-Math.hypot(b.x-gate.x,b.y-gate.y))[0];
  const blessed=m.blessed;run.inventory.fill(null);const pot=run.entities.find(e=>e.container&&!e.used);
  if(pot){run.interact(pot.x,pot.y);assert.equal(m.blessed,blessed,'only a chest holds the reward');run.inventory.fill(null);}
  run.interact(chest.x,chest.y);const it=run.inventory.find(Boolean);assert.equal(it.trait,3);assert.equal(it.identified,true);
 }
 const last=new Game(g,{seed:2,depth:LAST});assert.equal(last.mission,null);assert.equal(last.face,8);last.closeModal();assert.equal(last.modal,null);
});

test('visitors: one trade each, the weapon in use is safe, only a name costs a turn',()=>{
 const g=data(),item=(run,id,known=true)=>{const it=run.makeItem(id);it.identified=known;run.giveItem(it,true);return it;};
 let met=0;g.visitors.slice(0,3).forEach((c,i)=>{for(let seed=1;seed<=12;seed++){
  const run=new Game(g,{seed,depth:c.floor}),who=run.entities.find(e=>e.visitor);if(!who)continue;met++;assert.ok(run.mission);assert.equal(run.entities.filter(e=>e.role==='npc').length,2);
  const talk=()=>{run.closeModal();return run.interact(who.x,who.y);};
  run.inventory.fill(null);run.hero.weapon=null;
  const food=item(run,2),unknown=item(run,8,false),pan=item(run,15);
  assert.equal(talk(),false);assert.deepEqual(run.modal,g.windows[`ml_vis${i+1}_ask`]);assert.equal(run.face,9+i);
  assert.equal(run.inventory.filter(Boolean).length,3,'the first talk never trades');
  if(i===2){run.hero.weapon=pan;assert.equal(talk(),false);assert.ok(run.inventory.includes(pan));run.hero.weapon=null;}
  assert.equal(talk(),i===1);assert.deepEqual(run.modal,g.windows[`ml_vis${i+1}_thx`]);
  assert.equal(run.inventory.includes(food),i===2);assert.equal(run.inventory.includes(pan),i!==2);assert.equal(unknown.identified,i===1);
  if(c.gives)assert.ok(run.inventory.some(it=>it?.id===c.gives));
  const after=[...run.inventory];assert.equal(talk(),false);assert.deepEqual(run.inventory,after);
 }});assert.ok(met>=33,`${met} of 36 floors had room for the visitor`);
});
test('junk that heals or hurts says so; Półszept finds a deal in any order of the bag',()=>{
 const g=data(),run=new Game(g,{seed:3,depth:4}),it=run.makeItem(17),said=()=>run.messages[run.messages.length-1].message;
 for(const effect of ['heal','hurt']){run.hero.hp=3;run.runEffect(effect,it);assert.ok([1,2].some(n=>g.texts[`fx_${effect}_${n}`].replace('|',' ')===said()),said());}
 for(const order of [[8,1],[1,8]]){run.visitor={n:2,state:'asked'};run.inventory.fill(null);
  for(const id of order){const x=run.makeItem(id);x.identified=false;run.giveItem(x,true);}
  const deal=run.visitorGift();assert.equal(deal.pay.id,1);assert.equal(deal.unknown.id,8);}
 run.inventory.fill(null);const only=run.makeItem(1);only.identified=false;run.giveItem(only,true);assert.equal(run.visitorGift(),null);
});
test('every floor can be finished: stairs or boss, chamber and mission are in reach',()=>{
 const {audit}=require('../tools/reachability.cjs'),g=data(),allowed=['noMission','visitor','noEmpty'];
 for(let depth=1;depth<=LAST;depth++)for(let seed=1;seed<=(depth<LAST?40:200);seed++)
  assert.deepEqual(audit(new Game(g,{depth,seed})).filter(n=>!allowed.includes(n)),[],`floor ${depth}, seed ${seed}`);
});
test('SPACE: the monsters in sight in turn, without mimics in disguise and the unseen; a line per ability',()=>{
 const g=data(),run=new Game(g,{seed:3,depth:4}),h=run.hero;run.entities=[h];
 const put=(id,dx,dy)=>{const e=run.makeEntity(id,h.x+dx,h.y+dy);run.entities.push(e);run.fog[e.y*128+e.x]=0;return e;};
 assert.equal(run.nextMonster(null),null);
 const low=put(24,0,2),top=put(3,1,-2),mimic=put(g.params.mimic_id,2,0),dark=put(3,3,0),dead=put(3,-1,0),ghost=put(3,-3,0);
 run.fog[dark.y*128+dark.x]=1;dead.hp=0;ghost.abilities=['invisible'];
 assert.deepEqual(run.visibleMonsters(),[top,low]);
 assert.equal(run.nextMonster(null),top);assert.equal(run.nextMonster(top),low);assert.equal(run.nextMonster(low),top);
 mimic.logic='chase';ghost.x=h.x-1;run.fog[ghost.y*128+ghost.x]=0;assert.equal(run.visibleMonsters().length,4);
 assert.deepEqual(run.monsterLines(low).slice(2),low.abilities.map(a=>g.texts['ab_'+a]));
 assert.deepEqual(run.monsterLines(top),[top.name,`${g.texts.s_look_hp}6/6${g.texts.s_look_atk}${top.atk}`,g.texts.ab_none]);
});
test('the step counter: in time to the gate and back, more steps after a failure',()=>{
 const g=data(),{run,m,talk}=meeting(g,8),gate=gateOf(run,0);
 talk();assert.deepEqual(run.modal,g.windows.ml_npc9_ask);assert.equal(run.face,12);const steps=m.left;run.closeModal();
 for(let i=0;i<steps;i++)run.errands();
 assert.equal(m.race,0);talk();assert.equal(m.left,Math.min(250,steps+25));
 talk();assert.equal(m.state,'asked','without the gate there is no reward');
 run.closeModal();run.interact(gate.x,gate.y);assert.equal(m.race,2);assert.ok(gate.hp>0);talk();
 assert.equal(m.state,'paid');run.closeModal();run.interact(gate.x,gate.y);assert.ok(gate.hp<=0);
});
test('riddles of the two heads and of the lost name: another one after a wrong answer',()=>{
 const g=data();for(const [depth,kind] of [[9,'heads'],[11,'names']])for(let riddle=0;riddle<3;riddle++){
  const {run,m,talk}=meeting(g,depth);m.riddle=riddle;talk();
  assert.deepEqual(run.modal,g.windows[`ml_${kind}${riddle+1}`]);assert.deepEqual(run.answers,g.windows[`ml_${kind}_opt`]);
  const right=m.npc.riddles[riddle]-1,count=run.entities.length;run.answer=(right+1)%3;run.pickAnswer();
  assert.equal(m.state,'asked');assert.equal(m.riddle,(riddle+1)%3);
  if(kind==='heads')assert.equal(run.entities.length,count+1);else assert.equal(run.hero.confusion,4);
  talk();run.answer=m.npc.riddles[m.riddle]-1;run.pickAnswer();assert.equal(m.state,'paid');
  assert.equal(run.carried===true,kind==='names');assert.equal(!!m.key,kind==='heads');
 }
});
test('the thief runs away from the hero and pays when he is caught',()=>{
 const g=data(),{run,who,m,talk}=meeting(g,10);talk();run.closeModal();
 const thief=run.entities.find(e=>e.role==='thief');assert.deepEqual([thief.x,thief.y],[who.x,who.y]);assert.ok(!run.entities.includes(who));
 run.errands();assert.equal(m.state,'asked');thief.hp=0;run.errands();assert.equal(m.state,'paid');assert.ok(m.key);
});
test('the knight takes a spare weapon for the second key, never the one in use',()=>{
 const g=data();let run,who;for(let seed=1;!who;seed++){run=new Game(g,{seed,depth:5});who=run.entities.find(e=>e.visitor);}
 run.inventory.fill(null);run.hero.weapon=null;const id=g.items.findIndex(i=>i.type===1)+1,sword=run.makeItem(id);run.giveItem(sword,true);run.hero.weapon=sword;
 const talk=()=>{run.closeModal();run.interact(who.x,who.y);};
 talk();talk();assert.equal(run.visitor.state,'asked');assert.ok(run.inventory.includes(sword));
 run.hero.weapon=null;talk();assert.equal(run.visitor.state,'paid');assert.ok(!run.inventory.includes(sword));
 const [first,second]=[gateOf(run,0),gateOf(run,1)];run.closeModal();
 run.interact(first.x,first.y);assert.ok(first.hp>0,'the first chamber has another key');run.interact(second.x,second.y);assert.ok(second.hp<=0);
});
test('the moth follows to the stairs and gives health, or dies on the way',()=>{
 const g=data();for(const lost of [false,true]){
  let run,who;for(let seed=1;!who;seed++){run=new Game(g,{seed,depth:7});who=run.entities.find(e=>e.visitor);}
  const h=run.hero;run.interact(who.x,who.y);run.closeModal();run.entities=run.entities.filter(e=>e===h||e===who);
  const most=h.maxHp;if(lost){who.hp=0;assert.equal(run.moth(),undefined);}
  const exit=run.map.indexOf(g.params.tile_exit);h.x=exit&127;h.y=exit>>7;if(!lost){who.x=h.x;who.y=h.y-1;}
  run.finishTurn();assert.equal(run.depth,8);assert.equal(h.maxHp,most+(lost?0:2));
  assert.deepEqual(run.modal,lost?null:g.windows.ml_vis5_thx);
 }
});
test('stairs back up: the floor above as it was, with the key of the lost name for its second chamber',()=>{
 const g=data();let run;for(let seed=1;;seed++){run=new Game(g,{seed,depth:10});if(run.mission&&run.vaults.length===2)break;}
 const h=run.hero,above={map:run.map,fog:run.fog,mission:run.mission,others:run.entities.filter(e=>e!==h)};
 const exit=run.map.indexOf(g.params.tile_exit);h.x=exit&127;h.y=exit>>7;run.finishTurn();assert.equal(run.depth,11);
 run.entities=[h];run.carried=true;const [x,y]=[h.x,h.y];
 run.finishTurn();assert.ok(!run.modal,'the stairs stay quiet where the hero arrived');
 const step=DIR.find(([dx,dy])=>run.walkable(x+dx,y+dy));h.x+=step[0];h.y+=step[1];run.finishTurn();h.x=x;h.y=y;run.finishTurn();
 assert.equal(run.asking,'stairs');run.answer=1;run.pickAnswer();
 assert.equal(run.depth,10);assert.equal(run.map,above.map);assert.equal(run.fog,above.fog);assert.equal(run.mission,above.mission);
 assert.deepEqual(run.entities.filter(e=>e!==h),above.others);assert.equal(run.mission.key2,true);assert.equal(run.carried,false);
 const gate=gateOf(run,1);run.closeModal();run.interact(gate.x,gate.y);assert.ok(gate.hp<=0);
});

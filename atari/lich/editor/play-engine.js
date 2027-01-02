/* JavaScript gameplay port of src/{level,entity,items,game}.asm and pico/lich.lua.
 * Rendering and UI are separate. RNG is deterministic (POKEY entropy is not emulated).
 */
(function(root) {
'use strict';
const DIR = [[-1,0],[1,0],[0,-1],[0,1]];
const copy = x => JSON.parse(JSON.stringify(x));
const dist = (a,b) => (a.x-b.x)**2 + (a.y-b.y)**2;
const floorTile = n => n === 1 || n === 2 || n >= 32 && n <= 44;
class Random {
  constructor(seed=1) { this.state = (Number(seed) >>> 0) || 1; }
  next() { let n = this.state; n ^= n << 13; n ^= n >>> 17; n ^= n << 5; this.state = n >>> 0; return this.state / 4294967296; }
  int(n) { return Math.floor(Math.floor(this.next()*256) * Math.max(0,n) / 256); }
  chance(p) { return this.next() < p; }
  pick(a) { return a[this.int(a.length)]; }
}
const npcId=g=>g.monsters.findIndex(m=>m.role==='npc')+1;
const missionOf=(g,depth)=>npcId(g)?(g.npcs||[]).find(c=>c.floor===depth):null;
// Floors get harder in steps of their own (floor 12 is as hard as floor 8 of the original).
// Portraits: 1 to 8 characters, 9 to 11 visitors, 12 to 17 the pictures of art-exchange/portraits/portraits3.png.
const faceOf=n=>n>8?n+3:n,visitorFace=n=>n>3?n+12:8+n;
const levelOf=(g,depth)=>g.floor_level?.[depth-1]??depth;
function generate(g, depth, rng) {
  const level=levelOf(g,depth);
  const assigned = g.floors[g.floor_plan[depth-1]];
  if (assigned) return copy(assigned);
  const p=g.params, map=new Uint8Array(4096), rooms=[], pool=[];
  let placed=0, operations=0;
  const at=(x,y) => x>=0 && x<128 && y>=0 && y<32 ? map[y*128+x] : 0;
  const set=(x,y,v) => { if(x>=0 && x<128 && y>=0 && y<32) map[y*128+x]=v; };
  const onFloor=(x,y,v) => { if(!floorTile(at(x,y))) return false; set(x,y,v); return true; };
  const code=id => g.monsters[id-1]?.code || 0;
  const mobs=g.monsters.filter((m,i)=>i && !m.prop && m.enabled!==false && m.depth<=level);
  const placeMob=(x,y,c) => { c = c || rng.pick(mobs)?.code; if(c && onFloor(x,y,c)) placed++; };
  const pots=g.monsters.filter((m,i)=>m.decor??(i===3||i===17)).map(m=>m.code),pot=()=>rng.pick(pots);
  const make=(type,w,h) => {
    const r={type,x:12,y:12,w:p.room_w_min+rng.int(p.room_w_rnd),h:p.room_h_min+rng.int(p.room_h_rnd),oob:0,style:rng.pick(g.floor_weights)};
    if(w!==undefined) {r.w=w;r.h=h;}
    if(type==='boss') {r.w=p.boss_w;r.h=p.boss_h;}
    if(type==='vault') r.w=r.h=5;
    if(r.w<3 || r.h<3 || r.w>126 || r.h>30) throw new Error('Room dimensions must fit inside 128×32.');
    rooms.push(r); return r;
  };
  const position=r=>[r.x+1+rng.int(r.w-2),r.y+1+rng.int(r.h-2)];
  const piece=(index,x,y)=>{
    const cells=g.pieces[Math.max(0,Math.min(g.pieces.length-1,index))] || [];
    for(let dx=0;dx<3;dx++) for(let dy=0;dy<3;dy++) {
      const c=cells[dx*3+dy]; if(!c) continue;   // (column by column)
      let t=c===15?48:c+63; if(t!==48 && rng.chance(level/10)) t+=16;
      set(x+dx,y+dy,t);
    }
  };
  const roomCount=Math.max(2,p.rooms_base+p.rooms_per_floor*level);
  const perRoom=Math.floor(.5+(g.budget[depth-1]||0)/roomCount)-1;
  make('entry',p.entry_min+rng.int(p.entry_rnd),p.entry_min+rng.int(p.entry_rnd)); make('storage');
  for(let i=2;i<roomCount;i++) make(rng.chance(p.storage_chance)?'storage':'ordinary');
  pool.push(depth<p.last_floor?'exit':'boss');
  for(let i=0;i<(g.treasure_rooms[depth-1]||0);i++) pool.push('treasure');
  if(level>=p.shrine_from) pool.push('shrine');
  if(level>=p.smithy_from) pool.push('smithy');
  if(level>=p.pool_from) pool.push('pool');
  let visitorAt=null;const vaults=[];
  function place(r) {
    const {x,y,w,h,type}=r;
    if(x<0||y<0||x+w>127||y+h>31) {
      if(++r.oob>5) {pool.push(type);return true;} return false;
    }
    r.oob=0;
    for(let yy=y+1;yy<y+h-1;yy++) for(let xx=x+1;xx<x+w-1;xx++) if(at(xx,yy)) return false;
    const bg=[];
    for(let yy=y;yy<y+h;yy++) for(let xx=x;xx<x+w;xx++) {
      bg.push(at(xx,yy)); let t=1;
      if(r.style) t=rng.chance(p.floor_plain_chance)?1:28+4*r.style+rng.int(3);
      if(xx===x||yy===y||xx===x+w-1||yy===y+h-1) t=48;
      set(xx,yy,t);
    }
    if(rng.chance(p.deco_chance)) for(let i=Math.floor(rng.int(w)/2);i>0;i--) {
      const [xx,yy]=position(r); let c=pot(); if(rng.chance(p.body_chance)) c=code(21); onFloor(xx,yy,c);
    }
    if(level>=p.spikes_from && rng.chance(p.spikes_chance)) for(let i=1+Math.floor(rng.int(w)/2);i>0;i--) onFloor(...position(r),code(13));
    const cx=x+Math.floor(w/2),cy=y+Math.floor(h/2);
    if(type==='entry') {set(cx,cy,p.tile_start);set(cx-1,cy-1,48);set(cx-1,cy,48);}
    else if(type==='exit') set(cx,cy,p.tile_exit);
    else if(type==='boss') {piece(27,x+2,y+2);piece(0,x+6,y+3);set(cx,cy,code(p.boss_id));}
    else if(type==='pool') set(cx,cy,code(25));
    else if(type==='smithy') {set(cx,cy,code(20));set(cx-1,cy,p.tile_anvil_deco);}
    else if(type==='shrine') {set(cx,cy,code(9));set(cx+1,cy,p.tile_altar_deco);}
    else if(type==='storage') {
      for(let i=rng.int(w);i>0;i--) set(...position(r),pot());
      for(let i=1;i<=w-2;i++) if(rng.chance(p.shelf_chance)) set(x+i,y+1,code(6));
    } else if(type==='vault') {
      vaults.push([cx,cy]);
      set(cx,cy,code(5));
      // The treasure is guarded: monsters of this floor and the next one stand in the corners.
      const strong=mobs.length?g.monsters.filter((m,i)=>i&&!m.prop&&m.enabled!==false&&m.depth>=level&&m.depth<=level+1):[];
      [[-1,-1],[1,1],[1,-1],[-1,1]].slice(0,p.vault_guards).forEach(([dx,dy])=>{const c=(rng.pick(strong)||rng.pick(mobs))?.code;if(c)set(cx+dx,cy+dy,c);});
    } else if(type==='treasure') {
      for(let i=1+rng.int(w);i>0;i--) set(...position(r),code(13)); set(cx,cy,code(5));
    } else if(w>=6&&h>=6) {
      for(let i=0;i<Math.floor((w-2)/5);i++) piece(p.piece_step*(level-1)+rng.int(p.piece_rnd),x+1+rng.int(2)+i*4,y+2+rng.int(Math.max(0,h-7)));
    }
    const before=placed;
    if(type!=='entry'&&type!=='vault') for(let i=0;i<perRoom;i++) placeMob(...position(r));
    let doors=0;
    for(const [x1,y1,x2,y2] of [[x+w-1,y,x+w-1,y+h-1],[x,y,x,y+h-1],[x,y+h-1,x+w-1,y+h-1],[x,y,x+w-1,y]]) {
      const sx=x1===x2?0:1,sy=1-sx,options=[];
      for(let i=0;i<Math.abs(x2-x1)+Math.abs(y2-y1)+1;i++) {
        const xx=x1+i*sx,yy=y1+i*sy;
        if(floorTile(at(xx+sy,yy+sx))&&floorTile(at(xx-sy,yy-sx))) options.push([xx,yy]);
      }
      doors+=options.length;
      if(options.length) set(...rng.pick(options),type==='vault'?code(sx===1?10:12):rng.chance(p.door_chance)?code(sx===1?7:8):1);
    }
    if(!doors&&type!=='entry') {
      let i=0;for(let yy=y;yy<y+h;yy++) for(let xx=x;xx<x+w;xx++) set(xx,yy,bg[i++]);
      pool.push(type);placed=before;if(type==='vault')vaults.pop();
    }
    return true;
  }
  const weights=g.move_weights, total=weights.reduce((a,b)=>a+b,0);
  if(!total) throw new Error('At least one room movement weight must be positive.');
  const settle=()=>{while(rooms.length||pool.length) {
    if(++operations>250000) throw new Error('Generator could not place all rooms. Try another seed or smaller room counts/sizes.');
    if(!rooms.length) make(pool.shift());
    for(let i=0;i<rooms.length;) {
      const r=rooms[i]; if(place(r)) rooms.splice(i,1);
      else {let v=rng.next()*total,d=0;while(d<3&&v>=weights[d]) v-=weights[d++];r.x+=DIR[d][0];r.y+=DIR[d][1];i++;}
    }
  }};
  settle();
  // Mission: the character on a tile with floor all around, three more pots, and the locked chamber.
  const who=missionOf(g,depth);
  if(who?.wants) for(let tries=0;tries<2048;tries++) {
    const x=1+rng.int(126),y=1+rng.int(30);let open=true;
    for(let dy=-1;dy<2;dy++) for(let dx=-1;dx<2;dx++) open=open&&floorTile(at(x+dx,y+dy));
    if(!open) continue;
    set(x,y,code(npcId(g)));
    if(who.wants==='smash'||who.wants==='junk')for(let i=0;i<3;) if(onFloor(rng.int(128),rng.int(32),pot())) i++;
    if((g.visitors||[]).some(c=>c.floor===depth))for(let more=0;more<2048&&!visitorAt;more++) {
      const x=1+rng.int(126),y=1+rng.int(30);let open=true;
      for(let dy=-1;dy<2;dy++) for(let dx=-1;dx<2;dx++) open=open&&floorTile(at(x+dx,y+dy));
      if(open){set(x,y,code(npcId(g)));visitorAt=[x,y];}
    }
    if(who.wants==='names')for(const grave of [1,2,3])for(let more=0;more<2048;more++) {   // the gravestones
      const x=1+rng.int(126),y=1+rng.int(30);let open=true;
      for(let dy=-1;dy<2;dy++) for(let dx=-1;dx<2;dx++) open=open&&floorTile(at(x+dx,y+dy));
      if(open){set(x,y,g.monsters.find(m=>m.role==='grave').code);break;}
    }
    else {pool.push('vault');settle();}      // (the key of the names fits upstairs)
    if((g.second_vaults||[]).includes(depth)){pool.push('vault');settle();}
    break;
  }
  function fill(target,c) {
    let attempts=0;
    while(placed<=target && ++attempts<100000) placeMob(rng.int(128),rng.int(32),c);
    if(placed<=target) throw new Error('Monster budget exceeds available floor space (or no eligible monsters).');
  }
  if(mobs.length) fill(g.budget[depth-1]||0);
  if(g.monsters[p.mimic_id-1]?.enabled!==false)fill(placed+(g.mimic_offset[depth-1]||0),code(p.mimic_id));
  return {visitorAt,vaults,name:`Generated floor ${depth}`,tiles:Array.from({length:32},(_,y)=>Array.from(map.slice(y*128,y*128+128),n=>n.toString(16).padStart(2,'0')).join(''))};
}
// Easy, medium and hard: medium is the game as its data says, the others change some numbers of it.
function difficulty(g,n) {
  const d=g.difficulties?.[n];if(!d)return g;
  if(d.crowd)g.budget=g.budget.map(b=>Math.floor((b*(100+d.crowd)+50)/100));
  if(d.boss_hp)g.monsters[g.params.boss_id-1].hp=d.boss_hp;
  for(const k of ['boss_near_atk','boss_heal'])if(k in d)g.params[k]=d[k];
  g.rest=d.rest||0;return g;
}
class Game {
  constructor(data, {seed=1,depth=1,level=1}={}) {
    this.g=difficulty(copy(data),level);this.difficulty=level;this.p=this.g.params;this.rng=new Random(seed);this.seed=seed;
    this.depth=depth;this.turn=0;this.uid=0;this.messages=[];this.events=[];this.inventory=Array(8).fill(null);this.tried=new Set();this.blind=0;this.left=null;this.carried=false;
    this.hero=this.makeEntity(1,0,0);this.hero.level=1;this.hero.xp=0;this.hero.weapon=null;
    this.state='playing';
    for(const id of this.g.start_items) {const item=this.makeItem(id);if(item)this.giveItem(item,true);}
    this.newFloor();
  }
  get level() {return levelOf(this.g,this.depth);}
  say(message) {this.messages.push({turn:this.turn,message});if(this.messages.length>100)this.messages.shift();this.events.push({type:'message',message});}
  text(key,fallback='') {return this.g.texts[key]??fallback;}
  has(e,a) {return e.abilities.includes(a);}
  makeEntity(id,x,y) {
    const m=this.g.monsters[id-1];if(!m)throw new Error(`Missing entity ${id}`);
    return {...copy(m),id,uid:++this.uid,x,y,oldX:x,oldY:y,maxHp:m.hp,poison:0,confusion:0,paralysis:0,logic:m.prop?'prop':'wait',dir:1,
      walkable:id===13,used:false,trap:id===13,hasitem:this.rng.chance(m.itemchance/10),special:false,slow:false,cooldown:0,frame:0};
  }
  tile(x,y) {return x<0||x>127||y<0||y>31?0:this.map[y*128+x];}
  entity(x,y,mob=false) {return this.entities.find(e=>e.hp>0&&e.x===x&&e.y===y&&(!mob||!e.prop));}
  walkable(x,y,los=false) {
    if(x<0||x>127||y<0||y>31)return false;
    if((this.g.flags[this.tile(x,y)]||0)&(los?2:1))return false;
    if(los)return !this.entities.some(e=>e.hp>0&&e.x===x&&e.y===y&&[7,8,10,12].includes(e.id));
    return !this.entities.some(e=>e.hp>0&&e.x===x&&e.y===y&&!e.walkable);
  }
  los(a,b,sight) {
    if(dist(a,b)>sight*sight)return false;if(dist(a,b)===1)return true;
    let x=a.x,y=a.y,dx=Math.abs(b.x-x),dy=Math.abs(b.y-y),sx=x<b.x?1:-1,sy=y<b.y?1:-1,err=dx-dy,first=true;
    while(x!==b.x||y!==b.y) {
      if(!first&&!this.walkable(x,y,true))return false;first=false;const e=err*2;
      if(e>-dy){err-=dy;x+=sx;}if(e<dx){err+=dx;y+=sy;}
    }return true;
  }
  // The floor left last is remembered as it is: the stairs up lead back to it, and down again.
  swapFloor(depth) {
    const kept=['map','fog','entities','mission','visitor','rawFloor','droppedEntities','vaults','stairs'];
    const now={depth:this.depth,x:this.hero.x,y:this.hero.y},there=this.left;
    for(const k of kept)now[k]=this[k];
    now.entities=now.entities.filter(e=>e!==this.hero);this.left=now;this.depth=depth;
    if(there?.depth!==depth) {
      this.carried=false;this.newFloor();
      const h=this.hero;if(this.g.rest)h.hp=Math.min(h.maxHp,h.hp+Math.floor(h.maxHp/this.g.rest));    // a rest on every new floor
      return;
    }
    for(const k of kept)this[k]=there[k];
    const h=this.hero;h.x=h.oldX=there.x;h.y=h.oldY=there.y;this.entities.push(h);this.stairs=[h.x,h.y];this.trail=[h.x,h.y];
    if(this.carried&&this.mission&&this.vaults.length>1){this.carried=false;this.mission.key2=true;}
    this.updateFog();this.say(`${this.text('s_floor','Floor ')}${this.depth}`);
  }
  newFloor() {
    const raw=generate(this.g,this.depth,this.rng);this.rawFloor=copy(raw);this.droppedEntities=0;
    this.map=raw.tiles.flatMap(r=>r.match(/../g).map(s=>parseInt(s,16)));this.fog=new Uint8Array(4096).fill(2);
    const wall=(x,y)=>(this.g.flags[this.tile(x,y)]||0)&128;
    for(let x=0;x<128;x++)for(let y=0;y<32;y++)if(this.tile(x,y)===48) {
      this.map[y*128+x]=48+(wall(x-1,y)?2:0)+(wall(x+1,y)?4:0)+(wall(x,y-1)?1:0)+(wall(x,y+1)?8:0);
    }
    this.entities=[];let starts=0;
    for(let x=0;x<128;x++)for(let y=0;y<32;y++) {
      const t=this.tile(x,y);
      if(t===this.p.tile_start) {this.hero.x=x;this.hero.y=y;this.hero.oldX=x;this.hero.oldY=y;this.entities.push(this.hero);starts++;}
      else {const i=this.g.monsters.findIndex(m=>m.code===t);if(i>=0) {if(this.g.monsters[i].enabled===false&&i+1!==this.p.boss_id){this.map[y*128+x]=1;continue;}if(i===0)throw new Error('Use the start tile, not a hero entity code, in custom maps.');if(this.entities.filter(e=>e!==this.hero).length>=223){this.droppedEntities=(this.droppedEntities||0)+1;continue;}this.entities.push(this.makeEntity(i+1,x,y));this.map[y*128+x]=1;}}
    }
    if(starts!==1)throw new Error('A playable floor needs exactly one start tile.');
    if(this.droppedEntities)this.say('Entity capacity reached: excess map codes remain as tiles, as in VBXE.');
    for(let x=0;x<128;x++)for(let y=0;y<31;y++)if(wall(x,y)) {
      const i=(y+1)*128+x,v=this.map[i];if(v===1)this.map[i]=2;else if(!v)this.map[i]=3;
      else if(v>=32&&v<=42&&(v&3)!==3)this.map[i]=v|3;
    }
    this.updateFog();this.say(`${this.text('s_floor','Floor ')}${this.depth}`);
    const who=this.g.npcs?.length?missionOf(this.g,this.depth):null,at=raw.visitorAt,guest=at&&this.entities.find(e=>e.x===at[0]&&e.y===at[1]&&e.role==='npc');
    this.vaults=raw.vaults||[];this.stairs=[this.hero.x,this.hero.y];this.trail=[this.hero.x,this.hero.y];
    this.visitor=guest?{n:this.g.visitors.findIndex(c=>c.floor===this.depth)+1,state:'new'}:null;if(guest)guest.visitor=true;
    const there=this.entities.some(e=>e.id===npcId(this.g)&&!e.visitor);
    const npc=there?who?.wants?who:this.g.npcs?.[0]:null;
    this.mission=npc?{npc,n:this.g.npcs.indexOf(npc)+1,state:'new',left:npc.count,key:false,key2:false,blessed:0,riddle:0,race:0,patience:0}:null;
    if(this.mission&&npc.riddles?.length)this.mission.riddle=this.rng.int(3);
    this.entities.filter(e=>e.role==='grave').forEach((e,i)=>{e.grave=i%3+1;});
    if(who&&!who.wants)this.talk(this.g.npcs.indexOf(who)+1,'ask');
  }
  // Missions (src/quest.asm): verses with a portrait, a rhyme has three answers.
  talk(n,part) {
    const w=this.g.windows,wants=this.g.npcs[n-1].wants,riddle=part==='ask'&&['heads','names'].includes(wants);
    const lines=riddle?w[`ml_${wants}${this.mission.riddle+1}`]:w[`ml_npc${n}_${part}`];if(!lines?.length)return;
    this.modal=lines;this.face=faceOf(n);this.asking='mission';this.answer=0;
    this.answers=riddle?w[`ml_${wants}_opt`]:part==='ask'&&wants==='rhyme'?w[`ml_npc${n}_opt`]:null;
  }
  // The answer of the open question, 0..2.
  rightAnswer() {
    if(this.asking==='stairs')return this.carried&&this.mission?.npc.wants==='names'?1:0;
    const m=this.mission;return (m.npc.riddles?.length?m.npc.riddles[m.riddle]:m.npc.answer)-1;
  }
  // Visitors trade once: junk for food, a name for food and a turn, a turnip for a spare pan.
  visitorGift() {
    const v=this.visitor,c=v&&this.g.visitors[v.n-1];if(!v||v.state==='paid'||c.takes==='lead')return null;
    if(c.takes==='weapon'){const pay=this.inventory.findLast(it=>it&&it.type===1&&it!==this.hero.weapon);return pay?{pay}:null;}
    const secret=it=>it&&!it.identified,unknown=v.n===2?this.inventory.findLast(it=>secret(it)&&it.type!==0)??this.inventory.find(secret):null;if(v.n===2&&!unknown)return null;
    const pay=v.n===3?this.inventory.findLast(it=>it&&it.id===15&&it!==this.hero.weapon):this.inventory.findLast(it=>it&&it.type===0&&it!==unknown);
    return pay?{pay,unknown,gives:c.gives}:null;
  }
  visit() {
    const v=this.visitor,show=part=>{this.modal=this.g.windows[`ml_vis${v.n}_${part}`];this.face=visitorFace(v.n);this.answers=null;};
    if(v.state==='paid'){show('thx');return false;}
    const wants=this.g.visitors[v.n-1].takes;
    if(wants==='lead'){v.state='asked';for(const e of this.entities)if(e.visitor){e.walkable=true;e.hp=e.maxHp=5;}show('ask');return false;}   // she follows from now on
    if(wants==='weapon') {
      const it=v.state==='asked'?this.inventory.findLast(it=>it&&it.type===1&&it!==this.hero.weapon):null;
      v.state=it?'paid':'asked';if(it){this.discard(it);if(this.mission)this.mission.key2=true;}
      show(it?'thx':'ask');return false;
    }
    const deal=v.state==='asked'?this.visitorGift():null;
    v.state='asked';if(!deal){show('ask');return false;}
    this.discard(deal.pay);v.state='paid';let it=deal.unknown;
    if(deal.gives){it=this.makeItem(deal.gives);this.giveItem(it,true);}
    it.identified=true;this.say(this.itemName(it));show('thx');return v.n===2;
  }
  // SPACE: the monsters in sight, from the top of the screen down, and the lines about one of them.
  visibleMonsters() {
    const h=this.hero,mimic=this.p.mimic_id;
    return this.entities.filter(e=>e!==h&&!e.prop&&e.hp>0&&this.fog[e.y*128+e.x]===0&&!(e.id===mimic&&e.logic==='wait')
      &&!(this.has(e,'invisible')&&((e.x-h.x)**2+(e.y-h.y)**2)>2)).sort((a,b)=>a.y-b.y||a.x-b.x||a.uid-b.uid);
  }
  nextMonster(last) {const list=this.visibleMonsters();return list[(list.indexOf(last)+1)%list.length]||null;}
  monsterLines(e) {
    const tricks=e.abilities.length?e.abilities:['none'];
    return [e.name,`${this.text('s_look_hp')}${e.hp}/${e.maxHp}${this.text('s_look_atk')}${e.atk}`,...tricks.map(a=>this.text('ab_'+a))];
  }
  closeModal() {this.modal=null;this.picture=0;this.face=0;this.answers=null;}
  // Monster id appears anywhere out of sight, but not in the locked chamber.
  letLoose(id) {
    const open=this.openTiles(),spots=[...open].filter(n=>this.fog[n]!==0&&!this.entity(n&127,n>>7)&&floorTile(this.map[n]));
    if(!spots.length){this.runEffect('monster',null,id);return;}
    const n=this.rng.pick(spots);this.entities.push(this.makeEntity(id,n&127,n>>7));
  }
  // The chamber (1 or 2) whose key opens the gate at x, y; 0 while the hero has none.
  fits(x,y) {
    const m=this.mission,near=i=>this.vaults?.[i]&&Math.max(Math.abs(this.vaults[i][0]-x),Math.abs(this.vaults[i][1]-y))<=2;
    return m?.key&&(near(0)||!near(1))?1:m?.key2&&near(1)?2:0;
  }
  // Tiles the hero can walk to without a key.
  openTiles() {
    const h=this.hero,seen=new Set([h.y*128+h.x]);
    for(const n of seen)for(const [dx,dy] of DIR){
      const x=(n&127)+dx,y=(n>>7)+dy,m=y*128+x;if(x<0||x>127||y<0||y>31||seen.has(m)||(this.g.flags[this.map[m]]||0)&1)continue;
      if(this.entities.some(e=>e.hp>0&&e.x===x&&e.y===y&&(e.id===10||e.id===12)))continue;
      seen.add(m);
    }
    return seen;
  }
  tick(kind) {
    const m=this.mission;if(!m||m.npc.wants!==kind||m.left<1)return;
    if(--m.left===0&&m.state==='asked')this.say(this.text('s_q_ready'));
  }
  meet() {
    const m=this.mission;if(!m)return;
    const first=m.state==='new',wants=m.npc.wants;if(first)m.state='asked';
    if(m.state==='paid'){this.talk(m.n,'thx');return;}
    if(wants==='race') {
      if(m.race===2){m.race=0;this.pay();return;}
      const gate=this.entities.filter(e=>e.id===10||e.id===12).map(e=>Math.abs(e.x-this.hero.x)+Math.abs(e.y-this.hero.y));
      m.race=1;m.left=Math.min(250,m.npc.count+4*Math.max(0,...gate)+m.patience);
    }
    else if(wants==='thief') {                // the character runs away as a monster
      const e=this.entities.find(e=>e.role==='npc'&&!e.visitor);
      if(e){this.entities.splice(this.entities.indexOf(e),1);this.entities.push(this.makeEntity(this.g.monsters.findIndex(m=>m.role==='thief')+1,e.x,e.y));}
    }
    else if(wants==='smash'||wants==='slay'){if(!first&&(m.left===0||this.nothingLeft(wants))){this.pay();return;}}
    else if(wants==='fetch') {        // a thing that a monster has swallowed
      const it=this.inventory.find(i=>i&&this.g.items[i.id-1].found==='fetch');
      if(it&&!first){this.discard(it);this.pay();return;}
      if(!this.entities.some(e=>e.role==='fetch'&&e.hp>0))this.letLoose(this.g.monsters.findIndex(e=>e.role==='fetch')+1);
    }
    else if(wants==='junk'||wants==='food') {
      const it=first?null:this.inventory.find(i=>i&&i.type===(wants==='junk'?2:0));
      if(it){this.discard(it);this.pay();return;}
      if(!first&&this.nothingLeft(wants)){this.pay();return;}
    }
    this.talk(m.n,'ask');
  }
  // nothing to kill or to open is left outside the locked chambers (qb_none in src/people.asm)
  nothingLeft(wants) {
    return wants!=='smash'&&!this.entities.some(e=>e!==this.hero&&e.hp>0&&!this.vaults.some(v=>Math.max(Math.abs(v[0]-e.x),Math.abs(v[1]-e.y))<=2)
      &&(wants==='slay'?!e.prop:!e.used&&[4,6,18,21,56,57,58,59,60].includes(e.id)));
  }
  pickAnswer() {
    const m=this.mission,right=this.answer===this.rightAnswer(),stairs=this.asking==='stairs';
    if(stairs){const up=this.answer===1;this.closeModal();if(up)this.swapFloor(this.depth-1);return;}
    this.closeModal();
    if(right)this.pay();else if(m.npc.riddles?.length) {      // another riddle next time
      m.riddle=(m.riddle+1)%3;this.say(this.text(`s_${m.npc.wants}_no`));
      if(m.npc.wants==='heads')this.runEffect('monster',null,this.p.pot_mob_b);else this.hero.confusion=4;
    } else {this.hero.confusion=4;this.say(this.text('s_q_wrong'));}
  }
  pay() {const m=this.mission;m.state='paid';if(m.npc.wants==='names')this.carried=true;else m.key=true;this.talk(m.n,'thx');if(m.npc.gift)this.runEffect(m.npc.gift);}
  // After the monsters: the counted steps, the thief, the moth on the hero's heels.
  errands() {
    const h=this.hero,m=this.mission,moved=this.trail[0]!==h.x||this.trail[1]!==h.y;
    if(m?.race&&--m.left<=0){m.race=0;m.patience=Math.min(200,m.patience+25);this.say(this.text('s_race_no'));}
    if(m?.npc.wants==='thief'&&m.state==='asked'&&!this.entities.some(e=>e.role==='thief'&&e.hp>0))this.pay();
    const moth=this.moth();
    if(moth&&this.visitor.state==='asked') {
      const [x,y]=this.trail;
      if(moved&&this.walkable(x,y)){moth.oldX=moth.x;moth.oldY=moth.y;moth.x=x;moth.y=y;}
      if(this.entities.some(e=>!e.prop&&e!==h&&e.hp>0&&e.logic==='chase'&&dist(e,moth)===1)&&this.hp(moth,-1)){this.visitor.state='paid';this.say(this.text('s_moth_no'));}
    }
    this.trail=[h.x,h.y];
  }
  moth() {return this.visitor&&this.g.visitors[this.visitor.n-1].takes==='lead'?this.entities.find(e=>e.visitor&&e.hp>0):null;}
  updateFog() {
    const sight=this.blind?this.p.blind_sight:this.hero.sight;
    for(let i=0;i<4096;i++)if(this.fog[i]===0)this.fog[i]=1;
    for(let y=Math.max(0,this.hero.y-sight-1);y<=Math.min(31,this.hero.y+sight+1);y++)for(let x=Math.max(0,this.hero.x-sight-1);x<=Math.min(127,this.hero.x+sight+1);x++) {
      if(this.los(this.hero,{x,y},sight))this.fog[y*128+x]=0;
    }
  }
  damage(e) {return e.atk+(e.weapon?.atk||0);}
  hp(e,amount,source) {
    e.hp=Math.max(0,Math.min(e.maxHp,e.hp+amount));
    if(amount) this.events.push({type:'hit',uid:e.uid,x:e.x,y:e.y,amount});
    if(e===this.hero&&e.hp<=0) {this.state='dead';this.killer=source?.name||'poison';this.say(`${this.text('s_killedby','Killed by ')}${this.killer} ${this.text('s_onfloor','on floor ')}${this.depth}.`);}
    return e.hp===0;
  }
  status(e) {
    if(e.poison>0) {e.poison--;this.hp(e,-1,{name:this.text('s_poison','poison')});}
    if(e.paralysis>0)e.paralysis--;if(e.confusion>0)e.confusion--;
  }
  gainXp(n) {
    const a=this.hero;a.xp+=n;
    while(a.level+1<this.g.xp_req.length&&a.xp>=this.g.xp_req[a.level+1]) {
      a.level++;a.atk+=this.p.lvl_atk;a.maxHp+=this.p.lvl_hp;a.hp=a.maxHp;this.say(`${this.text('s_lvlup','Level up')} ${a.level}! ${this.g.language==='pl'?'Zdrowie odnowione.':'HP restored.'}`);
    }
  }
  attack(a,d) {
    const killed=this.hp(d,-this.damage(a),a);
    this.say(`${a.name} → ${d.name}: ${this.damage(a)} damage.`);
    if(killed&&a===this.hero) {
      if(d.role!=='fetch'){this.gainXp(1);this.tick('slay');}   // (it can come back)
      else this.giveItem(this.makeItem(this.g.items.findIndex(it=>it.found==='fetch')+1));
      if(this.has(d,'treasure')) {
        const pool=this.g.items.map((it,i)=>({it,id:i+1})).filter(v=>v.it.found==='pot');
        const item=this.makeItem(this.rng.pick(pool)?.id,3);if(item){item.identified=true;this.giveItem(item);}
      } else if(this.has(d,'boss')) {this.state='won';this.say(`${d.name}: ${this.g.windows.ml_win[0]}`);}
    }
    const w=a.weapon;
    if(w) {
      if(w.status===2)d.poison+=3;
      else if(w.status===3&&this.rng.chance(.5)&&!this.has(d,'boss')) {d.confusion+=5;d.logic='confused';}
      else if(w.status===4&&this.rng.chance(.3)&&!this.has(d,'boss')) {d.paralysis+=2;d.logic='paralyzed';}
      else if(w.status===5&&this.rng.chance(.3))this.hp(a,1,a);
      if(w.trait===2&&--w.atk<=0) {this.say(w.name+this.text('s_a_shattered',' shattered!'));w.trait=1;this.discard(w);}
    }
    return true;
  }
  move(e,dx,dy) {
    e.dir=dx<0?-1:dx>0?1:e.dir;const x=e.x+dx,y=e.y+dy;
    if(this.walkable(x,y)) {e.oldX=e.x;e.oldY=e.y;e.x=x;e.y=y;e.frame=0;this.events.push({type:'move',uid:e.uid});return true;}
    if(e===this.hero)return this.interact(x,y);return false;
  }
  act(direction) {
    if(this.state!=='playing'||this.modal)return false;
    this.events=[];for(const e of this.entities){e.oldX=e.x;e.oldY=e.y;}const h=this.hero;
    let spent=false;
    if(h.paralysis>0)spent=true;
    else {if(h.confusion>0)direction=this.rng.int(4);if(direction>=0&&direction<4)spent=this.move(h,...DIR[direction]);else if(direction===4)spent=true;}
    if(spent)this.finishTurn();return spent;
  }
  finishTurn() {
    this.turn++;
    if(this.state!=='playing')return;
    if(this.tile(this.hero.x,this.hero.y)===this.p.tile_exit) {
      if(this.depth<this.p.last_floor) {
        if(this.stairs?.[0]===this.hero.x&&this.stairs[1]===this.hero.y)this.stay=true;    // (came up here and has not moved)
        else {
          const moth=this.moth(),n=this.visitor?.n,safe=moth&&this.visitor.state==='asked'&&dist(moth,this.hero)<=2;
          if(safe){this.visitor.state='paid';this.entities.splice(this.entities.indexOf(moth),1);this.hero.maxHp+=2;this.hero.hp+=2;}
          this.swapFloor(this.depth+1);if(safe){this.modal=this.g.windows[`ml_vis${n}_thx`];this.face=visitorFace(n);this.answers=null;}
          return;
        }
      }else this.say(this.g.language==='pl'?'Pokonaj bossa, by wygrać.':'Defeat the boss to win.');
      if(!this.stay)return;this.stay=false;
    }
    if(this.stairs&&(this.stairs[0]!==this.hero.x||this.stairs[1]!==this.hero.y)) {
      this.stairs=null;
    }
    if(!this.stairs&&this.tile(this.hero.x,this.hero.y)===this.p.tile_start&&this.left?.depth===this.depth-1) {
      this.stairs=[this.hero.x,this.hero.y];this.asking='stairs';this.answer=0;this.face=0;
      this.modal=this.g.windows.ml_stairs;this.answers=this.g.windows.ml_stairs_opt;
    }
    for(const e of [...this.entities]) {
      if(e===this.hero||e.prop||e.hp<=0)continue;this.status(e);if(e.hp>0)this.ai(e);if(this.state!=='playing')break;
    }
    if(this.state==='playing')for(const e of this.entities)if(e.hp>0&&e.trap&&!e.used) {
      const target=this.entity(e.x,e.y,true);if(target){this.hp(target,-e.atk,e);e.used=true;e.anim--;}
    }
    if(this.state==='playing')this.errands();
    if(this.state==='playing')this.status(this.hero);
    if(this.blind>0)this.blind--;
    this.entities=this.entities.filter(e=>e.hp>0||e===this.hero);
    this.entities.sort((a,b)=>a.y-b.y);this.updateFog();
  }
  ai(e) {
    const h=this.hero,has=a=>this.has(e,a);
    if(e.logic==='paralyzed') {if(e.paralysis===0){e.logic='chase';this.awaken(e);}return;}
    if(e.logic==='confused') {
      const options=DIR.filter(([dx,dy])=>floorTile(this.tile(e.x+dx,e.y+dy)));if(options.length)this.move(e,...this.rng.pick(options));
      if(!e.confusion)e.logic='chase';return;
    }
    if(e.logic==='wait'){this.awaken(e);return;}
    if(e.logic==='flee'){this.flee(e);return;}
    let see=this.los(e,h,e.sight);
    if(see||has('hunter')){e.gx=h.x;e.gy=h.y;see=true;}
    if(has('summon')) {
      if(!this.los(e,h,e.sight)){e.logic='wait';return;}
      if(e.cooldown){e.cooldown--;this.flee(e);e.logic='chase';return;}
      const spot=DIR.map(([dx,dy])=>[e.x+dx,e.y+dy]).find(([x,y])=>this.walkable(x,y));
      if(spot){if(this.entities.length<224&&this.g.monsters[this.p.summon_id-1]?.enabled!==false)this.entities.push(this.makeEntity(this.p.summon_id,...spot));e.cooldown=this.p.summon_wait;}return;
    }
    const aligned=e.x===h.x||e.y===h.y;
    if(see&&aligned&&dist(e,h)<=e.range*e.range) {
      if(has('boss')) {e.atk=dist(e,h)===1?this.p.boss_near_atk:this.p.boss_far_atk;if(dist(e,h)===1)this.hp(e,this.p.boss_heal,e);}
      let special=false;
      if(!e.special) {
        if(has('stun')){h.paralysis=Math.max(h.paralysis,this.p.stun_turns);special=true;}
        else if(has('curse')){this.fog.fill(2);this.updateFog();special=true;}
        else if(has('steal_item')) {const item=this.rng.pick(this.inventory.filter(it=>it&&it!==h.weapon));if(item)this.discard(item);special=true;}
        else if(has('steal_weapon')&&h.weapon) {const w=h.weapon;w.trait=1;this.discard(w);special=true;}
        if(special){e.special=true;this.say(`${e.name} uses ${e.abilities.filter(a=>['stun','curse','steal_item','steal_weapon'].includes(a)).join(', ')}.`);}
      }
      if(!special){this.attack(e,h);if(has('vampire')&&this.rng.chance(this.p.vampire_chance))this.hp(e,e.atk,e);if(has('blind'))this.blind=this.p.blind_turns;}
      if(has('poison'))h.poison+=this.p.poison_turns;
      if(has('paralyze')&&this.rng.chance(this.p.paralyze_chance))h.paralysis=this.p.paralyze_turns;
      if(e.range>1&&has('bolt')&&(!has('boss')||dist(e,h)>1)){h.confusion+=this.p.confuse_turns;this.events.push({type:'bolt',x:e.x,y:e.y,tx:h.x,ty:h.y});}
      if(has('blink')&&e.hp>0)this.blink(e);
      return;
    }
    if(has('still'))return;
    if(has('slow')){e.slow=!e.slow;if(!e.slow)return;}
    if(has('pounce')&&see&&aligned) {
      const dx=Math.sign(h.x-e.x),dy=Math.sign(h.y-e.y);let x=e.x,y=e.y,n=0;
      while(n<9&&!(x+dx===h.x&&y+dy===h.y)&&this.walkable(x+dx,y+dy)){x+=dx;y+=dy;n++;}
      if(n>=2&&n<9&&x+dx===h.x&&y+dy===h.y){e.oldX=e.x;e.oldY=e.y;e.x=x;e.y=y;return;}
    }
    let best=Infinity,dir=this.rng.int(4);
    for(let i=0;i<4;i++){const [dx,dy]=DIR[i],pos={x:e.x+dx,y:e.y+dy};if(this.walkable(pos.x,pos.y)){const d=dist(pos,{x:e.gx,y:e.gy});if(d<best){best=d;dir=i;}}}
    this.move(e,...DIR[dir]);if(e.x===e.gx&&e.y===e.gy&&!has('hunter'))e.logic='wait';
  }
  awaken(e) {
    if(this.has(e,'hunter')||this.los(e,this.hero,e.sight)) {e.gx=this.hero.x;e.gy=this.hero.y;e.logic=this.has(e,'flee')?'flee':'chase';this.events.push({type:'notice',x:e.x,y:e.y});}
  }
  flee(e) {
    if(this.has(e,'slow')){e.slow=!e.slow;if(!e.slow)return;}
    let best=0,dir=-1;for(let i=0;i<4;i++){const [dx,dy]=DIR[i],pos={x:e.x+dx,y:e.y+dy};if(this.walkable(pos.x,pos.y)&&dist(pos,this.hero)>best){best=dist(pos,this.hero);dir=i;}}
    if(dir>=0)this.move(e,...DIR[dir]);if(dist(e,this.hero)>e.sight**2)e.logic='wait';
  }
  blink(e) {
    for(let n=0;n<256;n++){const x=e.x+this.rng.int(7)-3,y=e.y+this.rng.int(7)-3;if(floorTile(this.tile(x,y))&&this.walkable(x,y)){e.oldX=e.x=x;e.oldY=e.y=y;e.logic='chase';this.events.push({type:'blink',x,y});return;}}
  }
  makeItem(id,trait) {
    const data=this.g.items[id-1];if(!data)return null;
    const it={...copy(data),id,atk:Math.floor(data.atk+this.rng.next()*.2*data.atk),trait:1,status:1,identified:this.level<=this.p.ident_upto||this.rng.chance(this.p.ident_chance)};
    if(it.type===2){it.identified=true;return it;}
    if(!trait){if(this.rng.chance(this.p.bless_chance)&&this.level>=this.p.bless_from)trait=3;else if(this.rng.chance(this.p.curse_chance)&&this.level>=this.p.curse_from)trait=2;}
    if(trait===3){it.trait=3;for(const k of ['heal','hpmax','atk'])if(it[k]>0)it[k]+=1+Math.floor(it[k]*this.rng.next()*.5);}
    else if(trait===2){it.trait=2;it.heal=it.hpmax=0;}
    if(this.level>=this.p.enchant_from&&it.type===1&&this.rng.chance(it.trait===2?this.p.enchant_cursed:this.p.enchant_other))this.enchant(it);
    return it;
  }
  enchant(it) {it.status=this.rng.int(4)+2;it.atk=Math.floor(it.atk*.7);}
  itemName(it) {return it.identified?this.text('tr_'+it.trait)+it.name+this.text('st_'+it.status):this.text('s_mysterious','mysterious ')+it.name;}
  giveItem(it,silent=false) {const slot=this.inventory.indexOf(null);if(slot<0){this.say(this.text('s_a_carry','Backpack full.'));return false;}this.inventory[slot]=it;if(!silent)this.say(this.itemName(it));return true;}
  unequip() {const w=this.hero.weapon;if(!w)return true;if(w.trait===2){this.say(w.name+this.text('s_a_stuck',' is stuck!'));return false;}this.hero.maxHp-=w.hpmax;this.hero.weapon=null;return true;}
  discard(it) {if(it===this.hero.weapon&&!this.unequip())return false;const i=this.inventory.indexOf(it);if(i>=0)this.inventory[i]=null;return true;}
  itemAction(slot,action) {
    if(this.state!=='playing'||this.modal)return false;
    const it=this.inventory[slot];if(!it)return false;this.events=[];for(const e of this.entities){e.oldX=e.x;e.oldY=e.y;}
    if(action==='discard')return this.discard(it);
    if(action==='unequip')return this.unequip();
    if(it.type===1){if(this.unequip()){this.hero.weapon=it;it.identified=true;return true;}return false;}
    if(it.type===2){this.useJunk(it);this.finishTurn();return true;}
    const h=this.hero;h.maxHp+=it.hpmax;let heal=it.heal;
    if(it.trait===2){const r=this.rng.next();if(r<.2)heal=5;else if(r<.4){h.poison+=3;this.say(this.text('s_a_poison'));}else if(r<.6){h.confusion+=4;this.say(this.text('s_a_dizzy'));}else if(r<.8){h.paralysis+=3;this.say(this.text('s_a_glup'));}else{heal=-1;this.say(this.text('s_a_rotten'));}}
    this.hp(h,heal,it);this.discard(it);this.finishTurn();return true;
  }
  // Junk (type 2) is used up; one of its four effects happens (src/fluff.asm).
  useJunk(it) {
    this.discard(it);this.runEffect(this.rng.pick(it.fx?.length?it.fx:['nothing']),it);
  }
  // One effect; without a junk item it is a gift and says nothing.
  runEffect(effect,it=null,mob=this.p.pot_mob_a) {
    const h=this.hero;
    const run={
      nothing:()=>true,heal:()=>{this.hp(h,3,it);},hurt:()=>{this.hp(h,-1,it);},poison:()=>{h.poison+=3;},dizzy:()=>{h.confusion=4;},
      freeze:()=>{h.paralysis=3;},blind:()=>{this.blind=this.p.blind_turns;},forget:()=>{this.fog.fill(2);this.updateFog();},
      xp:()=>this.gainXp(2),maxhp:()=>{h.maxHp++;h.hp++;},
      hop:()=>{const logic=h.logic;this.blink(h);h.logic=logic;this.updateFog();},
      monster:()=>{const id=mob;if(this.g.monsters[id-1]?.enabled===false||this.entities.length>=224)return false;
        for(const [dx,dy] of DIR)if(this.walkable(h.x+dx,h.y+dy)){this.entities.push(this.makeEntity(id,h.x+dx,h.y+dy));return true;}return false;},
      food:()=>{const id=this.lootId('pot');if(!id)return false;this.giveItem(this.makeItem(id),true);return true;},
    }[effect];
    if(!run||run()===false)effect='nothing';
    if(!it)return;
    const line=effect==='nothing'?it.line||'...':this.text(`fx_${effect}_${1+this.rng.int(2)}`,effect);
    this.say(line.replace('|',' '));
  }
  // The collector's floor: every empty box holds junk until there is one to give away.
  wantsJunk() {const m=this.mission;return m?.npc.wants==='junk'&&m.state!=='paid'&&!this.inventory.some(it=>it?.type===2);}
  lootId(found) {return this.rng.pick(this.g.items.map((it,i)=>({it,id:i+1})).filter(v=>v.it.found===found&&v.it.depth<=this.level))?.id;}
  interact(x,y) {
    const mob=this.entity(x,y,true);if(mob)return this.attack(this.hero,mob);
    const e=this.entity(x,y);if(!e||e.used)return false;
    const h=this.hero;
    if(e.role==='grave'){this.modal=this.g.windows[`ml_grave${e.grave}`];this.face=0;this.answers=null;return false;}
    if(e.role==='npc'){if(h.confusion>0)return true;if(e.role==='npc'&&e.visitor)return this.visit();this.meet();return false;}
    if(e.id===10||e.id===12) {
      const m=this.mission,vault=this.fits(x,y);
      if(!vault) {
        if(m?.race){m.race=2;this.say(this.text('s_race_go')+m.left);}else this.say(this.text('s_q_locked'));
        return false;
      }
      e.hp=0;if(!(m.opened&vault)){m.opened|=vault;m.blessed=3;}return true;
    }
    if([9,20,25].includes(e.id)) {
      if(!this.tried.has(e.id)){this.tried.add(e.id);this.modal=this.g.windows[e.id===9?'ml_altar':e.id===20?'ml_anvil':'ml_well'];this.picture=e.id===9?2:e.id===20?3:1;return false;}
      if(e.id===9){const it=this.rng.pick(this.inventory.filter(v=>v&&!v.identified));if(!it){this.say(this.text('s_a_noident'));return false;}it.identified=true;this.say(this.itemName(it));}
      if(e.id===25){if(!h.weapon||h.weapon.trait!==2){this.say(this.text('s_a_dip'));return false;}h.weapon.trait=1;e.used=true;e.anim=21;this.say(h.weapon.name+this.text('s_a_nocurse'));}
      if(e.id===20) {
        const w=h.weapon;if(!w){this.say(this.text('s_a_equip'));return false;}if(w.trait!==1||w.status!==1){this.say(this.text('s_a_untampered'));return false;}
        const foods=this.inventory.filter(it=>it&&it.type===0&&it.trait===2);if(!foods.length){this.say(this.text('s_a_food'));return false;}
        this.discard(this.rng.pick(foods));if(this.rng.chance(1-.05*w.atk)){this.enchant(w);this.say(this.itemName(w));}else{this.say(w.name+this.text('s_a_shattererd'));this.discard(w);}
      }return true;
    }
    if(e.id===7||e.id===8){e.hp=0;return true;}
    const box=e.container||([4,18,21].includes(e.id)?'pot':null);
    if(box||e.id===5||e.id===6) {
      const found=e.id===5?'chest':e.id===6?'shelves':box;let id;
      if(e.id===5||e.hasitem){const pool=this.g.items.map((it,i)=>({it,id:i+1})).filter(v=>v.it.found===found&&v.it.depth<=this.level);id=this.rng.pick(pool)?.id;}
      else if(e.id!==6&&this.rng.chance(this.p.pot_mob_chance)&&this.entities.length<224){const id=this.rng.chance(this.p.pot_mob_a_chance)?this.p.pot_mob_a:this.p.pot_mob_b;if(this.g.monsters[id-1]?.enabled!==false)this.entities.push(this.makeEntity(id,x,y));}
      else if(this.inventory.includes(null)&&(this.wantsJunk()||this.rng.chance(this.p.junk_chance??0)))id=this.lootId('junk');
      if(id) {
        const m=this.mission,reward=e.id===5&&m?.blessed===3,it=reward?this.makeItem(id,3):this.makeItem(id);if(reward)it.identified=true;
        if(!this.giveItem(it))return false;if(reward)m.blessed=1;
      }
      e.used=true;e.anim--;if(box){e.walkable=true;this.tick('smash');}return true;
    }
    // Levers retain the original port's blocking behavior.
    return true;
  }
}
const api={Game,Random,generate,DIR,floorTile};
if(typeof module!=='undefined'&&module.exports)module.exports=api;else root.LichPlay=api;
})(typeof globalThis!=='undefined'?globalThis:this);

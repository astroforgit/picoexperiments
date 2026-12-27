/* A careful player for tools/balance.cjs.  It knows only what the hero has seen, never
 * waits on the spot (the Atari has no such command) and tries its moves out in its head before
 * a fight: each first step is played on for some turns with other dice, and the best one is taken.
 */
'use strict';
const {Game,DIR}=require('../editor/play-engine.js');
const AHEAD=+process.env.AHEAD||14,DICE=+process.env.DICE||5,NOFOG=new Uint8Array(4096);
const gap=(a,b)=>Math.abs(a.x-b.x)+Math.abs(a.y-b.y);

// one shape for all copies keeps the imagined turns fast
class Copy {constructor(e) {
  this.uid=e.uid;this.id=e.id;this.name=e.name;this.x=e.x;this.y=e.y;this.oldX=e.oldX;this.oldY=e.oldY;this.hp=e.hp;this.maxHp=e.maxHp;this.atk=e.atk;
  this.range=e.range;this.sight=e.sight;this.abilities=e.abilities;this.prop=e.prop;this.role=e.role;this.logic=e.logic;this.gx=e.gx;this.gy=e.gy;
  this.poison=e.poison;this.confusion=e.confusion;this.paralysis=e.paralysis;this.walkable=e.walkable;this.used=e.used;this.trap=e.trap;this.hasitem=e.hasitem;
  this.special=e.special;this.slow=e.slow;this.cooldown=e.cooldown;this.container=e.container;this.visitor=e.visitor;this.anim=e.anim;this.dir=e.dir;this.frame=0;
  this.level=e.level;this.xp=e.xp;this.weapon=null;this.grave=e.grave;
}}
// a copy of the neighbourhood that can be played on without touching the game
function imagine(g,seed) {
  const s=Object.create(Game.prototype),h=g.hero;Object.assign(s,g);delete s.giveItem;
  const items=new Map(g.inventory.filter(Boolean).map(it=>[it,{...it}]));
  s.inventory=g.inventory.map(it=>it&&items.get(it));
  s.entities=(g.close??=g.entities.filter(e=>e===h||e.hp>0&&!(e.prop&&e.walkable&&(e.used||!e.trap)&&!e.visitor)&&Math.abs(e.x-h.x)<10&&Math.abs(e.y-h.y)<10)).map(e=>new Copy(e));
  s.hero=s.entities.find(e=>e.uid===h.uid);s.hero.weapon=h.weapon?items.get(h.weapon):null;
  s.mission=g.mission&&{...g.mission};s.visitor=g.visitor&&{...g.visitor};s.events=[];s.messages=[];s.fog=NOFOG;s.trail=[...g.trail];
  s.say=()=>{};s.updateFog=()=>{};s.swapFloor=()=>{s.state='left';};s.letLoose=()=>{};
  let r=(seed*2654435761)>>>0||1;const next=()=>{r^=r<<13;r>>>=0;r^=r>>>17;r^=r<<5;r>>>=0;return r/4294967296;};
  s.rng={next,int:n=>Math.floor(next()*n),chance:p=>next()<p,pick:a=>a[Math.floor(next()*a.length)]};
  return s;
}
const food=g=>g.inventory.filter(it=>it&&it.type===0&&!(it.identified&&it.trait===2));
const worth=(it,h)=>Math.min(it.heal,h.maxHp)*(it.identified?.6:.35);
function value(s) {
  const h=s.hero;if(s.state==='won')return 1000;if(s.state==='dead')return -500;
  let v=h.hp+food(s).reduce((n,it)=>n+worth(it,h),0)+h.xp*1.5-h.poison;
  if(s.state==='left')return v-4;
  const hit=Math.max(1,s.damage(h));let fight=0;
  for(const e of s.entities)if(e!==h&&!e.prop&&e.hp>0&&e.logic!=='wait')fight+=Math.ceil(e.hp/hit)*Math.max(.7,e.atk)*(s.has(e,'poison')?2:1)*(+process.env.FEAR||.45);
  v-=fight;if(h.hp<=fight)v-=15;return v;
}
function strike(s) {
  const h=s.hero;let best=-1,low=1e9;
  DIR.forEach(([dx,dy],i)=>{const e=s.entity(h.x+dx,h.y+dy,true);if(e&&e.hp<low){low=e.hp;best=i;}});return best;
}
// what the best of the possible first moves is: {step} or {eat}
function think(g,travel,flight,idle) {
  const h=g.hero,moves=[];
  DIR.forEach(([dx,dy],i)=>{const e=g.entity(h.x+dx,h.y+dy);
    if(e&&!e.prop||g.walkable(h.x+dx,h.y+dy)&&!(e?.trap&&!e.used))moves.push({step:i});});
  if(process.env.WAIT)moves.push({step:4});
  if(travel>=0&&!moves.some(m=>m.step===travel))moves.push({step:travel});
  if(h.hp<h.maxHp){const seen=new Set();for(const it of food(g)){if(!seen.has(it.id+'/'+it.identified)){seen.add(it.id+'/'+it.identified);moves.push({eat:g.inventory.indexOf(it)});}}}
  if(flight)moves.push({step:flight[0],flight});
  g.close=null;let best=moves[0],top=-1e9;
  for(const m of moves) {
    let sum=0;
    for(let d=0;d<DICE;d++) {
      const s=imagine(g,h.uid+g.turn*31+d*977+1);
      if(m.eat>=0)s.itemAction(m.eat,'use');else s.act(m.step);
      for(let t=1;t<AHEAD+(m.flight?m.flight.length:0)&&s.state==='playing';t++) {
        if(s.modal){s.modal=null;s.answers=null;}
        if(m.flight&&t<m.flight.length){s.act(m.flight[t]);continue;}
        const hunted=s.entities.some(e=>e!==s.hero&&!e.prop&&e.hp>0&&e.logic!=='wait');if(!hunted)break;
        const hit=strike(s),threat=s.entities.reduce((n,e)=>n+(e!==s.hero&&!e.prop&&e.hp>0&&gap(e,s.hero)<=e.range?e.atk:0),0);
        if(s.hero.hp<=threat){const it=food(s).sort((a,b)=>b.heal-a.heal)[0];if(it&&it.heal>threat){s.itemAction(s.inventory.indexOf(it),'use');continue;}}
        if(hit>=0){s.act(hit);continue;}
        // walk up to those who shoot or keep away, let the others come
        const far=s.entities.filter(e=>e!==s.hero&&!e.prop&&e.hp>0&&e.logic!=='wait'&&(e.range>1||s.has(e,'still')||s.has(e,'summon'))).sort((a,b)=>gap(a,s.hero)-gap(b,s.hero))[0];
        let go=4;if(far){let near=gap(far,s.hero);DIR.forEach(([dx,dy],i)=>{const x=s.hero.x+dx,y=s.hero.y+dy,n=Math.abs(far.x-x)+Math.abs(far.y-y);if(n<near&&s.walkable(x,y)){near=n;go=i;}});}
        // the Atari has no waiting: at an odd distance step up (they arrive, the hero strikes first), at an even one step back
        if(go===4&&!process.env.WAIT) {
          const foe=s.entities.filter(e=>e!==s.hero&&!e.prop&&e.hp>0&&e.logic!=='wait').sort((a,b)=>gap(a,s.hero)-gap(b,s.hero))[0],odd=gap(foe,s.hero)%2===1;
          let top=odd?1e9:-1;DIR.forEach(([dx,dy],i)=>{const x=s.hero.x+dx,y=s.hero.y+dy,n=Math.abs(foe.x-x)+Math.abs(foe.y-y);if(s.walkable(x,y)&&(odd?n<top:n>top)){top=n;go=i;}});
        }
        s.act(go);
      }
      sum+=value(s);
    }
    const v=sum/DICE+(m.step===travel&&!m.flight?.3+Math.max(0,idle-6)*.25:0)-(m.flight?.5:0);if(v>top){top=v;best=m;}
  }
  return best;
}
function play(data,seed,rec) {
  const g=new Game(data,{seed,level:+(process.env.LEVEL??1)}),h=g.hero,last=data.params.last_floor,fetch=it=>data.items[it.id-1].found==='fetch';
  let floor=0,deepest=0,turns=0,skip=new Set(),idle=0,progress='';
  const done=new Map();                       // floor -> its mission, to see at the end which were paid
  const stat=()=>rec[floor-1];
  const start=()=>{
    floor=g.depth;turns=0;idle=0;skip=new Set();if(g.depth<=deepest){rec.back++;return;}
    if(deepest&&process.env.REST)h.hp=Math.min(h.maxHp,h.hp+Math.ceil(h.maxHp*process.env.REST));      // what if every new floor gave some rest
    deepest=g.depth;const s=stat();s.reached++;s.level+=h.level;s.maxHp+=h.maxHp;s.dmg+=g.damage(h);s.bag+=food(g).length;if(g.mission){done.set(floor,g.mission);s.asked++;}
    const mobs=g.entities.filter(e=>!e.prop&&e!==h);s.mobs+=mobs.length;s.mobHp+=mobs.reduce((n,e)=>n+e.hp,0);s.mobAtk+=mobs.reduce((n,e)=>n+e.atk,0);
    s.boxes+=g.entities.filter(e=>e.container||[4,5,6,18,21].includes(e.id)).length;s.chests+=g.entities.filter(e=>e.id===5).length;
  };
  const give=g.giveItem.bind(g);
  g.giveItem=(it,silent)=>{const ok=give(it,silent);if(ok&&floor){const s=stat();if(it.type===0){s.food++;s.heal+=it.heal;s.hpmax+=it.hpmax;}else if(it.type===1)s.weapons++;else s.junk++;}return ok;};
  for(let guard=0;guard<30000&&g.state==='playing';guard++) {
    if(g.depth!==floor)start();
    if(g.modal){if(g.answers){g.answer=g.rightAnswer();g.pickAnswer();}else g.closeModal();continue;}
    const m=g.mission,slot=f=>g.inventory.findIndex(it=>it&&f(it)),hunters=g.entities.filter(e=>e!==h&&!e.prop&&e.hp>0&&e.logic!=='wait'&&g.fog[e.y*128+e.x]===0),calm=!hunters.length;
    // weapons cost no turn
    const stuck=h.weapon&&h.weapon.trait===2,power=it=>it?it.atk+(it.identified&&it.status>1?.8:0)-(it.identified&&it.trait===2?9:0)-(it.identified?0:.5):0;
    let i=slot(it=>it.type===1&&it!==h.weapon&&!stuck&&power(it)>power(h.weapon));
    if(i>=0){g.itemAction(i,'equip');continue;}
    const spare=g.inventory.filter(it=>it&&it.type===1&&it!==h.weapon).sort((a,b)=>power(b)-power(a));
    const keep=(floor<5||floor===5&&g.visitor&&g.visitor.state!=='paid')&&g.inventory.includes(null)?1:0;
    if(spare.length>keep){g.discard(spare.pop());continue;}
    if(calm) {
      i=slot(it=>it.type===0&&(it.hpmax>0||!it.identified&&it.found==='shelves')&&!(it.identified&&it.trait===2));
      if(i>=0&&h.hp>4){g.itemAction(i,'use');continue;}
      i=slot(it=>it.type===0&&it.identified&&it.trait===2);if(i>=0){g.discard(g.inventory[i]);continue;}
      const near=data.xp_req[h.level+1]-h.xp<=2,need=h.maxHp-h.hp;
      if(h.hp<h.maxHp*(+process.env.EAT||.6)&&!(near&&h.hp>h.maxHp*.35)) {
        const it=food(g).filter(f=>f.heal<=need||h.hp<h.maxHp*.4).sort((a,b)=>b.heal-a.heal)[0];
        if(it&&(it.identified||h.hp>4||food(g).every(f=>!f.identified))){g.itemAction(g.inventory.indexOf(it),'use');continue;}
      }
      i=slot(it=>it.type===2&&!fetch(it)&&!(m&&m.npc.wants==='junk'&&m.state!=='paid'));
      if(i>=0&&h.hp>5){g.itemAction(i,'use');continue;}
      if(!g.inventory.includes(null)) {
        const least=g.inventory.filter(it=>it&&it!==h.weapon&&!fetch(it)).sort((a,b)=>(b.type===2)-(a.type===2)||a.heal-b.heal)[0];
        if(least){g.itemAction(g.inventory.indexOf(least),h.hp<h.maxHp&&least.type===0?'use':'discard');stat().thrown++;continue;}
      }
    }
    const mark=[floor,g.entities.filter(e=>e.hp>0&&!e.used).length,m?.state,m?.left,h.xp].join('/');if(mark!==progress){idle=0;progress=mark;}
    const escape=++idle>400||turns>2500;
    const busy=new Map();for(const e of g.entities)if(e.hp>0&&e!==h&&!(e.walkable&&!(e.trap&&!e.used)))busy.set(e.y*128+e.x,e);
    const full=!g.inventory.includes(null),box=e=>[4,5,6,18,21].includes(e.id)||!!e.container;
    const wanted=e=>{
      if(!e.prop&&skip.has(e.uid))return false;
      if(!e.prop)return e.id!==g.p.boss_id||!lessTo;
      if(escape||skip.has(e.uid))return false;
      if(m?.race)return m.race===1?e.id===10||e.id===12:e.role==='npc'&&!e.visitor;
      if(e.visitor)return g.visitor.state==='new'||!e.walkable&&g.visitor.state==='asked'&&!!g.visitorGift();
      if(e.role==='npc')return m&&(m.state==='new'||m.state==='asked'&&(['smash','slay'].includes(m.npc.wants)?m.left===0:['rhyme','heads','names','race'].includes(m.npc.wants)||(m.npc.wants==='fetch'?g.inventory.some(it=>it&&fetch(it)):g.inventory.some(it=>it&&it.type===(m.npc.wants==='junk'?2:0)))));
      if(e.id===10||e.id===12)return !!g.fits(e.x,e.y);
      if(e.id===9)return g.inventory.some(it=>it&&!it.identified);
      if(e.id===25)return !!stuck&&h.weapon.atk>2;
      return !e.used&&!full&&box(e);
    };
    let lessTo=true;                              // the boss comes last
    const up=g.carried&&m?.npc.wants==='names'&&g.left?.depth===floor-1,at=h.y*128+h.x;
    const route=()=>{
      const from=new Int32Array(4096).fill(-1),queue=[at];from[at]=at;let goal=-1,exit=-1;
      for(let q=0;q<queue.length&&goal<0;q++) {
        const c=queue[q],x=c&127,y=c>>7;
        for(const [dx,dy] of DIR) {
          const nx=x+dx,ny=y+dy,n=ny*128+nx;if(nx<0||nx>127||ny<0||ny>31||from[n]>=0)continue;
          const known=g.fog[n]!==2,e=known&&!(busy.get(n)&&!busy.get(n).prop&&g.fog[n]!==0)?busy.get(n):null;
          if(e&&wanted(e)){from[n]=c;goal=n;break;}
          if(e&&!(escape&&(!e.prop||box(e)&&e.id!==5&&e.id!==6))&&!(e.id===7||e.id===8||(e.id===10||e.id===12)&&g.fits(nx,ny)))continue;
          if((g.g.flags[g.tile(nx,ny)]||0)&1)continue;
          from[n]=c;if(up&&g.tile(nx,ny)===g.p.tile_start){goal=n;break;}
          if(known&&g.tile(nx,ny)===g.p.tile_exit){exit=n;continue;}
          if(!known){goal=n;break;}               // not seen yet: go and look
          queue.push(n);
        }
      }
      return {from,goal,exit};
    };
    let {from,goal,exit}=route();if(goal<0&&(exit<0||floor===last)){lessTo=false;({from,goal,exit}=route());}
    if(goal<0)goal=exit;
    const path=n=>{const p=[];for(let c=n;c!==at;c=from[c]){const d=c-from[c];p.push(d===-1?0:d===1?1:d===-128?2:3);}return p.reverse();};
    let step=-1;if(goal>=0)step=path(goal)[0];
    const e=goal>=0&&busy.get(goal);
    if(e&&e.prop&&e.role!=='npc'&&from[goal]===at){e.tries=(e.tries||0)+1;if(e.tries>(e.id===9?8:4))skip.add(e.uid);}
    if(step<0){if(skip.size){skip.clear();for(const e of g.entities)e.tries=0;}step=DIR.findIndex(([dx,dy])=>g.walkable(h.x+dx,h.y+dy));if(step<0)step=4;}
    if(e&&!e.prop){e.chased=(e.chased||0)+1;if(e.chased>(g.has(e,'flee')&&e.role!=='thief'?25:200))skip.add(e.uid);}   // it will not be caught
    const before=h.hp;
    if(hunters.some(e=>gap(e,h)<=Math.max(5,e.range+1))&&!h.paralysis) {
      const way=exit>=0&&floor<last?path(exit):null,choice=think(g,step,way&&way.length<=10?way:null,idle);
      if(choice.eat>=0){g.itemAction(choice.eat,'use');stat().hurt+=Math.max(0,before-h.hp);turns++;continue;}
      step=choice.step;if(choice.flight)rec.fled=(rec.fled||0)+1;
    }
    if(!g.act(step)&&!g.modal&&!h.paralysis){const o=DIR.findIndex(([dx,dy])=>g.walkable(h.x+dx,h.y+dy));if(o>=0)g.act(o);}
    if(floor===g.depth)stat().hurt+=Math.max(0,before-h.hp);
    if(++turns>5000){stat().stuck++;rec.stuckAt=(rec.stuckAt||[]).concat([[seed,floor]]);break;}
  }
  for(const [f,m] of done)if(m.state==='paid')rec[f-1].paid++;
  if(g.state==='won')rec.won++;else if(g.state==='dead'){stat().died++;rec.killers[g.killer]=(rec.killers[g.killer]||0)+1;}
  return g;
}
module.exports={play};

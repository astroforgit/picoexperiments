#!/usr/bin/env node
/* Balance check: a player plays whole games on the browser engine, which follows the same rules
 * as the Atari version.
 *
 *   node tools/balance.cjs [games] [game.json ...]
 *
 * The player is tools/careful.cjs: it knows only what the hero has seen and thinks before a
 * fight.  The first number of its report is the chance to win of somebody patient and careful.
 * SIMPLE=1 takes the older robot below.  That one waits on the spot to get the first blow, which
 * the Atari does not allow, so its numbers are too rosy (NOWAIT=1 forbids it).
 * LEVEL=0 or 2 plays the easy or the hard game instead of the medium one.
 * What if:  WAIT=1 the careful player may wait,  REST=.25 every new floor heals a quarter.
 */
'use strict';
const fs=require('fs'),path=require('path');
const {Game,DIR}=require('../editor/play-engine.js');
const LOOT=['chest','shelves','pot'];

function play(data,seed,rec) {
  const g=new Game(data,{seed,level:+(process.env.LEVEL??1)}),h=g.hero,last=data.params.last_floor;
  let floor=0,deepest=1,turns=0,waited=0,skip=new Set();
  let progress='',idle=0;
  const stat=()=>rec[floor-1];
  const start=()=>{
    floor=g.depth;turns=0;skip=new Set();const s=rec[floor-1];s.reached++;
    s.level+=h.level;s.maxHp+=h.maxHp;s.dmg+=g.damage(h);s.bag+=g.inventory.filter(Boolean).length;
    const mobs=g.entities.filter(e=>!e.prop&&e!==h);
    s.mobs+=mobs.length;s.mobHp+=mobs.reduce((n,e)=>n+e.hp,0);s.mobAtk+=mobs.reduce((n,e)=>n+e.atk,0);
    s.boxes+=g.entities.filter(e=>e.id===4||e.id===5||e.id===6||e.id===18||e.id===21||e.container).length;
    s.chests+=g.entities.filter(e=>e.id===5).length;
  };
  const give=g.giveItem.bind(g);
  g.giveItem=(it,silent)=>{const ok=give(it,silent);if(ok&&floor){const s=stat();if(it.type===0){s.food++;s.heal+=it.heal;s.hpmax+=it.hpmax;}else if(it.type===1)s.weapons++;else s.junk++;}return ok;};
  start();
  for(let guard=0;guard<40000&&g.state==='playing';guard++) {
    if(g.depth!==floor){if(g.depth>deepest){deepest=g.depth;start();}else{floor=g.depth;skip=new Set();rec.back++;}}
    if(g.modal){if(g.answers){g.answer=g.rightAnswer();g.pickAnswer();}else g.closeModal();continue;}
    const slot=f=>g.inventory.findIndex(it=>it&&f(it)),known=it=>it.identified;
    let i=slot(it=>it.type===0&&it.hpmax>0||it.type===0&&!known(it)&&it.found==='shelves');
    if(i>=0){g.itemAction(i,'use');continue;}
    if(h.hp<=Math.max(3,h.maxHp*.45)) {
      const foods=g.inventory.filter(it=>it&&it.type===0&&!(known(it)&&it.trait===2)).sort((a,b)=>a.heal-b.heal);
      const need=h.maxHp-h.hp,it=foods.find(f=>f.heal>=need)||foods.pop();
      if(it){g.itemAction(g.inventory.indexOf(it),'use');continue;}
    }
    const stuck=h.weapon&&h.weapon.trait===2;
    i=slot(it=>it.type===1&&it!==h.weapon&&!stuck&&it.atk>(h.weapon?.atk||0)&&!(known(it)&&it.trait===2));
    if(i>=0){g.itemAction(i,'equip');continue;}
    const m=g.mission;
    i=slot(it=>it.type===1&&it!==h.weapon||known(it)&&it.trait===2&&it!==h.weapon);
    if(i>=0){g.itemAction(i,'discard');continue;}
    i=slot(it=>it.type===2&&data.items[it.id-1].found!=='fetch'&&!(m&&m.npc.wants==='junk'&&m.state!=='paid'));
    if(i>=0&&h.hp>3){g.itemAction(i,'use');continue;}
    if(!g.inventory.includes(null)) {           // full: a box with something in it stays shut and blocks the way
      const least=g.inventory.filter(it=>it&&it!==h.weapon&&data.items[it.id-1].found!=='fetch').sort((a,b)=>(b.type===2)-(a.type===2)||a.heal-b.heal)[0];
      if(least){g.itemAction(g.inventory.indexOf(least),h.hp<h.maxHp&&least.type===0?'use':'discard');stat().thrown++;continue;}
    }
    // After prolonged circling (fleeing mobs or retreating at a gate), route
    // directly to the stairs/boss. Bump through opponents, pots and doors
    // with real actions, without treating skipped opponents as permanent walls.
    const mark=[floor,g.entities.filter(e=>e.hp>0&&!e.used).length,m?.state,m?.left,h.xp].join('/');
    if(mark!==progress){idle=0;progress=mark;}
    const escape=++idle>120||turns>1800;
    // distances over the floor; doors cost a turn
    const busy=new Map();for(const e of g.entities)if(e.hp>0&&e!==h&&!(e.walkable&&!(e.trap&&!e.used)))busy.set(e.y*128+e.x,e);
    const from=new Int32Array(4096).fill(-1),at=h.y*128+h.x;from[at]=at;let queue=[at],goal=-1;
    const full=!g.inventory.includes(null);
    const wanted=e=>{
      if(escape)return floor===last&&e.id===g.p.boss_id;
      if(skip.has(e.uid))return false;
      if(m?.race)return m.race===1?e.id===10||e.id===12:e.role==='npc'&&!e.visitor;   // the counter is counting
      if(!e.prop)return true;
      if(e.visitor)return g.visitor.state==='new'||e.walkable?g.visitor.state==='new':g.visitor.state==='asked'&&!!g.visitorGift()&&(g.visitor.n===3||g.inventory.filter(it=>it?.type===0).length>1);
      if(e.role==='npc')return m&&(m.state==='new'||m.state==='asked'&&(['smash','slay'].includes(m.npc.wants)?m.left===0:['rhyme','heads','names'].includes(m.npc.wants)||m.npc.wants==='race'&&m.race!==1||(m.npc.wants==='fetch'?g.inventory.some(it=>it&&data.items[it.id-1].found==='fetch')||!g.entities.some(f=>f.role==='fetch'&&f.hp>0):false)||m.npc.wants!=='fetch'&&g.inventory.some(it=>it&&it.type===(m.npc.wants==='junk'?2:0))));
      if(e.id===10||e.id===12)return !!g.fits(e.x,e.y)||m?.race===1;
      return !e.used&&!full&&(e.id===4||e.id===5||e.id===6||e.id===18||e.id===21||!!e.container);
    };
    let exit=-1;const up=g.carried&&m?.npc.wants==='names'&&g.left?.depth===floor-1;
    for(let q=0;q<queue.length&&goal<0;q++) {
      const c=queue[q],x=c&127,y=c>>7;
      for(const [dx,dy] of DIR) {
        const nx=x+dx,ny=y+dy,n=ny*128+nx;if(nx<0||nx>127||ny<0||ny>31||from[n]>=0)continue;
        const e=busy.get(n);
        if(e&&wanted(e)){from[n]=c;goal=n;break;}
        if(e&&!(escape&&(!e.prop||e.container||[4,18,21].includes(e.id)))&&!(e.id===7||e.id===8||(e.id===10||e.id===12)&&g.fits(nx,ny)||e.trap))continue;
        if((g.g.flags[g.tile(nx,ny)]||0)&1)continue;
        if(e?.trap&&!escape&&turns<1500)continue;
        from[n]=c;if(up&&g.tile(nx,ny)===g.p.tile_start){goal=n;break;}if(g.tile(nx,ny)===g.p.tile_exit){exit=n;continue;}queue.push(n);
      }
    }
    if(goal<0)goal=exit;
    if(goal<0&&skip.size&&turns%50===0)skip.clear();     // enclosed: try the boxes again
    let step=4;
    if(goal>=0){let c=goal;while(from[c]!==at)c=from[c];const d=c-at;step=d===-1?0:d===1?1:d===-128?2:3;
      const e=busy.get(goal);if(e&&!e.prop&&(e.chased=(e.chased||0)+1)>(g.has(e,'flee')&&e.role!=='thief'?30:150))skip.add(e.uid);   // it will not be caught
      if(e&&c===goal&&e.prop&&!['npc'].includes(e.role)){e.tries=(e.tries||0)+1;if(e.tries>3)skip.add(e.uid);}}
    // strike first: let a hunter that is two steps away come closer, and fight with the back to a door
    const near=g.entities.filter(e=>e!==h&&!e.prop&&e.hp>0&&(e.logic==='chase'||e.logic==='flee')&&g.los(e,h,e.sight));
    const gap=e=>Math.abs(e.x-h.x)+Math.abs(e.y-h.y),touching=near.filter(e=>gap(e)===1);
    if(!escape&&h.paralysis===0&&h.confusion===0) {
      const free=(x,y)=>g.walkable(x,y)&&!g.entities.some(e=>e.trap&&!e.used&&e.x===x&&e.y===y);
      const open=(x,y)=>DIR.filter(([dx,dy])=>free(x+dx,y+dy)||g.entity(x+dx,y+dy,true)).length;
      if(touching.length) {
        const t=touching.sort((a,b)=>a.hp-b.hp)[0];step=DIR.findIndex(([dx,dy])=>h.x+dx===t.x&&h.y+dy===t.y);waited=0;
      } else if(near.some(e=>e.range===1&&!g.has(e,'flee')&&!g.has(e,'blink'))&&waited<6) {
        const chasers=near.filter(e=>e.range===1).length;let best=null;
        if(chasers>1&&open(h.x,h.y)>2)for(let i=0;i<4;i++){const x=h.x+DIR[i][0],y=h.y+DIR[i][1];
          if(free(x,y)&&open(x,y)<open(h.x,h.y)&&!near.some(e=>Math.abs(e.x-x)+Math.abs(e.y-y)<2))best=i;}
        if(best!==null)step=best;else if(near.some(e=>gap(e)<=3))step=4;
        waited++;
      } else if(waited>0&&!near.length)waited=0;
    }
    if(step===4&&process.env.NOWAIT&&goal>=0){let c=goal;while(from[c]!==at)c=from[c];const d=c-at;step=d===-1?0:d===1?1:d===-128?2:3;}
    const before=h.hp;g.act(step);if(floor===g.depth)stat().hurt+=Math.max(0,before-h.hp);
    if(++turns>6000){stat().stuck++;return;}
  }
  if(g.state==='won')rec.won++;else if(g.state==='dead'){stat().died++;const k=g.killer;rec.killers[k]=(rec.killers[k]||0)+1;}
}
function run(data,games,first=1) {
  const zero=()=>({reached:0,died:0,stuck:0,level:0,maxHp:0,dmg:0,bag:0,mobs:0,mobHp:0,mobAtk:0,boxes:0,chests:0,food:0,heal:0,hpmax:0,weapons:0,junk:0,thrown:0,hurt:0,asked:0,paid:0});
  const rec=Array.from({length:data.params.last_floor},zero);rec.won=0;rec.back=0;rec.killers={};
  for(let i=0;i<games;i++)(process.env.SIMPLE?play:require('./careful.cjs').play)(data,(first+i)*7919,rec);
  return rec;
}
module.exports={run};
// the games go in small batches to the processor's cores
async function runAll(file,games) {
  const {execFile}=require('child_process'),cores=Math.max(1,require('os').cpus().length-1),parts=[],size=games<40?1:4;let next=1;
  const one=(first,n)=>new Promise((ok,no)=>execFile(process.execPath,[__filename,'--part',file,first,n],{maxBuffer:1<<26},(e,out)=>e?no(e):ok(JSON.parse(out))));
  await Promise.all(Array.from({length:cores},async()=>{while(next<=games){const first=next,n=Math.min(size,games+1-next);next+=n;parts.push(await one(first,n));}}));
  const rec=parts[0].floors;rec.won=0;rec.back=0;rec.killers={};
  parts.forEach((p,k)=>{rec.won+=p.won;rec.back+=p.back;for(const [n,v] of Object.entries(p.killers))rec.killers[n]=(rec.killers[n]||0)+v;
    if(k)p.floors.forEach((f,i)=>{for(const key in f)rec[i][key]+=f[key];});});
  return rec;
}
if(process.argv[2]==='--part') {
  const [file,first,n]=process.argv.slice(3),rec=run(JSON.parse(fs.readFileSync(file)),+n,+first);
  console.log(JSON.stringify({floors:[...rec],won:rec.won,back:rec.back,killers:rec.killers}));
} else if(require.main===module)(async()=>{
  const [games=200,...files]=process.argv.slice(2);
  for(const f of files.length?files:[path.join(__dirname,'../data/game.json')]) {
    const n=+games,rec=await runAll(f,n);
    console.log(`\n${f}: ${n} games, won ${(100*rec.won/n).toFixed(1)}%, ${rec.back} walks upstairs`);
    console.log('floor reach% died% stuck | start: lvl maxhp dmg | monsters  hp   atk | boxes chests | got: food heal maxhp weapon junk | thrown | damage taken');
    rec.forEach((s,i)=>{const a=k=>(s[k]/Math.max(1,s.reached)).toFixed(1).padStart(5);
      console.log(`${i+1}    ${(100*s.reached/n).toFixed(0).padStart(4)}  ${(100*s.died/Math.max(1,s.reached)).toFixed(0).padStart(4)} ${String(s.stuck).padStart(4)}  |  ${a('level')} ${a('maxHp')} ${a('dmg')} |  ${a('mobs')} ${a('mobHp')} ${a('mobAtk')} | ${a('boxes')} ${a('chests')} | ${a('food')} ${a('heal')} ${a('hpmax')} ${a('weapons')} ${a('junk')} | ${a('thrown')}  | ${a('hurt')}`);});
    console.log('killers:',Object.entries(rec.killers).sort((a,b)=>b[1]-a[1]).slice(0,6).map(([k,v])=>`${k} ${v}`).join(', '));
  }
})();

// Can every floor be finished?  node tools/reachability.cjs lists seeds per floor whose stairs, boss,
// key, chamber, mission or visitor cannot be reached (500 floors each; written by ART).
const {Game,DIR}=require('../editor/play-engine.js'),data=require('../data/game.json');
const at=e=>e.y*128+e.x,gate=e=>[10,12].includes(e.id),box=e=>!!e.container||[4,18,21].includes(e.id);
function flood(g,key,ignore=0){
 const q=[at(g.hero)],open=new Set(q),touch=new Set(),props=new Map(g.entities.filter(e=>e.hp>0&&e.prop).map(e=>[at(e),e]));
 for(let i=0;i<q.length;i++)for(const [dx,dy] of DIR){
 const x=(q[i]&127)+dx,y=(q[i]>>7)+dy,n=y*128+x;
 if(x<0||x>=128||y<0||y>=32||open.has(n)||(data.flags[g.map[n]]&1))continue;
 touch.add(n);const e=props.get(n);
 if(e&&e.id!==ignore&&!e.walkable&&!box(e)&&![7,8].includes(e.id)&&!(gate(e)&&key))continue;
 open.add(n);if(g.map[n]!==g.p.tile_exit)q.push(n)}
 return {open,touch,adj:e=>touch.has(at(e)),reach:e=>open.has(at(e))};
}
function audit(g){
 const es=g.entities.filter(e=>e.hp>0),d=g.depth,exit=g.map.indexOf(g.p.tile_exit),chests=es.filter(e=>e.id===5),gates=es.filter(gate);
 const s=flood(g,false),o=flood(g,true),bad=[];
 const can=f=>d===8?es.some(e=>e.id===g.p.boss_id&&f.reach(e)):f.open.has(exit);
 if(!can(s)){bad.push(can(o)?'keyExit':'blocked');for(let id of [5,6,9,20,25,61])if(can(flood(g,true,id)))bad.push('via'+id)}
 if(d===8)return bad;
 const m=g.mission;
 if(!m)bad.push('noMission');
 else {
 if(!es.some(e=>e.role==='npc'&&!e.visitor&&s.adj(e)))bad.push('npc');
 if(!gates.some(s.adj))bad.push('gate');
 if(!chests.some(e=>o.adj(e)&&!s.adj(e)&&gates.some(t=>Math.max(Math.abs(e.x-t.x),Math.abs(e.y-t.y))===2)))bad.push('vault');
 const boxes=es.filter(e=>box(e)&&s.reach(e)),foes=es.filter(e=>!e.prop&&e!==g.hero&&s.reach(e));
 if(m.npc.wants==='smash'&&boxes.length<3)bad.push('pots');
 if([5,6].includes(d)&&foes.length<m.npc.count)bad.push('kills');
 if(d===2&&!boxes.some(e=>!e.hasitem)&&!es.some(e=>e.id===6&&!e.hasitem&&s.adj(e)))bad.push('noEmpty');
 if(d===3&&!boxes.some(e=>e.hasitem)&&!es.some(e=>e.id===6&&e.hasitem&&s.adj(e)||e.abilities.includes('treasure')&&s.reach(e))&&!g.inventory.some(it=>it?.type===0))bad.push('noFood');
 if([4,7].includes(d)&&!data.windows['ml_npc'+d+'_opt']?.[m.npc.answer-1])bad.push('rhyme');
 }
 if([2,4,6].includes(d)&&!es.some(e=>e.visitor&&s.adj(e)))bad.push('visitor');
 return bad
}
if(require.main===module)for(let depth=1;depth<=8;depth++){
 const issues={};for(let seed=1;seed<=500;seed++){
 const g=new Game(data,{depth,seed});for(const name of audit(g))(issues[name]??=[]).push(seed)
 }console.log(depth,JSON.stringify(issues))}
module.exports={flood,audit}

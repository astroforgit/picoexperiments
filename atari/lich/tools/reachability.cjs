// Can every floor be finished?  node tools/reachability.cjs lists seeds per floor whose stairs, boss,
// key, chamber, mission or visitor cannot be reached (500 floors each; written by ART).
// node tools/reachability.cjs 5 9 looks at these floors only.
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
 const last=d===data.params.last_floor,second=(data.second_vaults||[]).includes(d);
 const can=f=>last?es.some(e=>e.id===g.p.boss_id&&f.reach(e)):f.open.has(exit);
 if(!can(s)){bad.push(can(o)?'keyExit':'blocked');for(let id of [5,6,9,20,25,61,64])if(can(flood(g,true,id)))bad.push('via'+id)}
 if(last)return bad;
 const m=g.mission;
 if(!m)bad.push('noMission');
 else {
 if(!es.some(e=>e.role==='npc'&&!e.visitor&&s.adj(e)))bad.push('npc');
 // the character of the names has the key to the second chamber of the floor above, not one of this floor
 const want=(m.npc.wants==='names'?0:1)+(second?1:0),shut=chests.filter(e=>o.adj(e)&&!s.adj(e)&&gates.some(t=>Math.max(Math.abs(e.x-t.x),Math.abs(e.y-t.y))===2));
 if(want&&!gates.some(s.adj))bad.push('gate');
 if(shut.length<want||g.vaults.length!==want)bad.push('vault');
 if(m.npc.wants==='names'&&es.filter(e=>e.role==='grave'&&s.adj(e)).length!==3)bad.push('graves');
 const boxes=es.filter(e=>box(e)&&s.reach(e)),foes=es.filter(e=>!e.prop&&e!==g.hero&&s.reach(e));
 if(m.npc.wants==='smash'&&boxes.length<3)bad.push('pots');
 if(m.npc.wants==='slay'&&foes.length<m.npc.count)bad.push('kills');
 if(m.npc.wants==='junk'&&!boxes.some(e=>!e.hasitem)&&!es.some(e=>e.id===6&&!e.hasitem&&s.adj(e)))bad.push('noEmpty');
 if(m.npc.wants==='food'&&!boxes.some(e=>e.hasitem)&&!es.some(e=>e.id===6&&e.hasitem&&s.adj(e)||e.abilities.includes('treasure')&&s.reach(e))&&!g.inventory.some(it=>it?.type===0))bad.push('noFood');
 if(m.npc.wants==='rhyme'&&!data.windows['ml_npc'+d+'_opt']?.[m.npc.answer-1])bad.push('rhyme');
 }
 if(data.visitors.some(c=>c.floor===d)&&!es.some(e=>e.visitor&&s.adj(e)))bad.push('visitor');
 return bad
}
const floors=process.argv.slice(2).map(Number);
if(require.main===module)for(let depth=1;depth<=data.params.last_floor;depth++)if(!floors.length||floors.includes(depth)){
 const issues={};for(let seed=1;seed<=500;seed++){
 const g=new Game(data,{depth,seed});for(const name of audit(g))(issues[name]??=[]).push(seed)
 }console.log(depth,JSON.stringify(issues))}
module.exports={flood,audit}

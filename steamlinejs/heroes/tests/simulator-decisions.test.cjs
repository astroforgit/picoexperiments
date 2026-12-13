'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const sim=require('../simulation/campaign-sim.js');
const data=require('../greenhaven-unit-balance.json');
const duel=require('../duel.json');
const page=fs.readFileSync(__dirname+'/../unit-editor.html','utf8');
assert.deepEqual(JSON.parse(page.match(/<script id="duel-data" type="application\/json">(.*?)<\/script>/)[1]),duel);

// A lethal-looking shot at a skeleton loses to a real hit on a living enemy.
const enemy=(id,cell,hp)=>({...data.enemies.find(u=>u.id===id),cell,hp});
const encounter={enemies:[enemy('skeleton',1,1),enemy('wolf',2,3)]};
const battle=sim.simulateBattle(data,['archery-1'],encounter,{trace:true,maxRounds:1});
assert.equal(battle.trace[0].target,2);
assert.equal(battle.trace[0].damage,1);
// Manual commands may still target immune enemies. The game applies zero damage.
const manual=sim.createBattle(data,['archery-1'],encounter);
manual.next();
assert.equal(manual.next({kind:'attack',cell:1}).value.trace[0].damage,0);

const opts={strategy:'casters',difficulty:1,seed:1,openingDuels:7,trace:true};
const run=sim.simulateCampaign(data,opts);
assert.deepEqual(run,sim.simulateCampaign(data,opts));
const picks=duel.enemies.flatMap(e=>Array(e.weight).fill(e));
for(const b of run.battles.slice(0,7)){
 assert(b.duel);
 assert.equal(b.seed,opts.seed);
 const pick=picks[b.duelRoll];
 assert.deepEqual(b.enemies,[pick.enemy]);
 assert.equal(b.reward,b.outcome==='victory'?pick.reward:0);
 assert.equal(b.initialUnits.at(-1).cell,duel.cell);
}
assert.equal(run.battles[7].seed,opts.seed);
assert.equal(run.wins.reduce((a,b)=>a+b),run.battles.filter(b=>!b.duel&&b.outcome==='victory').length);
assert.equal(run.gold,data.startingGold+run.earned-run.spent);
assert.throws(()=>sim.simulateCampaign(data,{openingDuels:-1}));
assert.throws(()=>sim.simulateCampaign(data,{openingDuels:1.5}));
console.log('PASS: target choice, manual immunity, deterministic duel rolls, costs, lair seed and progress.');

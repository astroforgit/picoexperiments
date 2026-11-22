const assert=require('node:assert/strict');
const fs=require('node:fs');
const F=require('./flight-core.js');
const data=JSON.parse(fs.readFileSync(0,'utf8'));
for(const trace of data.traces){
 const e=new F.Encounter(data.project,data.sine,0,26+trace.which,{loop:false});
 for(let i=0;i<20;i++)e.roamActions();
 for(const expected of trace.frames){
  e.roamClock(.06);e.roamActions();
  assert.deepEqual([e.roam.life,e.roam.step,e.roam.point,e.roam.moves,e.bossX,e.bossTop+16,e.ai.phase],expected);
 }
 assert.equal(e.complete,true);
}
console.log('Both roaming boss timelines match the actual Atari 6502.');

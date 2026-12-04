const assert=require('node:assert/strict');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({headless:true});try{
 const p=await browser.newPage({viewport:{width:1280,height:1000}}),errors=[];p.on('pageerror',e=>errors.push(e.message));
 await p.goto('http://127.0.0.1:8772/flight/');await p.waitForSelector('#workspace:not([hidden])');
 for(const [wave,kind] of [[26,10],[27,11]]){
  await p.selectOption('#wave',String(wave));assert.equal(await p.locator('#encounter').inputValue(),String(kind));
  assert.equal(await p.evaluate(()=>encounter.roaming),true);
  const r=await p.evaluate(()=>({id:encounter.bossDesign,old:[project.boss.subbosses[0],project.boss.guardians[0]],plan:wavePlans[Number(document.getElementById('wave').value)].frames.length}));
  assert.ok(!r.old.includes(r.id));assert.ok(r.plan>250);
 }
 const sequence=await p.evaluate(()=>{
  const campaign=new FlightWorkshop.Campaign(project,payload.sine,0,26,{sectorOnly:true,drops:payload.drops});
  const waves=[];
  for(let t=0;t<1200&&campaign.encounter.wave<28;t++){
   const e=campaign.encounter;e.invulnerable=999;
   campaign.update({});
   if(campaign.encounter!==e)waves.push([e.wave,e.roam.moves,e.bossX,e.complete,campaign.encounter.wave]);
  }
  return waves;
 });
 assert.equal(sequence.length,2);assert.deepEqual(sequence.map(r=>[r[0],r[1],r[3],r[4]]),[[26,20,true,27],[27,10,true,28]]);assert.ok(sequence.every(r=>r[2]>=128));
 await p.selectOption('#wave','26');await p.locator('#waveMap').screenshot({path:'/tmp/kult-roaming-wave-preview.png'});
 assert.deepEqual(errors,[]);console.log('Both wave selectors, animated paths, unused designs and automatic two-boss sequence passed.');
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1});

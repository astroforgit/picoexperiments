const assert=require('node:assert/strict');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({headless:true});try{
 const p=await browser.newPage({viewport:{width:1280,height:1000}}),errors=[];p.on('pageerror',e=>errors.push(e.message));
 await p.goto('http://127.0.0.1:8772/flight/');await p.waitForSelector('#workspace:not([hidden])');
 assert.equal(await p.locator('#bossGallery button').count(),4);assert.equal(await p.locator('#bossDesign option').count(),4);
 assert.equal(await p.locator('#bossDesign option[value="boss-original-dragon"]').count(),0);
 const ids=await p.locator('#bossDesign option').evaluateAll(es=>es.map(e=>e.value));
 for(const id of ids){
  await p.selectOption('#bossDesign',id);await p.click('#testBoss');
  assert.equal(await p.evaluate(()=>encounter.project.boss.design),id);
  assert.equal(await p.locator('#bossGallery button[aria-pressed="true"]').count(),1);
  const result=await p.evaluate(()=>{const r=renderer,a=r.assets.get(project.boss.design);return {size:[a.width,a.height],frames:a.frames.length,pixels:a.frames.map(f=>f.reduce((n,p)=>n+p,0))};});
  assert.deepEqual(result.size,[64,64]);assert.equal(result.frames,4);assert.ok(result.pixels.every(n=>n>100));
 }
 await p.reload();await p.waitForSelector('#workspace:not([hidden])');assert.equal(await p.locator('#bossDesign').inputValue(),ids.at(-1));
 await p.selectOption('#bossDesign','boss-iron-manta');
 const popupEvent=p.waitForEvent('popup');await p.click('#openSimulator');const popup=await popupEvent;await popup.waitForFunction(()=>typeof game!=='undefined'&&game);assert.equal(await popup.evaluate(()=>project.boss.design),'boss-iron-manta');
 // A sector's two choices must not overwrite another sector or each other.
 const original=await p.evaluate(()=>JSON.parse(JSON.stringify(project.boss)));
 await p.selectOption('#sector','3');
 await p.selectOption('#bossDesign','boss-void-kraken');
 await p.selectOption('#guardianDesign','boss-iron-manta');
 await p.click('#testBoss');
 assert.equal(await p.evaluate(()=>encounter.bossDesign),'boss-void-kraken');
 assert.equal(await p.evaluate(()=>FlightWorkshop.bossDesign(project,3,true)),'boss-iron-manta');
 const updated=await p.evaluate(()=>JSON.parse(JSON.stringify(project.boss)));
 for(let i=0;i<8;i++)if(i!==3){assert.equal(updated.subbosses[i],original.subbosses[i]);assert.equal(updated.guardians[i],original.guardians[i]);}
 await p.selectOption('#sector','0');
 assert.equal(await p.locator('#bossDesign').inputValue(),original.subbosses[0]);
 await p.selectOption('#sector','3');
 assert.equal(await p.locator('#guardianDesign').inputValue(),'boss-iron-manta');
 const exported=await p.evaluate(async()=>{
  const response=await fetch('/api/diabolic/export',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(project)});
  if(!response.ok)throw Error(await response.text());
  return Array.from(new Uint8Array(await response.arrayBuffer()));
 });
 require('node:fs').writeFileSync('/tmp/kult-four-custom.xex',Buffer.from(exported));
 assert.equal(exported[0],255);assert.equal(exported[1],255);
 await p.locator('.boss-art').screenshot({path:'/tmp/kult-boss-candidates-editor.png'});
 assert.deepEqual(errors,[]);console.log('Four animated bosses, independent sector schedules, persistence, browser handoff and Atari export passed.');
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1});

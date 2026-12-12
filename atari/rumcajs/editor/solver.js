// Opening forest inputs, run-length encoded as [buttons, ticks].
const forestRun=[[8,1],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[1,8],[0,1],[16,1],[0,1],[16,1],[0,7],[16,1],[0,2],[4,1],[20,1],[4,7],[20,1],[4,2],[8,1],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[5,8],[4,1],[20,1],[8,1],[24,1],[8,7],[24,1],[8,12],[4,1],[20,1],[4,7],[20,1],[4,2],[5,8],[4,1],[20,1],[4,13],[20,1],[4,7],[20,1],[4,3],[20,1],[4,7],[20,1],[4,12],[1,8],[0,1],[16,1],[4,1],[20,1],[4,7],[20,1],[4,2],[5,8],[4,1],[20,1],[4,1],[20,1],[4,7],[20,1],[4,13],[20,1],[4,7],[20,1],[4,12],[5,8],[4,1],[20,1],[4,1],[20,1],[4,7],[20,1],[4,13],[20,1],[4,7],[20,1],[4,12],[5,8],[4,1],[20,1],[4,13],[20,1],[4,7],[20,1],[4,12],[5,8],[4,1],[20,1],[4,13],[20,1],[4,7],[20,1],[4,2],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,3],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,12],[4,1],[20,1],[4,7],[20,1],[4,2],[8,1],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,3],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,3],[24,1],[8,7],[24,1],[8,2],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,2],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,2],[0,1],[16,1],[0,7],[16,1],[0,2],[8,1],[24,1],[8,7],[24,1],[8,2],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[4,1],[20,1],[4,7],[20,1],[4,2],[8,1],[24,1],[8,7],[24,1],[8,2],[9,8],[8,1],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[9,8],[8,1],[24,1],[8,1],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12],[0,1],[16,1],[0,7],[16,1],[0,2],[1,8],[0,1],[16,1],[8,1],[24,1],[8,7],[24,1],[8,13],[24,1],[8,7],[24,1],[8,12]];
importScripts('/cpu6502.js','/vbxe.js');

onmessage=async({data:{area,levels}})=>{
 try{
  const response=await fetch('/solve',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({area,levels})});
  if(!response.ok)throw Error((await response.json()).error||'Could not build the playtest.');
  const bytes=new Uint8Array(await response.arrayBuffer()),split=bytes.indexOf(10);
  const sym=JSON.parse(new TextDecoder().decode(bytes.subarray(0,split)));
  search(new RumcajsMachine(bytes.subarray(split+1)),sym,area,levels[area]);
 }catch(e){postMessage({done:true,message:e.message});}
};

// Advance the assembled game's update routine. Rendering has no bearing on the search.
function search(m,s,area,records){
 for(let n=0;m.pc!==s.update;n++){
  if(n>2000000)throw Error('Could not reach the playtest start.');
  m.step();
 }
 const word=p=>(m.rw(p)<<16)>>16,position=()=>[word(s.px),word(s.py)];
 const zone=m.m[s.zone],right=(records[0][1]-1+records[0][3])*8;
 const bomb=records.find(r=>r[0]===78),boss=records.find(r=>r[0]===86);
 const objective=area===3?'bomb pickup':area===5?'final guardian':'east exit';
 const target=area===3?bomb:area===5?boss:null;
 if((area===3||area===5)&&!target)throw Error('This area is missing its '+objective+'.');
 const tx=target?(target[1]-1)*8+4:right+5,ty=target?target[2]*8:0;
 const distance=([x,y])=>Math.abs(tx-x)+(target?Math.abs(ty-y):0);
 const start=position();
 function save(){
  return {ram:m.m.slice(),reg:m.reg.slice(),cpu:[m.a,m.x,m.y,m.s,m.p,m.pc]};
 }
 function restore(state){
  m.m.set(state.ram);m.reg.set(state.reg);
  [m.a,m.x,m.y,m.s,m.p,m.pc]=state.cpu;
 }
 const initial=save();
 function step(key,points,n){
  const before=position();
  m.keys=key;m.call(s.update);
  const pos=position(),next=m.m[s.zone];
  if(m.m[s.respawn])return -1;
  if(next!==zone){
   if(!target&&next===zone+1){points.push([right+5,before[1]]);return 1;}
   return -1;
  }
  const done=area===3?m.m[s.bombs]:area===5?m.m[s.winning]:false;
  if(n%4===0||done)points.push(pos);
  return done?1:0;
 }
 function finish(points){postMessage({done:true,points,message:area===5?'Final guardian defeated in simulation.':'Route to '+objective+' reached in simulation.'});}
 if(area===0){
  const points=[start];let n=0;
  for(const [key,count] of forestRun){
   let result=0;
   for(let j=0;j<count&&!result;j++)result=step(key,points,++n);
   if(result===1)return finish(points);
   if(result<0)break;
  }
  restore(initial);
 }
 // Best-first search over short bursts of real controller input. Bound both
 // stored snapshots and runtime so a blocked or unfinished design can be tried safely.
 let queue=[{state:initial,points:[start],score:distance(start)}];
 const seen=new Set(),deadline=performance.now()+22000;
 let best=queue[0],nearest=distance(start),report=0;
 while(queue.length&&performance.now()<deadline){
  queue.sort((a,b)=>a.score-b.score);
  const node=queue.shift();
  for(const direction of [8,4,0]){
   for(const action of ['walk','jump','switch','bomb']){
    restore(node.state);
    if(action==='jump'&&!m.m[s.ground]||action==='bomb'&&!m.m[s.bombs])continue;
    const points=[],ticks=action==='walk'?18:28;
    let result=0;
    for(let i=0;i<ticks&&!result;i++){
     let key=direction;
     if(action==='jump'&&i<8)key|=32;
     else if(action==='switch'&&i===1)key|=1;
     else if(action==='bomb'&&i===1)key|=34;
     else if(i===10||i===2&&action==='walk')key|=16;
     result=step(key,points,i+1);
    }
    if(result<0)continue;
    const pos=position();points.push(pos);
    if(result===1)return finish(node.points.concat(points));
    const hash=[pos[0]>>2,pos[1]>>2,Math.sign(word(s.vy)),m.m[s.ground]>0,m.m[s.hp],m.m[s.keys],m.m[s.bombs],m.rw(s.switchdir+area*2)].join(',');
    if(seen.has(hash))continue;
    seen.add(hash);
    const d=distance(pos),child={state:save(),points:node.points.concat(points),score:d+node.points.length*.16};
    queue.push(child);
    if(d<nearest){nearest=d;best=child;}
   }
  }
  if(queue.length>96){queue.sort((a,b)=>a.score-b.score);queue.length=96;}
  if(performance.now()-report>1100){report=performance.now();postMessage({message:'Searching for a route to '+objective+'…'});}
 }
 postMessage({done:true,partial:true,points:best.points,message:'Partial route. Search stopped before reaching the '+objective+'.'});
}

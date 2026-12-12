'use strict';
const $=id=>document.getElementById(id);
const groups={
 Terrain:['Ground','Ledge','High ledge','Earth','Left bank','Right bank','Narrow ledge','Cave brick wall','Capped cave bricks','Limestone shelf','Cave stone column','Knotted hemp rope','Open ledge','Grass','Vine','Flowers','Cloud A','Cloud B','Shrubs','Carved passage'].map((name,i)=>[i+1,name]),
 Platforms:[[64,'Secret wall A'],[65,'Secret wall B'],[66,'Secret wall C'],[67,'Breakable wall'],[68,'Timber lift'],[69,'Oak bridge']],
 Switches:[[70,'Reverse switch'],[71,'Forward switch'],[72,'Locked switch']],
 Pickups:[[73,'Key'],[74,'Golden acorn'],[75,'Firefly lantern checkpoint'],[76,'Gingerbread heart'],[77,'Flintlock pistol'],[78,'Bombs']],
 Enemies:[[79,'Chestnut spider'],[80,'Ladybird beetle'],[81,'Stag beetle'],[82,'Hopping orb-weaver'],[83,'Hopping stag beetle'],[84,'Ladybird patrol'],[85,'Stag guardian'],[86,'Orb-weaver guardian']],
 'Flying enemies and traps':[[91,'Diving raven'],[92,'Cave bat'],[93,'Retracting spikes']],
 'Human enemies':[[87,'Courtier'],[88,'Black-clad henchman'],[89,'Bluecoat soldier'],[90,'Plumed officer']]
};
const names=new Map(Object.values(groups).flat()),colors=['#eec576','#f4ac63','#9be4bf','#a4e7ef','#fb9394'];
const order=[5,4,0,1,2,3],map=$('map'),ctx=map.getContext('2d');
const terrain=document.createElement('canvas');terrain.width=2048;terrain.height=1024;
const tilectx=terrain.getContext('2d'),tiles=new Image(),forest=new Image(),enemies=new Image(),hazards=new Image(),humans=new Image(),iconsImage=new Image(),secretFaces=new Image();
let levels,revision,area=0,selected=-1,tool='select',z=2,left=0,topY=0,drag=null,space=false,busy=false,dirty=false,request=0,ready=false;
const past=[],future=[];
const rows=()=>levels[area],bounds=()=>rows()[0];
const box=r=>({x:(r[1]-1)*8,y:(r[2]-1)*8,w:(r[3]||1)*8,h:(r[4]||1)*8});
const opt=(s,v,t)=>s.add(new Option(t,v));
for(const [n,g] of Object.entries(groups)){opt($('category'),n,n);const o=document.createElement('optgroup');o.label=n;$('type').append(o);for(const [v,t] of g)o.append(new Option(t,v));}
order.forEach((v,i)=>opt($('area'),v,`Area ${i+1}${v===0?' · Starting forest':''}`));
$('area').value=0;
function brushes(){const s=$('kind');s.replaceChildren();for(const [v,t] of groups[$('category').value])opt(s,v,t);}
brushes();$('category').onchange=brushes;
function info(t){$('status').textContent=t;}
function mode(m){tool=m;for(const id of ['select','place','pan'])$(id).classList.toggle('active',id===m);map.style.cursor=m==='pan'?'grab':m==='place'?'crosshair':'default';}
for(const m of ['select','place','pan'])$(m).onclick=()=>mode(m);
function center(x,y){left=x-map.clientWidth/(2*z);topY=y-map.clientHeight/(2*z);draw();}
function fit(){const b=box(bounds());z=Math.max(.15,Math.min(5,(map.clientWidth-30)/b.w,(map.clientHeight-30)/b.h));center(b.x+b.w/2,b.y+b.h/2);}
function zoom(f,sx=map.clientWidth/2,sy=map.clientHeight/2){const x=left+sx/z,y=topY+sy/z;z=Math.min(10,Math.max(.15,z*f));left=x-sx/z;topY=y-sy/z;draw();}
$('fit').onclick=fit;$('minus').onclick=()=>zoom(.8);$('plus').onclick=()=>zoom(1.25);$('grid').onchange=draw;
const important=k=>(k>=64&&k<=78)||k===85||k===86||k===93;
let highlighting=false;
function listLandmarks(){
 if(!highlighting)return;
 const pickups=$('pickup-jump');
 pickups.replaceChildren();opt(pickups,'','Jump to a pickup');
 for(const kind of [78,73]){
  order.forEach((zone,number)=>levels[zone].forEach((r,i)=>{
   if(r[0]===kind)opt(pickups,zone+','+i,`${names.get(kind)} - Area ${number+1} (${r[1]}, ${r[2]})`);
  }));
 }
 const list=$('landmark');
 list.replaceChildren();
 opt(list,'','Choose an object');
 rows().forEach((r,i)=>{
  if(i&&important(r[0]))opt(list,i,`${names.get(r[0])} (${r[1]}, ${r[2]})`);
 });
 list.value=important(rows()[selected]?.[0])?String(selected):'';
}
$('landmarks').onclick=()=>{
 if(!ready)return;
 highlighting=!highlighting;
 $('landmarks').setAttribute('aria-pressed',String(highlighting));
 $('landmarks').classList.toggle('active',highlighting);
 $('landmark-list').hidden=!highlighting;
 listLandmarks();draw();
};
$('landmark').onchange=()=>{
 if(!$('landmark').value)return;
 selected=Number($('landmark').value);
 const a=box(rows()[selected]);
 mode('select');choice();center(a.x+a.w/2,a.y+a.h/2);
};
$('pickup-jump').onchange=()=>{
 if(!$('pickup-jump').value)return;
 const [zone,index]=$('pickup-jump').value.split(',').map(Number);
 if(zone!==area){$('area').value=zone;$('area').onchange();}
 $('landmark').value=index;$('landmark').onchange();
};
const isSwitch=k=>k>=70&&k<=72;
const isPlatform=k=>k===68||k===69;
// The game numbers switches and moving platforms independently in record order.
function pairedPlatform(){
 const records=rows();
 if(!isSwitch(records[selected]?.[0]))return null;
 const ordinal=records.slice(1,selected).filter(r=>isSwitch(r[0])).length;
 return records.filter(r=>isPlatform(r[0]))[ordinal]||null;
}
$('show-pair').onclick=()=>{
 const target=pairedPlatform();if(!target)return;
 const a=box(rows()[selected]),b=box(target),x=Math.min(a.x,b.x),y=Math.min(a.y,b.y);
 const w=Math.max(a.x+a.w,b.x+b.w)-x,h=Math.max(a.y+a.h,b.y+b.h)-y;
 z=Math.max(.15,Math.min(z,(map.clientWidth-48)/w,(map.clientHeight-48)/h));
 center(x+w/2,y+h/2);
};
function choice(){listLandmarks();const r=rows()[selected];$('fields').hidden=!r;$('selection').textContent=r?`${names.get(r[0])} · Record ${selected}`:'Click an object on the map.';const target=pairedPlatform();
 $('pair').hidden=!isSwitch(r?.[0]);$('show-pair').hidden=!target;
 $('pair-label').textContent=target?`Controls ${names.get(target[0])} at tile ${target[1]}, ${target[2]}.`:'No paired platform in this area.';
 if(!r)return;
 $('type').value=r[0];const ns=document.querySelector('.numbers');ns.replaceChildren();
 ['X','Y','Width','Height'].slice(0,r.length-1).forEach((label,i)=>{const l=document.createElement('label');l.textContent=label;const inp=document.createElement('input');inp.type='number';inp.value=r[i+1];inp.min=i>1?1:0;inp.max=[256,128,255,255][i];l.append(inp);ns.append(l);
 inp.onchange=()=>{const v=inp.valueAsNumber;if(!Number.isInteger(v)||!inp.checkValidity()){choice();return;}modify(()=>{r[i+1]=v;});};});}
function checkpoint(){past.push([area,JSON.stringify(rows()),selected]);if(past.length>80)past.shift();future.length=0;}
function changed(){clearRoute();dirty=true;info('Unsaved changes');choice();preview();draw();}
function modify(f){checkpoint();f();changed();}
function undo(from,to){if(!from.length)return;const [a,data,sel]=from.pop();to.push([a,JSON.stringify(levels[a]),a===area?selected:-1]);const switched=a!==area;area=a;$('area').value=a;levels[a]=JSON.parse(data);selected=sel;if(switched)fit();changed();}
$('undo').onclick=()=>undo(past,future);$('redo').onclick=()=>undo(future,past);
$('delete').onclick=()=>{if(selected>0)modify(()=>{rows().splice(selected,1);selected=-1;});};
$('type').onchange=()=>modify(()=>{const r=rows()[selected],v=+$('type').value;r[0]=v;if(v>=70)r.length=3;else if(r.length===3)r.push(1,1);});
$('area').onchange=()=>{clearRoute();area=+$('area').value;selected=-1;terrain.getContext('2d').clearRect(0,0,2048,1024);choice();fit();preview();};
async function preview(){const id=++request;
 try{const res=await fetch('/preview',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({area,records:rows()})});
 if(!res.ok)throw Error((await res.json()).error);const m=new Uint8Array(await res.arrayBuffer());if(id!==request)return;
 tilectx.clearRect(0,0,2048,1024);for(let n=0;n<m.length;n++){const v=m[n];if(v)tilectx.drawImage(tiles,(v%16)*8,(v>>4)*8,8,8,(n%256)*8,(n>>8)*8,8,8);}draw();
 }catch(e){if(id===request)info(e.message);}}
// Passage heights in world pixels from the campaign replay, ordered west to east.
const passageFeet = [[null,920],[920,792],[792,952],[944,920],[920,1000],[1000,null]];
function drawPassages(b){
 const index=order.indexOf(area);
 ctx.save();
 ctx.font='bold 12px sans-serif';ctx.textBaseline='middle';
 passageFeet[index].forEach((feet,side)=>{
  if(feet===null)return;
  const x=((side?b.x+b.w:b.x)-left)*z,y=(feet-8-topY)*z;
  if(x<0||x>map.clientWidth||y<0||y>map.clientHeight)return;
  const label=side?`Area ${index+2} →`:`← Area ${index}`;
  const width=Math.ceil(ctx.measureText(label).width)+12;
  const bx=side?x-width:x,by=Math.max(0,Math.min(map.clientHeight-21,y-22));
  ctx.fillStyle='#102222';ctx.fillRect(bx,by,width,20);
  ctx.strokeStyle='#81ffcf';ctx.lineWidth=1;ctx.strokeRect(bx+.5,by+.5,width-1,19);
  ctx.fillStyle='#afffe3';ctx.fillText(label,bx+6,by+10);
  ctx.beginPath();ctx.arc(x,y,3,0,Math.PI*2);ctx.fill();
 });
 ctx.restore();
}
function draw(){
 if(!ready)return;const w=map.clientWidth,h=map.clientHeight,ratio=devicePixelRatio||1;
 if(map.width!==Math.round(w*ratio)||map.height!==Math.round(h*ratio)){map.width=Math.round(w*ratio);map.height=Math.round(h*ratio);}
 ctx.setTransform(ratio,0,0,ratio,0,0);ctx.fillStyle='#111913';ctx.fillRect(0,0,w,h);ctx.imageSmoothingEnabled=false;
 const b=box(bounds()),sx=(b.x-left)*z,sy=(b.y-topY)*z;
 ctx.save();ctx.beginPath();ctx.rect(sx,sy,b.w*z,b.h*z);ctx.clip();
 if(area===0||area>=4){ctx.fillStyle='#b4a279';ctx.fillRect(sx,sy,b.w*z,b.h*z);if(forest.naturalWidth)ctx.drawImage(forest,0,0,w,h);}
 else{ctx.fillStyle='#000000';ctx.fillRect(sx,sy,b.w*z,b.h*z);}
 ctx.drawImage(terrain,-left*z,-topY*z,2048*z,1024*z);ctx.restore();
 function outline(r,color,fill=false){const a=box(r),x=(a.x-left)*z,y=(a.y-topY)*z,ww=a.w*z,hh=a.h*z;
 if(fill){ctx.fillStyle=color+'55';ctx.fillRect(x,y,ww,hh);}ctx.strokeStyle=color;ctx.strokeRect(x+.5,y+.5,ww-1,hh-1);}
 const icons={67:67,68:68,69:69,70:70,71:71,72:73,73:72,74:104,75:53,76:85,77:87,78:89};
 for(const r of rows().slice(1)){if(r[0]<64)continue;const a=box(r),x=(a.x-left)*z,y=(a.y-topY)*z;if(x>w||y>h||x+a.w*z<0||y+a.h*z<0)continue;
 const cat=r[0]<70?1:r[0]<73?2:r[0]<79?3:4;outline(r,colors[cat],true);if(r[0]<=66){
 for(let j=0;j<a.h;j+=8)for(let i=0;i<a.w;i+=8){
 const u=r[0]===65&&i===a.w-8?160:r[0]===65&&i===0?0:8+((a.x+i)&31);
 const faceY=area===1&&r[0]===64?72+((a.y+j)%24+24)%24:(r[0]-64)*24+((a.y+j)%24+24)%24;
 ctx.drawImage(secretFaces,u,faceY,8,8,x+i*z,y+j*z,8*z,8*z);
 }}
 const v=icons[r[0]];if(v){for(let j=0;j<a.h;j+=8)for(let i=0;i<a.w;i+=8)ctx.drawImage(iconsImage,(v%16)*8,(v>>4)*8,8,8,x+i*z,y+j*z,8*z,8*z);}
 if(r[0]>=91){
  const frame=[0,2,7][r[0]-91];
  ctx.drawImage(hazards,frame*16,0,16,16,x-4*z,y,8*z,8*z);
 }
 else if(r[0]>=87){const row=r[0]-87,cw=humans.width/4,ch=humans.height/4;
 ctx.drawImage(humans,0,row*ch,cw,ch,x-11*z,y-13*z,22*z,22*z);}
 else if(r[0]>=79){const row=[1,0,2,3,2,0,2,3][r[0]-79],cw=enemies.width/4,ch=enemies.height/4;
 ctx.drawImage(enemies,0,row*ch,cw,ch,x-4*z,y-10*z,16*z,18*z);}
 }
 if($('grid').checked&&z>=.75){ctx.beginPath();for(let x=(-left%8)*z;x<w;x+=8*z){ctx.moveTo(x,0);ctx.lineTo(x,h);}for(let y=(-topY%8)*z;y<h;y+=8*z){ctx.moveTo(0,y);ctx.lineTo(w,y);}ctx.strokeStyle='#ffffff25';ctx.stroke();}
 if(highlighting){
  ctx.save();ctx.fillStyle='rgba(10,16,19,.62)';ctx.fillRect(0,0,w,h);
  for(const r of rows().slice(1)){
   const k=r[0];if(!important(k))continue;
   const a=box(r),x=(a.x-left)*z,y=(a.y-topY)*z,ww=a.w*z,hh=a.h*z;
   if(x>w||y>h||x+ww<0||y+hh<0)continue;
   const color=k<70?'#ffbf68':isSwitch(k)?'#6af1ce':k>=85?'#ff8492':'#a9ecff';
   const mw=Math.max(9,ww),mh=Math.max(9,hh);
   ctx.strokeStyle=color;ctx.lineWidth=2;
   ctx.strokeRect(x+(ww-mw)/2-1,y+(hh-mh)/2-1,mw+2,mh+2);
   const v=icons[k];
   if(v!==undefined){
    const size=Math.max(8,8*z);
    ctx.drawImage(iconsImage,(v%16)*8,(v>>4)*8,8,8,x+(ww-size)/2,y+(hh-size)/2,size,size);
   }
  }
  ctx.restore();
 }
 drawRoute();
 const target=pairedPlatform();
 if(target){
  const a=box(rows()[selected]),b=box(target);
  ctx.save();ctx.beginPath();ctx.moveTo((a.x+a.w/2-left)*z,(a.y+a.h/2-topY)*z);
  ctx.lineTo((b.x+b.w/2-left)*z,(b.y+b.h/2-topY)*z);
  ctx.lineWidth=4;ctx.strokeStyle='#162129';ctx.stroke();
  ctx.lineWidth=2;ctx.strokeStyle='#65edff';ctx.setLineDash([6,4]);ctx.stroke();
  ctx.setLineDash([]);ctx.lineWidth=3;outline(target,'#65edff',true);ctx.restore();
 }
 ctx.lineWidth=2;if(selected>0)outline(rows()[selected],'#fff4a8');
 if(drag?.tool==='place')outline(placed(drag.start,drag.end),'#fff4a8',true);
 // Draw pickup labels last at a fixed screen size, including at Fit zoom.
 ctx.save();ctx.font='bold 12px sans-serif';ctx.textBaseline='middle';
 for(const r of rows()){
  if(r[0]!==73&&r[0]!==78)continue;
  const a=box(r),x=(a.x+4-left)*z,y=(a.y+4-topY)*z;
  if(x<0||y<0||x>w||y>h)continue;
  const label=r[0]===73?'KEY':'BOMBS',color=r[0]===73?'#ffdb60':'#ff9675';
  const iconSpace=r[0]===73?18:0;
  const width=Math.ceil(ctx.measureText(label).width)+10+iconSpace;
  const bx=Math.max(1,Math.min(w-width-1,x-width/2));
  const by=y>=27?y-25:y+7;
  ctx.fillStyle=color;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(x-3,by<y?by+18:by);ctx.lineTo(x+3,by<y?by+18:by);ctx.fill();
  ctx.fillStyle='#181b20';ctx.fillRect(bx,by,width,18);
  ctx.strokeStyle=color;ctx.lineWidth=1;ctx.strokeRect(bx,by,width,18);
  if(iconSpace)ctx.drawImage(iconsImage,64,32,8,8,bx+3,by+1,16,16);
  ctx.fillStyle=color;ctx.fillText(label,bx+5+iconSpace,by+9);
 }
 ctx.restore();
 drawPassages(b);
 ctx.lineWidth=1;$('zoom').textContent=Math.round(z*100)+'%';$('undo').disabled=!past.length;$('redo').disabled=!future.length;
}
function pos(e){const r=map.getBoundingClientRect(),sx=e.clientX-r.left,sy=e.clientY-r.top;return {sx,sy,x:Math.floor((left+sx/z)/8)+1,y:Math.floor((topY+sy/z)/8)+1};}
const clamp=(v,l,h)=>Math.max(l,Math.min(v,h));
function placed(a,b){const k=+$('kind').value,x=clamp(a.x,1,256),y=clamp(a.y,1,128);if(k>=70)return[k,x,y];const xx=clamp(b.x,1,256),yy=clamp(b.y,1,128);return[k,Math.min(x,xx),Math.min(y,yy),Math.min(255,Math.abs(xx-x)+1),Math.abs(yy-y)+1];}
map.onpointerdown=e=>{if(!ready||busy)return;map.focus();const p=pos(e),t=space||e.button===1?'pan':tool;map.setPointerCapture(e.pointerId);drag={tool:t,start:p,end:p,left,topY};if(t==='select'){
 const hits=[];rows().forEach((r,i)=>{if(i&&p.x>=r[1]&&p.y>=r[2]&&p.x<r[1]+(r[3]||1)&&p.y<r[2]+(r[4]||1))hits.unshift(i);});
 selected=(e.altKey&&hits.includes(selected)?hits[(hits.indexOf(selected)+1)%hits.length]:hits[0])??-1;if(selected>0)drag.orig=rows()[selected].slice();choice();}draw();};
map.onpointermove=e=>{if(!ready)return;const p=pos(e);$('coords').textContent=`Tile ${p.x}, ${p.y}`;if(!drag)return;drag.end=p;
 if(drag.tool==='pan'){left=drag.left-(p.sx-drag.start.sx)/z;topY=drag.topY-(p.sy-drag.start.sy)/z;}
 if(drag.tool==='select'&&drag.orig&&(p.x!==drag.start.x||p.y!==drag.start.y||drag.moved)){
 if(!drag.moved){clearRoute();checkpoint();drag.moved=true;}const r=rows()[selected];r[1]=clamp(drag.orig[1]+p.x-drag.start.x,0,256);r[2]=clamp(drag.orig[2]+p.y-drag.start.y,0,128);}
 draw();};
map.onpointerup=e=>{if(!drag)return;const d=drag;drag=null;if(d.tool==='place'){modify(()=>{rows().push(placed(d.start,pos(e)));selected=rows().length-1;});}else if(d.moved)changed();else draw();};
map.onpointercancel=()=>{if(drag?.moved)changed();drag=null;draw();};
map.onwheel=e=>{e.preventDefault();const p=pos(e);zoom(e.deltaY<0?1.18:1/1.18,p.sx,p.sy);};
document.onkeydown=e=>{if(!ready||busy||$('player').open||/INPUT|SELECT/.test(e.target.tagName))return;if(e.code==='Space'){space=true;e.preventDefault();}if(e.key==='Delete')$('delete').click();if((e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==='z'){e.preventDefault();undo(e.shiftKey?future:past,e.shiftKey?past:future);}};
document.onkeyup=e=>{if(e.code==='Space')space=false;};window.onblur=()=>space=false;
window.onbeforeunload=e=>{if(dirty){e.preventDefault();e.returnValue='';}};
async function persist(action){if(busy)return;busy=true;document.querySelector('main').inert=true;$('save').disabled=$('build').disabled=true;info(action==='build'?'Building XEX…':'Saving…');
 try{const response=await fetch('/'+action,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({revision,levels})});const result=await response.json();if(result.revision){revision=result.revision;dirty=false;}if(result.error)throw Error(result.error);info(action==='build'?'Build ready to download':'Saved');}
 catch(e){info(e.message);}finally{busy=false;document.querySelector('main').inert=false;$('save').disabled=$('build').disabled=false;}}
$('save').onclick=()=>persist('save');$('build').onclick=()=>persist('build');
new ResizeObserver(draw).observe(map);
(async()=>{try{tiles.src='/tiles.png';secretFaces.src='/secret-faces.png';forest.src='/forest.png';enemies.src='/enemies.png';hazards.src='/hazards.png';humans.src='/humans.png';iconsImage.src='/icons.png';const [data]=await Promise.all([fetch('/project').then(r=>r.json()),tiles.decode(),secretFaces.decode(),forest.decode(),enemies.decode(),hazards.decode(),humans.decode(),iconsImage.decode()]);levels=data.levels;revision=data.revision;ready=true;$('solve').disabled=false;$('play').disabled=false;center(380,Math.min(965,1016-map.clientHeight/(2*z)));info('Saved');window.dispatchEvent(new Event('editor-ready'));await preview();}catch(e){info(e.message);}})();
let routeWorker=null,routePoints=[],partialRoute=false;
function clearRoute(){
 if(routeWorker)routeWorker.terminate();
 routeWorker=null;routePoints=[];partialRoute=false;
 $('solve').textContent='Solve level';$('route-status').hidden=true;
}
$('solve').onclick=()=>{
 if(!ready)return;
 if(routeWorker||!$('route-status').hidden){clearRoute();draw();return;}
 const status=$('route-status'),worker=new Worker('/solver.js');
 routeWorker=worker;status.hidden=false;status.textContent='Preparing the current area…';
 $('solve').textContent='Cancel solve';
 worker.onmessage=({data})=>{
  if(worker!==routeWorker)return;
  status.textContent=data.message;
  if(!data.done)return;
  routePoints=data.points||[];partialRoute=!!data.partial;
  worker.terminate();routeWorker=null;$('solve').textContent='Hide route';
  if(routePoints.length>1)fit();else draw();
 };
 worker.onerror=()=>{clearRoute();status.hidden=false;status.textContent='Route search could not run. Refresh and try again.';$('solve').textContent='Dismiss';};
 worker.postMessage({area,levels});
};
function drawRoute(){
 if(routePoints.length<2)return;
 ctx.save();ctx.lineJoin='round';ctx.lineCap='round';ctx.beginPath();
 const coords=([x,y])=>[(x-left)*z,(y-topY-5)*z];
 routePoints.forEach((p,i)=>{const [x,y]=coords(p);if(i)ctx.lineTo(x,y);else ctx.moveTo(x,y);});
 ctx.strokeStyle='#142321';ctx.lineWidth=5;ctx.stroke();
 const color=partialRoute?'#ffbf68':'#74ffd0';
 ctx.strokeStyle=color;ctx.lineWidth=2.5;ctx.stroke();
 // Show travel direction even where the path doubles back.
 let travelled=0;
 for(let i=1;i<routePoints.length;i++){
  const [x,y]=coords(routePoints[i]),[u,v]=coords(routePoints[i-1]);
  travelled+=Math.hypot(x-u,y-v);if(travelled<65)continue;
  travelled=0;ctx.save();ctx.translate(x,y);ctx.rotate(Math.atan2(y-v,x-u));
  ctx.beginPath();ctx.moveTo(-6,-4);ctx.lineTo(1,0);ctx.lineTo(-6,4);ctx.stroke();ctx.restore();
 }
 ctx.font='bold 12px sans-serif';ctx.textBaseline='middle';
 for(const [p,label] of [[routePoints[0],'START'],[routePoints[routePoints.length-1],partialRoute?'SEARCH LIMIT':'GOAL']]){
  const [x,y]=coords(p),w=ctx.measureText(label).width+8;
  ctx.fillStyle=color;ctx.beginPath();ctx.arc(x,y,4,0,Math.PI*2);ctx.fill();
  const bx=Math.min(map.clientWidth-w,Math.max(0,x-w/2));
  ctx.fillStyle='#142321';ctx.fillRect(bx,y-22,w,16);ctx.fillStyle=color;ctx.fillText(label,bx+4,y-14);
 }
 ctx.restore();
}

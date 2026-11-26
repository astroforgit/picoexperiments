const $ = id => document.getElementById(id);
const names = ['','Fighter','Battery A','Battery B','Fan ship','Missile pod','Wing A','Wing B','Heavy ship','Midboss','Turret','Walker','Stage controller'];
const hullNames = {forkwing:'Forkwing',crescent:'Crescent',trilobite:'Trilobite','twin-hull':'Twin Hull',pincer:'Pincer',arrowhead:'Arrowhead','ring-drone':'Ring Drone','crab-dreadnought':'Crab Dreadnought','fortress-carrier':'Fortress Carrier','manta-mothership':'Manta Mothership'};
const typeOf = e => M.configs[e.cfg].type;
const clamp = (v,a,b) => Math.min(b,Math.max(a,v));
const integer = (v,a,b) => Number.isInteger(v) && v>=a && v<=b;
const owns = (obj,key) => Object.prototype.hasOwnProperty.call(obj,key);
const copy = v => JSON.parse(JSON.stringify(v));
const images = {};
function preload(src) {
  if (!images[src]) { const im = new Image(); images[src]=im; im.onload=paint; im.src=src; }
  return images[src];
}
let wave=0, last=null;
const initial=M.events.map((e,id)=>{
  if (!last || e.cfg!==last.cfg || last.scroll-e.scroll>26) wave++;
  last=e;
  return {...e,id,wave};
});
let project={version:1,events:initial,hp:Object.fromEntries(Object.entries(M.configs).map(([k,v])=>[k,v.hp])),skins:{}};
let selected=0,center=initial[0].scroll,history=[],markers=[],drag=null;
const current=()=>project.events.find(e=>e.id===selected);
const ordered=()=>[...project.events].sort((a,b)=>b.scroll-a.scroll);
const members=id=>ordered().filter(e=>e.wave===id);
const nextId=()=>1+Math.max(...project.events.map(e=>e.id));
const nextWave=()=>1+Math.max(...project.events.map(e=>e.wave));
function note(text){$('status').textContent=text;}
function remember(){history.push([copy(project),selected,center]);if(history.length>40)history.shift();}
function check(p){
  if(!p || p.version!==1 || !Array.isArray(p.events) || !p.events.length || p.events.length>M.capacity)throw Error('Project exceeds the available spawn slots or has an unknown format.');
  const ids=new Set();
  for(const e of p.events){
    if(!e || !integer(e.id,0,1e8) || ids.has(e.id) || !integer(e.wave,1,1e8) || !Number.isInteger(e.cfg) || !owns(M.configs,e.cfg) || !integer(e.x,0,120) || !integer(e.scroll,65,5988) || !integer(e.dx,-255,255) || !integer(e.dy,-255,255))throw Error('Invalid spawn coordinates, profile or identifier.');
    ids.add(e.id);
  }
  if(!p.hp || !p.skins || typeof p.skins!=='object' || Array.isArray(p.skins))throw Error('Missing profile settings.');
  for(const id of Object.keys(M.configs)){const hp=p.hp[id];if(!integer(hp,1,65535) || hp%256===0)throw Error('Health must be 1 to 65535 and cannot be a multiple of 256 (6502 health sentinel).');}
  for(const [t,s] of Object.entries(p.skins))if(!owns(M.types,t)||Number(t)>11||!owns(M.art,s))throw Error('Unknown hull assignment.');
  for(const [t,min,max] of [[9,1665,5988],[11,65,1663]]){
    const bosses=p.events.filter(e=>typeOf(e)===t);
    if(bosses.length!==1 || !integer(bosses[0].scroll,min,max))throw Error('Keep one '+names[t]+' in its stage section (scroll '+min+' to '+max+').');
  }
}
function edit(fn,message){
  const before=copy(project), prior=selected, pos=center;
  try {fn();check(project);history.push([before,prior,pos]);if(history.length>40)history.shift();render();note(message);}
  catch(err){project=before;selected=prior;center=pos;render();note(err.message);}
}
function choose(e,follow=true){selected=e.id;if(follow)center=e.scroll;render();}
function option(value,text){return new Option(text,value);}
function defaultHull(e){return M.configs[e.cfg].skin;}
function icon(e){const t=typeOf(e),skin=project.skins[t]||defaultHull(e);return skin?M.art[skin].icon:M.types[t].icon;}
function render(){
  const e=current(), t=typeOf(e), list=ordered(), groups=[...new Set(list.map(a=>a.wave))];
  $('waves').replaceChildren(...groups.map((id,i)=>{let a=list.find(r=>r.wave===id);return option(id,String(i+1).padStart(2,'0')+'  /  '+names[typeOf(a)]+'  /  '+a.scroll);}));
  $('waves').value=e.wave;
  $('list').replaceChildren(...members(e.wave).map(a=>{
    let b=document.createElement('button'),im=new Image(),name=document.createElement('span'),pos=document.createElement('small');
    b.className='spawn'+(a.id===e.id?' sel':''); im.src=icon(a);im.alt='';name.textContent=names[typeOf(a)];pos.textContent=a.scroll;
    b.append(im,name,pos);b.onclick=()=>choose(a);return b;
  }));
  for(const k of ['x','scroll','dx','dy'])$(k).value=e[k];
  $('profile').value=e.cfg;$('hp').value=project.hp[e.cfg];
  $('profileNote').textContent='Health applies to '+list.filter(a=>a.cfg===e.cfg).length+' spawns using profile '+e.cfg+'.';
  $('hullNote').textContent=t<=11?'Applies to all '+names[t]+' spawns. '+(t===11?'Walker feet and turrets use the original parts. ':'')+'Current hull: '+(hullNames[project.skins[t]||defaultHull(e)]||'original')+'.':'This multipart or controller profile uses its original graphics.';
  for(const b of document.querySelectorAll('.hull')){b.disabled=t>11;b.classList.toggle('active',project.skins[t]===b.dataset.key);}
  $('originalIcon').src=defaultHull(e)?M.art[defaultHull(e)].icon:M.types[t].icon;$('original').disabled=!project.skins[t];$('undo').disabled=!history.length;
  $('stats').textContent=groups.length+' waves  /  '+list.length+' of '+M.capacity+' spawn slots';
  $('scrollbar').value=5988-center;paint();
}
function paint(){
  const canvas=$('map'),ctx=canvas.getContext('2d'),map=preload(M.map),e=current();
  const start=clamp(center-64,0,5988);
  ctx.setTransform(3,0,0,3,0,0);ctx.imageSmoothingEnabled=false;ctx.fillStyle='#17221c';ctx.fillRect(0,0,128,128);
  if(map.complete && map.naturalWidth)ctx.drawImage(map,0,start,128,128,0,0,128,128);
  ctx.fillStyle='rgba(10,20,17,.40)';ctx.fillRect(0,0,128,128);
  markers=ordered().filter(a=>a.scroll>=start && a.scroll<start+128).sort((a,b)=>Number(a.id===e.id)-Number(b.id===e.id)).map(a=>{
    const x=clamp(a.x,4,123),y=clamp(a.scroll-start,4,123),im=preload(icon(a));
    if(im.complete && im.naturalWidth){const scale=10/Math.max(im.naturalWidth,im.naturalHeight);const w=Math.max(3,Math.round(im.naturalWidth*scale)),h=Math.max(3,Math.round(im.naturalHeight*scale));ctx.drawImage(im,Math.round(x-w/2),Math.round(y-h/2),w,h);}
    ctx.strokeStyle=a.id===selected?'#d3ff83':a.wave===e.wave?'#eee7cb':'#94a296';ctx.lineWidth=a.id===selected?1:.4;
    ctx.strokeRect(x-5.5,y-5.5,11,11);return {a,x,y};
  });
  if($('showPlayer').checked){
    const ship=preload(M.player);
    if(ship.complete && ship.naturalWidth)ctx.drawImage(ship,64-Math.floor(ship.width/2),110-Math.floor(ship.height/2));
  }
  $('coords').textContent='SCROLL '+center;
}
$('profile').replaceChildren(...Object.entries(M.configs).map(([id,c])=>option(id,names[c.type]+' / script '+c.pattern+' / #'+id)));
for(const [key,name] of Object.entries(hullNames)){
  const b=document.createElement('button'),im=new Image();im.alt='';im.src=M.art[key].icon;b.className='hull';b.dataset.key=key;b.append(im,name);
  b.onclick=()=>edit(()=>{project.skins[typeOf(current())]=key;},name+' hull assigned.');(M.art[key].size===48?$('bossShelf'):$('shelf')).append(b);
}
$('original').onclick=()=>edit(()=>{delete project.skins[typeOf(current())];},'Original hull restored.');
$('logo').src=M.player;
$('showPlayer').onchange=paint;
$('waves').onchange=()=>choose(members(Number($('waves').value))[0]);
$('scrollbar').oninput=()=>{center=5988-Number($('scrollbar').value);paint();};
for(const k of ['x','scroll','dx','dy','profile','hp'])$(k).onchange=()=>edit(()=>{
 const v=$(k).valueAsNumber ?? Number($(k).value),e=current();
 if(k==='hp')project.hp[e.cfg]=v;else if(k==='profile')e.cfg=v;else e[k]=v;
 if(k==='scroll')center=v;
},'Changes applied.');
function add(clone,whole){
  edit(()=>{
    const e=current(),items=whole?members(e.wave):[e], wid=clone?nextWave():e.wave;
    let id=nextId();
    for(const item of items){
      const a={...item,id:id++,wave:wid,scroll:clamp(item.scroll-(clone?16:4),65,5988)};
      if(typeOf(a)===9 || typeOf(a)===11)a.cfg=0;
      project.events.push(a);if(item===items[0]){selected=a.id;center=a.scroll;}
    }
  },'Spawn sequence added.');
}
$('add').onclick=()=>add(false,false);$('newWave').onclick=()=>add(true,false);$('cloneWave').onclick=()=>add(true,true);
$('remove').onclick=()=>edit(()=>{let e=current(),others=ordered().filter(a=>a.id!==selected);project.events=project.events.filter(a=>a.id!==selected);let nearest=others.find(a=>a.wave===e.wave)||others[0];if(!nearest)throw Error('Keep at least one spawn.');selected=nearest.id;center=nearest.scroll;},'Spawn removed.');
$('move').onclick=()=>edit(()=>{const x=$('shiftX').valueAsNumber,y=$('shiftY').valueAsNumber;for(const a of members(current().wave)){a.x+=x;a.scroll+=y;}center=current().scroll;},'Wave moved.');
$('undo').onclick=()=>{if(history.length){[project,selected,center]=history.pop();render();note('Edit undone.');}};
const canvas=$('map');
function point(ev){const r=canvas.getBoundingClientRect();return {x:(ev.clientX-r.left)*128/r.width,y:(ev.clientY-r.top)*128/r.height};}
canvas.onpointerdown=ev=>{let p=point(ev),hit=[...markers].reverse().find(m=>Math.abs(m.x-p.x)<=6&&Math.abs(m.y-p.y)<=6);if(!hit)return;choose(hit.a,false);drag={p,id:hit.a.id,x:hit.a.x,y:hit.a.scroll};canvas.setPointerCapture(ev.pointerId);};
canvas.onpointerup=ev=>{if(!drag)return;let p=point(ev),d=drag;drag=null;let x=Math.round(p.x-d.p.x),y=Math.round(p.y-d.p.y);if(x||y)edit(()=>{current().x=clamp(d.x+x,0,120);current().scroll=clamp(d.y+y,65,5988);},'Spawn moved.');};
canvas.onpointercancel=()=>{drag=null;};
function download(name,data,type){const url=URL.createObjectURL(new Blob([data],{type})),a=document.createElement('a');a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),2000);}
$('save').onclick=()=>{download('praxis-waves.json',JSON.stringify(project,null,2),'application/json');note('Project saved.');};
$('open').onclick=()=>$('file').click();
$('file').onchange=async ev=>{try{const p=JSON.parse(await ev.target.files[0].text());check(p);remember();project=p;choose(ordered()[0]);note('Project opened.');}catch(err){note(err.message);}finally{ev.target.value='';}};
function executable(){
  check(project);
  const bytes=Uint8Array.from(atob(M.xex),c=>c.charCodeAt(0)),list=ordered();
  const put=(key,i,value)=>{bytes[M.cpu[key]+i]=value&255;};
  for(let i=0;i<M.capacity;i++){
    const e=list[i];
    put('spawntype',i,e?typeOf(e):255);put('worldlo',i,e?e.scroll:0);put('worldhi',i,e?e.scroll>>8:0);
    if(!e)continue;
    put('spawnx',i,e.x);put('event_cfg',i,e.cfg);
    for(const k of ['dx','dy']){put('entry_'+k,i,e[k]);put('entry_'+k+'_hi',i,e[k]>>8);}
  }
  M.checkpoints.forEach((scroll,i)=>{let n=list.findIndex(e=>e.scroll<=scroll);if(n<0)n=list.length;put('restart_event_lo',i,n);put('restart_event_hi',i,n>>8);});
  for(const id of Object.keys(M.configs)){const v=project.hp[id];put('cfg_hp',Number(id),v);put('cfg_hp_hi',Number(id),v>>8);}
  for(const [t,key] of Object.entries(project.skins)){
    const art=M.art[key];
    for(const [[base,w,h],[flash]] of M.types[t].poses){
      for(let y=0;y<h;y++)for(let x=0;x<w;x++){
        const c=art.pixels[Math.floor((y+.5)*art.size/h)*art.size+Math.floor((x+.5)*art.size/w)];
        for(const [addr,ink] of [[base,c],[flash,c?39:0]]){let a=addr+y*w+x;bytes[M.banks[a>>12]+(a&4095)]=ink;}
      }
    }
  }
  return bytes;
}
$('build').onclick=()=>{try{download('praxis-custom.xex',executable(),'application/octet-stream');note('Atari XEX exported.');}catch(err){note(err.message);}};
render();

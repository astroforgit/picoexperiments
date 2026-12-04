const $ = id => document.getElementById(id);
const names = ['','Fighter','Battery A','Battery B','Fan ship','Missile pod','Wing A','Wing B','Heavy ship','Midboss','Turret','Walker','Walker foot'];
const hullNames = {forkwing:'Forkwing',crescent:'Crescent',trilobite:'Trilobite','twin-hull':'Twin Hull',pincer:'Pincer',arrowhead:'Arrowhead','ring-drone':'Ring Drone','crab-dreadnought':'Crab Dreadnought','fortress-carrier':'Fortress Carrier','manta-mothership':'Manta Mothership'};
const roles = [
  '', 'Air fighter. Its encounter script controls the approach and firing run.',
  'Ground battery with a left-offset gun mount. Occasionally fires a three-shot aimed fan.',
  'Ground battery with a right-offset gun mount. Occasionally fires a three-shot aimed fan.',
  'Air skimmer with a broad wing and a rotating projectile fan.',
  'Air missile carrier with two lower launch points.',
  'Asymmetric air wing with two offset emitters. Paired with the opposite-handed craft.',
  'Opposite-handed air wing with mirrored emitter positions.',
  'Heavy air carrier with four independently mounted parts.',
  'Midboss core with side assemblies and forward weapons.',
  'Narrow ground emplacement. Its long base follows the terrain.',
  'Final walker body. Four weapon mounts and two separately drawn feet surround this hull.',
  'A visible walker foot. The two foot scripts position the legs independently.'
];
const previousChoices = {1:['forkwing','pincer','arrowhead','ring-drone'],4:['crescent'],5:['trilobite'],9:['twin-hull'],11:['crab-dreadnought','fortress-carrier','manta-mothership']};
function hullName(key){return hullNames[key] || (key.startsWith('salvage-')?'Salvage ':'Abyss ')+names[Number(key.split('-')[1])];}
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
let project={version:1,events:initial,hp:Object.fromEntries(Object.entries(M.configs).map(([k,v])=>[k,v.hp])),skins:{...M.defaults}};
let selected=0,center=initial[0].scroll,history=[],markers=[],drag=null;
const current=()=>project.events.find(e=>e.id===selected);
const ordered=()=>[...project.events].sort((a,b)=>b.scroll-a.scroll);
const members=id=>ordered().filter(e=>e.wave===id);
const nextId=()=>1+Math.max(...project.events.map(e=>e.id));
const nextWave=()=>1+Math.max(...project.events.map(e=>e.wave));
function note(text){$('status').textContent=text;}
function remember(){history.push([copy(project),selected,center]);if(history.length>40)history.shift();}
function check(p){
  if(p?.playerShip!==undefined && !owns(M.playerShips,p.playerShip))throw Error('Unknown player ship.');
  if(!p || p.version!==1 || !Array.isArray(p.events) || !p.events.length || p.events.length>M.capacity)throw Error('Project exceeds the available spawn slots or has an unknown format.');
  const ids=new Set();
  for(const e of p.events){
    if(!e || !integer(e.id,0,1e8) || ids.has(e.id) || !integer(e.wave,1,1e8) || !Number.isInteger(e.cfg) || !owns(M.configs,e.cfg) || !integer(e.x,0,120) || !integer(e.scroll,65,5988) || !integer(e.dx,-255,255) || !integer(e.dy,-255,255))throw Error('Invalid spawn coordinates, profile or identifier.');
    ids.add(e.id);
  }
  if(!p.hp || !p.skins || typeof p.skins!=='object' || Array.isArray(p.skins))throw Error('Missing profile settings.');
  for(const id of Object.keys(M.configs)){const hp=p.hp[id];if(!integer(hp,1,65535) || hp%256===0)throw Error('Health must be 1 to 65535 and cannot be a multiple of 256 (6502 health sentinel).');}
  for(const [t,s] of Object.entries(p.skins)){
    if(!owns(M.types,t)||(s!=='original'&&!owns(M.art,s)))throw Error('Unknown hull assignment.');
    if(/^(salvage|abyss)-/.test(s) && s.split('-')[1]!==t)throw Error('Hull does not fit this enemy type.');
  }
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
function choose(e,follow=true){selected=e.id;hangarType=typeOf(e);if(follow)center=e.scroll;render();}
function option(value,text){return new Option(text,value);}
function defaultHull(e){return M.configs[e.cfg].skin;}
function icon(e){const t=typeOf(e),skin=project.skins[t]||defaultHull(e);return skin && skin!=='original'?M.art[skin].icon:M.types[t].icon;}
let hangarType=typeOf(current());
function renderHangar(){
  const t=hangarType,info=M.types[t],assigned=project.skins[t];
  const wave=typeOf(current())===t?defaultHull(current()):null;
  const active=assigned || wave || 'original';
  $('hangarType').value=t;
  $('role').textContent=info.width+' x '+info.height+' px. '+roles[t];
  $('hullNote').textContent='Selection applies to every '+names[t]+' spawn. '+(!assigned && t===1?'Wave defaults are active.':'');
  const choices=['original','salvage-'+t,'abyss-'+t,...(previousChoices[t]||[])];
  if(assigned && !choices.includes(assigned))choices.push(assigned);
  $('shelf').replaceChildren(...choices.map(key=>{
    const b=document.createElement('button'),im=new Image();
    const label=key==='original'?'Cartridge original':hullName(key);
    b.className='hull';b.dataset.key=key;b.setAttribute('aria-pressed',String(key===active));
    im.alt='';im.src=key==='original'?info.icon:M.art[key].icon;
    const scale=Math.min(3,88/info.width,56/info.height);
    im.style.width=Math.round(info.width*scale)+'px';im.style.height=Math.round(info.height*scale)+'px';
    b.append(im,label);
    b.onclick=()=>edit(()=>{project.skins[t]=key;},label+' assigned to '+names[t]+'.');
    return b;
  }));
  $('defaults').disabled=assigned===M.defaults[t];
}
const pilotNames={kestrel:'Kestrel','luna-ray':'Luna Ray',interceptor:'Interceptor',sunhammer:'Sunhammer',needlefin:'Needlefin','blue-wasp':'Blue Wasp'};
function pilotIcon(){
  return M.playerShips[project.playerShip || M.defaultPilot].previews[M.playerFlight.cruise[1][0]];
}
function renderPilots(){
  const poses=M.playerFlight[$('pilotMotion').value][Number($('pilotBank').value)];
  $('pilotShips').replaceChildren(...Object.keys(M.playerShips).map((id,index)=>{
    const name=pilotNames[id];
    const button=document.createElement('button'), preview=document.createElement('span');
    button.setAttribute('aria-pressed',String((project.playerShip || M.defaultPilot)===id));
    preview.className='pilot-anim';
    for(const pose of poses){
      const im=new Image(), [,w,h]=M.playerPoses[pose];
      im.src=M.playerShips[id].previews[pose];im.width=w*4;im.height=h*4;im.alt='';
      preview.append(im);
    }
    const portrait=new Image();
    portrait.src=M.crew[name].portrait;
    portrait.alt='';portrait.width=72;portrait.style.imageRendering='pixelated';
    const pilot=document.createElement('small');
    pilot.style.display='block';pilot.textContent=M.crew[name].name;
    button.append(portrait,preview,(index+1)+' · '+name,pilot);
    button.onclick=()=>edit(()=>{project.playerShip=id;},name+' selected.');
    return button;
  }));
  $('logo').src=pilotIcon();
}
$('pilotBank').onchange=$('pilotMotion').onchange=renderPilots;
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
  renderPilots();renderHangar();$('undo').disabled=!history.length;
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
    const ship=preload(pilotIcon());
    if(ship.complete && ship.naturalWidth)ctx.drawImage(ship,64-Math.floor(ship.width/2),110-Math.floor(ship.height/2));
  }
  $('coords').textContent='SCROLL '+center;
}
$('profile').replaceChildren(...Object.entries(M.configs).map(([id,c])=>option(id,names[c.type]+' / script '+c.pattern+' / #'+id)));
$('hangarType').replaceChildren(...Object.keys(M.types).map(t=>option(t,names[t])));
$('hangarType').onchange=()=>{hangarType=Number($('hangarType').value);renderHangar();};
$('defaults').onclick=()=>edit(()=>{if(M.defaults[hangarType])project.skins[hangarType]=M.defaults[hangarType];else delete project.skins[hangarType];},'Wave defaults restored.');

$('showPlayer').onchange=paint;
$('waves').onchange=()=>choose(members(Number($('waves').value))[0]);
$('scrollbar').oninput=()=>{center=5988-Number($('scrollbar').value);paint();};
for(const k of ['x','scroll','dx','dy','profile','hp'])$(k).onchange=()=>edit(()=>{
 const v=$(k).valueAsNumber ?? Number($(k).value),e=current();
 if(k==='hp')project.hp[e.cfg]=v;else if(k==='profile')e.cfg=v;else e[k]=v;
 if(k==='profile')hangarType=typeOf(e);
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
$('save').onclick=()=>{download('infected-saturn-waves.json',JSON.stringify(project,null,2),'application/json');note('Project saved.');};
$('open').onclick=()=>$('file').click();
$('file').onchange=async ev=>{try{const p=JSON.parse(await ev.target.files[0].text());if(p?.playerShip==='lamplighter')p.playerShip=M.defaultPilot;check(p);remember();project=p;choose(ordered()[0]);note('Project opened.');}catch(err){note(err.message);}finally{ev.target.value='';}};
function executable(){
  check(project);
  const bytes=Uint8Array.from(atob(M.xex),c=>c.charCodeAt(0)),list=ordered();
  const put=(key,i,value)=>{bytes[M.cpu[key]+i]=value&255;};
  for(let i=0;i<M.capacity;i++){
    const e=list[i];
    put('spawntype',i,e?typeOf(e):255);put('worldlo',i,e?e.scroll:0);put('worldhi',i,e?e.scroll>>8:0);
    if(!e)continue;
    put('spawnx',i,e.x);put('event_cfg',i,e.cfg|(!i||e.wave!==list[i-1].wave||[9,11,12].includes(typeOf(e))?128:0));
    for(const k of ['dx','dy']){put('entry_'+k,i,e[k]);put('entry_'+k+'_hi',i,e[k]>>8);}
  }
  for(const id of Object.keys(M.configs)){const v=project.hp[id];put('cfg_hp',Number(id),v);put('cfg_hp_hi',Number(id),v>>8);}
  for(const [t,key] of Object.entries(project.skins)){
    if(key==='original'){
      if(Number(t)===1)for(const [id,c] of Object.entries(M.configs))if(c.type===1)put('fighter_skin',Number(id),0);
      continue;
    }
    const art=M.art[key];
    for(const [[base,w,h],[flash],overlay] of M.types[t].poses){
      for(let y=0;y<h;y++)for(let x=0;x<w;x++){
        const c=art.pixels[Math.floor((y+.5)*art.height/h)*art.width+Math.floor((x+.5)*art.width/w)];
        for(const [addr,ink] of (base===flash?[[base,c]]:[[base,c],[flash,c?39:0]])){let a=addr+y*w+x;bytes[M.banks[a>>12]+(a&4095)]=ink;}
      }
      for(const [j,ink] of overlay){
        const a=base+j;bytes[M.banks[a>>12]+(a&4095)]=ink;
        if(base!==flash){const b=flash+j;bytes[M.banks[b>>12]+(b&4095)]=39;}
      }
    }
  }
  put('starting_pilot',0,Object.keys(M.playerShips).indexOf(project.playerShip || M.defaultPilot));
  return bytes;
}
$('build').onclick=()=>{try{download('infected-saturn-custom.xex',executable(),'application/octet-stream');note('Atari XEX exported.');}catch(err){note(err.message);}};
render();

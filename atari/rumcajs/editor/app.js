'use strict';
const $=id=>document.getElementById(id);
const groups={
 Terrain:['Ground','Ledge','High ledge','Earth','Left bank','Right bank','Narrow ledge','Cave brick wall','Capped cave bricks','Limestone shelf','Cave stone column','Knotted hemp rope','Open ledge','Grass','Vine','Flowers','Cloud A','Cloud B','Shrubs'].map((name,i)=>[i+1,name]),
 Platforms:[[64,'Secret wall A'],[65,'Secret wall B'],[66,'Secret wall C'],[67,'Breakable wall'],[68,'Timber lift'],[69,'Oak bridge']],
 Switches:[[70,'Reverse switch'],[71,'Forward switch'],[72,'Locked switch']],
 Pickups:[[73,'Key'],[74,'Golden acorn'],[75,'Firefly lantern checkpoint'],[76,'Gingerbread heart'],[77,'Flintlock pistol'],[78,'Bombs']],
 Enemies:[[79,'Chestnut spider'],[80,'Ladybird beetle'],[81,'Stag beetle'],[82,'Hopping orb-weaver'],[83,'Hopping stag beetle'],[84,'Ladybird patrol'],[85,'Stag guardian'],[86,'Orb-weaver guardian']],
 'Human enemies':[[87,'Courtier'],[88,'Black-clad henchman'],[89,'Bluecoat soldier'],[90,'Plumed officer']]
};
const names=new Map(Object.values(groups).flat()),colors=['#eec576','#f4ac63','#9be4bf','#a4e7ef','#fb9394'];
const order=[5,4,0,1,2,3],map=$('map'),ctx=map.getContext('2d');
const terrain=document.createElement('canvas');terrain.width=2048;terrain.height=1024;
const tilectx=terrain.getContext('2d'),tiles=new Image(),forest=new Image(),enemies=new Image(),humans=new Image(),iconsImage=new Image(),secretFaces=new Image();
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
function choice(){const r=rows()[selected];$('fields').hidden=!r;$('selection').textContent=r?`${names.get(r[0])} · Record ${selected}`:'Click an object on the map.';if(!r)return;
 $('type').value=r[0];const ns=document.querySelector('.numbers');ns.replaceChildren();
 ['X','Y','Width','Height'].slice(0,r.length-1).forEach((label,i)=>{const l=document.createElement('label');l.textContent=label;const inp=document.createElement('input');inp.type='number';inp.value=r[i+1];inp.min=i>1?1:0;inp.max=[256,128,255,255][i];l.append(inp);ns.append(l);
 inp.onchange=()=>{const v=inp.valueAsNumber;if(!Number.isInteger(v)||!inp.checkValidity()){choice();return;}modify(()=>{r[i+1]=v;});};});}
function checkpoint(){past.push([area,JSON.stringify(rows()),selected]);if(past.length>80)past.shift();future.length=0;}
function changed(){dirty=true;info('Unsaved changes');choice();preview();draw();}
function modify(f){checkpoint();f();changed();}
function undo(from,to){if(!from.length)return;const [a,data,sel]=from.pop();to.push([a,JSON.stringify(levels[a]),a===area?selected:-1]);const switched=a!==area;area=a;$('area').value=a;levels[a]=JSON.parse(data);selected=sel;if(switched)fit();changed();}
$('undo').onclick=()=>undo(past,future);$('redo').onclick=()=>undo(future,past);
$('delete').onclick=()=>{if(selected>0)modify(()=>{rows().splice(selected,1);selected=-1;});};
$('type').onchange=()=>modify(()=>{const r=rows()[selected],v=+$('type').value;r[0]=v;if(v>=70)r.length=3;else if(r.length===3)r.push(1,1);});
$('area').onchange=()=>{area=+$('area').value;selected=-1;terrain.getContext('2d').clearRect(0,0,2048,1024);choice();fit();preview();};
async function preview(){const id=++request;
 try{const res=await fetch('/preview',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({area,records:rows()})});
 if(!res.ok)throw Error((await res.json()).error);const m=new Uint8Array(await res.arrayBuffer());if(id!==request)return;
 tilectx.clearRect(0,0,2048,1024);for(let n=0;n<m.length;n++){const v=m[n];if(v)tilectx.drawImage(tiles,(v%16)*8,(v>>4)*8,8,8,(n%256)*8,(n>>8)*8,8,8);}draw();
 }catch(e){if(id===request)info(e.message);}}
function draw(){
 if(!ready)return;const w=map.clientWidth,h=map.clientHeight,ratio=devicePixelRatio||1;
 if(map.width!==Math.round(w*ratio)||map.height!==Math.round(h*ratio)){map.width=Math.round(w*ratio);map.height=Math.round(h*ratio);}
 ctx.setTransform(ratio,0,0,ratio,0,0);ctx.fillStyle='#111913';ctx.fillRect(0,0,w,h);ctx.imageSmoothingEnabled=false;
 const b=box(bounds()),sx=(b.x-left)*z,sy=(b.y-topY)*z;
 ctx.save();ctx.beginPath();ctx.rect(sx,sy,b.w*z,b.h*z);ctx.clip();
 if(area===0||area>=4){ctx.fillStyle='#b4a279';ctx.fillRect(sx,sy,b.w*z,b.h*z);if(forest.naturalWidth)ctx.drawImage(forest,0,0,w,h);}
 else{ctx.fillStyle='#20202b';ctx.fillRect(sx,sy,b.w*z,b.h*z);}
 ctx.drawImage(terrain,-left*z,-topY*z,2048*z,1024*z);ctx.restore();
 function outline(r,color,fill=false){const a=box(r),x=(a.x-left)*z,y=(a.y-topY)*z,ww=a.w*z,hh=a.h*z;
 if(fill){ctx.fillStyle=color+'55';ctx.fillRect(x,y,ww,hh);}ctx.strokeStyle=color;ctx.strokeRect(x+.5,y+.5,ww-1,hh-1);}
 const icons={67:67,68:68,69:69,70:70,71:71,72:73,73:72,74:104,75:53,76:85,77:87,78:89};
 for(const r of rows().slice(1)){if(r[0]<64)continue;const a=box(r),x=(a.x-left)*z,y=(a.y-topY)*z;if(x>w||y>h||x+a.w*z<0||y+a.h*z<0)continue;
 const cat=r[0]<70?1:r[0]<73?2:r[0]<79?3:4;outline(r,colors[cat],true);if(r[0]<=66){
 for(let j=0;j<a.h;j+=8)for(let i=0;i<a.w;i+=8){
 const u=r[0]===65&&i===a.w-8?184:r[0]===65&&i===0?0:8+((a.x+i)&31);
 ctx.drawImage(secretFaces,u,(r[0]-64)*24+((a.y+j)%24+24)%24,8,8,x+i*z,y+j*z,8*z,8*z);
 }}
 const v=icons[r[0]];if(v){for(let j=0;j<a.h;j+=8)for(let i=0;i<a.w;i+=8)ctx.drawImage(iconsImage,(v%16)*8,(v>>4)*8,8,8,x+i*z,y+j*z,8*z,8*z);}
 if(r[0]>=87){const row=r[0]-87,cw=humans.width/4,ch=humans.height/4;
 ctx.drawImage(humans,0,row*ch,cw,ch,x-11*z,y-13*z,22*z,22*z);}
 else if(r[0]>=79){const row=[1,0,2,3,2,0,2,3][r[0]-79],cw=enemies.width/4,ch=enemies.height/4;
 ctx.drawImage(enemies,0,row*ch,cw,ch,x-4*z,y-10*z,16*z,18*z);}
 }
 if($('grid').checked&&z>=.75){ctx.beginPath();for(let x=(-left%8)*z;x<w;x+=8*z){ctx.moveTo(x,0);ctx.lineTo(x,h);}for(let y=(-topY%8)*z;y<h;y+=8*z){ctx.moveTo(0,y);ctx.lineTo(w,y);}ctx.strokeStyle='#ffffff25';ctx.stroke();}
 ctx.lineWidth=2;if(selected>0)outline(rows()[selected],'#fff4a8');
 if(drag?.tool==='place')outline(placed(drag.start,drag.end),'#fff4a8',true);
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
 if(!drag.moved){checkpoint();drag.moved=true;}const r=rows()[selected];r[1]=clamp(drag.orig[1]+p.x-drag.start.x,0,256);r[2]=clamp(drag.orig[2]+p.y-drag.start.y,0,128);}
 draw();};
map.onpointerup=e=>{if(!drag)return;const d=drag;drag=null;if(d.tool==='place'){modify(()=>{rows().push(placed(d.start,pos(e)));selected=rows().length-1;});}else if(d.moved)changed();else draw();};
map.onpointercancel=()=>{if(drag?.moved)changed();drag=null;draw();};
map.onwheel=e=>{e.preventDefault();const p=pos(e);zoom(e.deltaY<0?1.18:1/1.18,p.sx,p.sy);};
document.onkeydown=e=>{if(!ready||busy||/INPUT|SELECT/.test(e.target.tagName))return;if(e.code==='Space'){space=true;e.preventDefault();}if(e.key==='Delete')$('delete').click();if((e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==='z'){e.preventDefault();undo(e.shiftKey?future:past,e.shiftKey?past:future);}};
document.onkeyup=e=>{if(e.code==='Space')space=false;};window.onblur=()=>space=false;
window.onbeforeunload=e=>{if(dirty){e.preventDefault();e.returnValue='';}};
async function persist(action){if(busy)return;busy=true;document.querySelector('main').inert=true;$('save').disabled=$('build').disabled=true;info(action==='build'?'Building XEX…':'Saving…');
 try{const response=await fetch('/'+action,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({revision,levels})});const result=await response.json();if(result.revision){revision=result.revision;dirty=false;}if(result.error)throw Error(result.error);info(action==='build'?'Build ready to download':'Saved');}
 catch(e){info(e.message);}finally{busy=false;document.querySelector('main').inert=false;$('save').disabled=$('build').disabled=false;}}
$('save').onclick=()=>persist('save');$('build').onclick=()=>persist('build');
new ResizeObserver(draw).observe(map);
(async()=>{try{tiles.src='/tiles.png';secretFaces.src='/secret-faces.png';forest.src='/forest.png';enemies.src='/enemies.png';humans.src='/humans.png';iconsImage.src='/icons.png';const [data]=await Promise.all([fetch('/project').then(r=>r.json()),tiles.decode(),secretFaces.decode(),forest.decode(),enemies.decode(),humans.decode(),iconsImage.decode()]);levels=data.levels;revision=data.revision;ready=true;center(380,Math.min(965,1016-map.clientHeight/(2*z)));info('Saved');await preview();}catch(e){info(e.message);}})();

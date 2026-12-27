'use strict';
const play = { game:null, seed:1, depth:1, level:1, difficulty:1, inventory:false, cursor:0, menu:false, action:0, started:0, moveAt:0, camera:null, sound:false, audio:null, canvas:null, ui:null, lastInput:0, paused:false };
const PLAY_DARK=[0,0,1,5,1,1,13,6,4,4,9,3,13,5,1,1],PLAY_FLASH=[1,5,4,11,9,13,7,7,14,10,7,7,7,6,15,7];
const playClean=s=>String(s).replace(/\^([a-ząćęłńóśźż])/g,(_,c)=>c.toUpperCase()).replace(/\^\*/g,'★');
function playFont(ctx,text,x,y,color=7,shadow=null) {
  const x0=x;
  for(let i=0;i<String(text).length;i++) {
    const ch=String(text)[i];if(ch==='\n'){y+=7;x=x0;continue;}
    const key=ch==='^'?ch+String(text)[++i]:ch+' ',g=PLAY_FONT[key]||PLAY_FONT['? '];if(!g)continue;
    if(shadow!==null){ctx.fillStyle=PAL_CSS[shadow];g.pixels.forEach((v,k)=>{if(v)ctx.fillRect(x+k%3,y+Math.floor(k/3)+1,1,1);});}
    ctx.fillStyle=PAL_CSS[color];g.pixels.forEach((v,k)=>{if(v)ctx.fillRect(x+k%3,y+Math.floor(k/3),1,1);});x+=g.width;
  }
}
function playTextWidth(text) {let n=0;for(let i=0;i<text.length;i++){const key=text[i]==='^'?text[i]+text[++i]:text[i]+' ';n+=(PLAY_FONT[key]||PLAY_FONT['? ']).width;}return n;}
function playWindow(ctx,lines,x=8,y=24,w=112,cursor=-1) {
  const height=lines.length*7+6;ctx.fillStyle=PAL_CSS[1];ctx.fillRect(x,y,w,height);
  ctx.strokeStyle=PAL_CSS[9];ctx.strokeRect(x+.5,y+.5,w-1,height-2);ctx.fillStyle=PAL_CSS[2];ctx.fillRect(x,y+height-1,w,1);
  ctx.save();ctx.beginPath();ctx.rect(x+2,y+2,w-4,height-4);ctx.clip();
  lines.forEach((line,i)=>{const px=x+(cursor>=0?10:4);if(cursor===i)playFont(ctx,'>',x+3,y+3+i*7,10);playFont(ctx,line,px,y+3+i*7,cursor===i?10:7,2);});ctx.restore();
}
function playSprites(g) {
  const cache=new Map();return (n,pal)=>{
    const key=n+':'+(pal?pal.join(','):'');if(cache.has(key))return cache.get(key);
    const c=document.createElement('canvas');c.width=c.height=8;const ctx=c.getContext('2d'),img=ctx.createImageData(8,8);
    const page=n>=256?g.sheet2:g.sheet,base=n&255,sx=(base%16)*8,sy=(base>>4)*8;
    for(let y=0;y<8;y++)for(let x=0;x<8;x++) {const v=parseInt(page[sy+y]?.[sx+x]||'0',16);if(!v)continue;const col=PAL[pal?pal[v]:v],k=(y*8+x)*4;img.data.set([...col,255],k);}
    ctx.putImageData(img,0,0);cache.set(key,c);return c;
  };
}
// Walls, floors and stairs of floors that have a lair of their own.
function playLairSprites(g,depth,base) {
  const lair=g.params.lair_art?LAIRS[depth]:null;if(!lair)return base;
  const cache=new Map();return (n,pal)=>{
    const tile=lair.tiles[n];if(!tile)return base(n,pal);
    const colours=pal===PLAY_DARK?'dark':'lit',key=n+colours;if(cache.has(key))return cache.get(key);
    const c=document.createElement('canvas');c.width=c.height=8;const ctx=c.getContext('2d'),img=ctx.createImageData(8,8);
    const cutout=n>63||n===19||n===20;     // props and decorations have a transparent background
    [...tile].forEach((v,k)=>img.data.set([...lair[colours][parseInt(v,16)],v==='0'&&cutout?0:255],k*4));
    ctx.putImageData(img,0,0);cache.set(key,c);return c;
  };
}
// The speaking characters: map sprite, and portrait from data/faces.bin.
function playNpc(rows,pal) {
  const c=document.createElement('canvas');c.width=c.height=8;const ctx=c.getContext('2d');
  rows.forEach((r,y)=>[...r].forEach((v,x)=>{if(v!=='0'){const n=parseInt(v,16);ctx.fillStyle=PAL_CSS[pal?pal[n]:n];ctx.fillRect(x,y,1,1);}}));return c;
}
function playFace(n) {
  const c=document.createElement('canvas');c.width=c.height=32;const ctx=c.getContext('2d');
  for(let y=0;y<32;y++)for(let x=0;x<32;x++){ctx.fillStyle='#'+(n>99?FACES.event_palette:FACES.palette)[parseInt((n>99?FACES.events[n-100]:FACES.pictures[n]).substr((y*32+x)*2,2),16)];ctx.fillRect(x,y,1,1);}return c;
}
function playSound(id) {
  if(!play.sound)return;
  try {
    play.audio ||= new (window.AudioContext||window.webkitAudioContext)();const audio=play.audio;audio.resume();
    const effect=PLAY_SFX[id];if(!effect)return;
    const step=Math.max(1,effect.speed)/128,now=audio.currentTime;
    // Cartridge pitches and timing; browser oscillators approximate POKEY timbres.
    effect.notes.forEach(([pitch,wave,volume,fx],i)=>{
      if(!volume||i*step>2)return;
      const osc=audio.createOscillator(),gain=audio.createGain(),start=now+i*step,duration=step*.9;
      osc.type=['triangle','sawtooth','sawtooth','square','square','sine','triangle','sawtooth'][wave];
      const hz=65.406*Math.pow(2,pitch/12);osc.frequency.setValueAtTime(hz,start);
      if(fx===2)osc.frequency.exponentialRampToValueAtTime(hz*1.05,start+duration);
      if(fx===3)osc.frequency.exponentialRampToValueAtTime(Math.max(20,hz*.2),start+duration);
      gain.gain.setValueAtTime(volume/7*.025,start);gain.gain.exponentialRampToValueAtTime(.0001,start+duration);
      osc.connect(gain).connect(audio.destination);osc.start(start);osc.stop(start+duration+.01);
    });
  } catch { play.sound=false; }
}
function playStart() {
  try {
    const game=new LichPlay.Game(G,{seed:play.seed,depth:play.depth,level:play.difficulty});
    if(play.level>1){const h=game.hero;h.level=play.level;h.xp=game.g.xp_req[h.level]||0;h.atk+=(h.level-1)*game.p.lvl_atk;h.maxHp+=(h.level-1)*game.p.lvl_hp;h.hp=h.maxHp;}
    if(play.depth===1&&play.level===1){game.introPages=[];const lines=game.g.windows.ml_intro;for(let i=0;i<lines.length;i+=9)game.introPages.push(lines.slice(i,i+9));game.introPage=0;game.modal=game.introPages[0];}
    play.game=game;play.sprites=playSprites(game.g);play.inventory=play.menu=false;play.look=null;play.paused=false;play.camera={x:game.hero.x,y:game.hero.y};play.started=performance.now();play.moveAt=0;
    playSound(53);render();play.canvas?.focus();status('Artwork stays in sync with the editor. Apply edits & restart to reload rules and level settings.');
  } catch(e){status(`Cannot start: ${e.message}`,true);}
}
function playAfterAction(oldTurn) {
  const g=play.game;if(!g)return;
  if(g.turn!==oldTurn){play.moveAt=performance.now();play.lastInput=play.moveAt;}
  if(g.state==='dead')playSound(51);else if(g.state==='won')playSound(6);
  else if(g.events.some(e=>e.type==='hit'))playSound(59);else if(g.turn!==oldTurn)playSound(62+g.turn%2);
  playRefresh();
}
function playCommand(cmd) {
  const g=play.game;
  if(!g){if(cmd==='left'||cmd==='right'){play.difficulty=Math.max(0,Math.min(2,play.difficulty+(cmd==='left'?-1:1)));playSound(36);return;}if(['select','inventory','look'].includes(cmd))playStart();return;}
  if(!play.paused&&g.state==='playing'&&playEntry(performance.now())){play.entryUntil=0;return;}
  if(play.paused){if(cmd==='pause')play.paused=false;playRefresh();return;}
  if(cmd==='pause'){play.paused=true;playRefresh();return;}
  if(cmd==='look'&&(play.inventory||g.modal||g.state!=='playing'))cmd='select';
  if(cmd==='look'){
    if(g.hero.paralysis||g.hero.confusion)return;
    play.look=g.nextMonster(play.look);playSound(play.look?36:37);if(!play.look)play.nobodyUntil=performance.now()+1300;playRefresh();return;
  }
  if(play.look){play.look=null;playSound(35);playRefresh();return;}
  if(g.modal&&g.answers&&['up','down','select','inventory'].includes(cmd)){
    if(cmd==='up')g.answer=Math.max(0,g.answer-1);else if(cmd==='down')g.answer=Math.min(2,g.answer+1);else g.pickAnswer();playRefresh();return;
  }
  if(g.modal){if(['select','close','inventory'].includes(cmd)){if(g.introPages&&g.introPage+1<g.introPages.length){g.modal=g.introPages[++g.introPage];}else{g.closeModal();g.introPages=null;}playRefresh();}return;}
  if(g.state!=='playing'){if(cmd==='select'){if(play.endingFor===g||!g.g.params.lair_art)playStart();else play.endingFor=g;}return;}
  if(play.inventory){
    if(cmd==='close'||cmd==='left'){if(play.menu)play.menu=false;else play.inventory=false;}
    else if(cmd==='up') {if(play.menu)play.action=Math.max(0,play.action-1);else play.cursor=Math.max(0,play.cursor-1);}
    else if(cmd==='down') {if(play.menu)play.action=Math.min(1,play.action+1);else play.cursor=Math.min(7,play.cursor+1);}
    else if(cmd==='select'||cmd==='inventory') {
      const it=g.inventory[play.cursor];
      if(it&&!play.menu){play.menu=true;play.action=0;}
      else if(it){const before=g.turn;const action=play.action===1?'discard':it.type===1?(g.hero.weapon===it?'unequip':'equip'):'use';g.itemAction(play.cursor,action);play.menu=false;if(g.turn!==before)play.inventory=false;playAfterAction(before);}
    }
    playRefresh();return;
  }
  if(cmd==='inventory'||cmd==='select'){play.inventory=true;play.menu=false;play.cursor=0;playSound(36);playRefresh();return;}
  const direction=['left','right','up','down','wait'].indexOf(cmd);if(direction>=0){const before=g.turn;try{g.act(direction);}catch(e){play.paused=true;status(`Play paused: ${e.message}`,true);}playAfterAction(before);}
}
// The picture of a new floor, until a key is pressed or 1.8 seconds have passed.
// After the last box: the picture of the ending, until Enter starts a new run.
const entryPictures=ENTRY_PICTURES.map(src=>{const im=new Image();im.src=src;return im;});
const itemPictures=new Image();itemPictures.src=ITEM_PICTURES;
const laterFaces=new Image();laterFaces.src=LATER_FACES;
const monsterPictures=new Image();monsterPictures.src=MONSTER_PICTURES;
function playEntry(now){
  const g=play.game;if(play.endingFor===g&&g.state!=='playing')return entryPictures[g.g.params.last_floor+(g.state==='won'?1:0)];
  if(play.entryFor!==g||play.entryDepth!==g.depth){play.entryFor=g;play.entryDepth=g.depth;play.entryUntil=now+1800;}
  return g.state==='playing'&&g.g.params.lair_art&&now<play.entryUntil?entryPictures[g.depth-1]:null;
}
const titlePicture=new Image();titlePicture.src=TITLE_PICTURE;
function playDraw(now) {
  const c=play.canvas;if(!c?.isConnected)return;const ctx=c.getContext('2d');ctx.imageSmoothingEnabled=false;ctx.fillStyle='#000';ctx.fillRect(0,0,128,128);
  const g=play.game;
  if(!g){
    if(titlePicture.complete)ctx.drawImage(titlePicture,0,0);
    const story=G.windows.ml_story,at=108-Math.floor(now/117)%(22+7*story.length);
    ctx.save();ctx.beginPath();ctx.rect(0,86,128,22);ctx.clip();
    story.forEach((text,k)=>{const y=at+k*7;if(y>79&&y<108)playFont(ctx,text,16,y,y<87||y>=101?13:7);});ctx.restore();
    const line=(text,y,color)=>playFont(ctx,text,(128-playTextWidth(text))>>1,y,color,1);
    line(`< ${G.texts.s_embark}: ${G.texts[`s_diff${play.difficulty}`]||['easy','medium','hard'][play.difficulty]} >`,112,[7,10,9,10][Math.floor(now/533)%4]);line(G.texts.s_credit1,121,9);return;
  }
  const entry=playEntry(now);if(entry?.complete){ctx.drawImage(entry,0,0);return;}
  const h=g.hero,progress=Math.min(1,Math.max(0,(now-play.moveAt)/240));
  if(play.lairFor!==play.sprites||play.lairDepth!==g.depth){play.lairFor=play.sprites;play.lairDepth=g.depth;play.lairSprites=playLairSprites(g.g,g.depth,play.sprites);}
  const spr=play.lairSprites;
  const camera=play.camera;
  if(h.x<camera.x-2)camera.x=h.x+2;else if(h.x>camera.x+2)camera.x=h.x-2;
  if(h.y<camera.y-2)camera.y=h.y+2;else if(h.y>camera.y+2)camera.y=h.y-2;
  const ox=(camera.x-8)*8+4,oy=(camera.y-8)*8+4;
  play.viewportOrigin={ox,oy};
  for(let y=Math.max(0,Math.floor(oy/8));y<Math.min(32,Math.ceil((oy+128)/8));y++)for(let x=Math.max(0,Math.floor(ox/8));x<Math.min(128,Math.ceil((ox+128)/8));x++) {
    const i=y*128+x;if(g.fog[i]!==2&&g.map[i])drawTerrainTile(ctx,g.map[i],x*8-ox,y*8-oy,8,spr,g.fog[i]===1?PLAY_DARK:LIT);
  }
  drawWallDecorations(ctx,g.map,g.g,1,ox,oy,g.fog,g.g.params.lair_art&&LAIRS[g.depth]?(n,seen)=>spr(n,seen?PLAY_DARK:LIT):null);
  const drawObjects=g.entities.map(e=>({e,foot:e.oldY+(e.y-e.oldY)*progress}));
  for(let y=Math.max(0,Math.floor(oy/8));y<Math.min(32,Math.ceil((oy+136)/8));y++)for(let x=Math.max(0,Math.floor(ox/8));x<Math.min(128,Math.ceil((ox+128)/8));x++){
    const n=g.map[y*128+x],p=overhangFor(g.g,n);
    if(p&&g.fog[y*128+x]!==2)drawObjects.push({x,y,n,p,foot:y});
  }
  drawObjects.sort((a,b)=>a.foot-b.foot||Number(!!a.e)-Number(!!b.e));
  for(const object of drawObjects) {
    if(!object.e){const {x,y,n,p}=object,pal=g.fog[y*128+x]===1?PLAY_DARK:LIT;
      ctx.drawImage(spr(n,pal),x*8-ox,y*8-oy);ctx.drawImage(spr(p.top,pal),x*8-ox,y*8-oy-8);continue;}
    const e=object.e;
    if(g.fog[e.y*128+e.x]===2)continue;
    if(e!==h&&g.has(e,'invisible')&&((e.x-h.x)**2+(e.y-h.y)**2)>2)continue;
    const px=Math.round((e.oldX+(e.x-e.oldX)*progress)*8-ox),py=Math.round((e.oldY+(e.y-e.oldY)*progress)*8-oy);
    if(px < -8||px>128||py < -8||py>128)continue;
    const frame=e.prop?0:Math.min(3,Math.floor((now-play.moveAt)/(e===h?100:166)));
    let n=e.anim+frame;if(g.state==='won'&&g.has(e,'boss'))n=g.p.boss_dead_sprite;if(e===h&&g.state==='dead')n=g.p.death_sprite+Math.min(3,Math.floor((now-play.moveAt)/250));
    const pal=e===play.look&&Math.floor(now/267)%2?PLAY_FLASH:g.fog[e.y*128+e.x]===1?PLAY_DARK:null;
    ctx.save();ctx.translate(px+(e.dir===-1?8:0),py);if(e.dir===-1)ctx.scale(-1,1);const drawn=e.role==='npc'&&(e.visitor?g.g.visitors[g.visitor.n-1].sprite:g.mission?.npc.sprite)||e!==h&&g.g.monsters[e.id-1]?.sprites?.[frame];ctx.drawImage(drawn?playNpc(drawn,pal):spr(n,pal),0,0);
    const tall=e.prop?overhangFor(g.g,n):null;if(tall)ctx.drawImage(spr(tall.top,pal),0,-8);
    if(e.weapon&&e.hp>0)ctx.drawImage(spr(e.weapon.spr+frame),1,0);ctx.restore();
    if(e.paralysis)playFont(ctx,'...',px+1,py-6,10);else if(e.confusion)playFont(ctx,'?',px+4,py-6,10);
  }
  if(now-play.moveAt<700)for(const e of g.events) {
    if(e.x===undefined||g.fog[e.y*128+e.x]!==0)continue;
    if(e.type==='hit')playFont(ctx,(e.amount>0?'+':'')+e.amount,e.x*8-ox,e.y*8-oy-4-Math.floor((now-play.moveAt)/100),e.amount>0?11:8,1);
    if(e.type==='notice')playFont(ctx,'!',e.x*8-ox,e.y*8-oy-5,10,1);
    if(e.type==='bolt'&&now-play.moveAt<250){ctx.strokeStyle=PAL_CSS[10];ctx.beginPath();ctx.moveTo(e.x*8-ox+4,e.y*8-oy+4);ctx.lineTo(e.tx*8-ox+4,e.ty*8-oy+4);ctx.stroke();}
  }
  ctx.drawImage(spr(174),1,0);ctx.drawImage(spr(175),9,0);ctx.drawImage(spr(190),1,8);ctx.drawImage(spr(191),9,8);
  playFont(ctx,'[*]',17,6,12,5);playFont(ctx,'^f'+g.depth,110,2,7,1);
  playWindow(ctx,[' '],0,115,128);ctx.drawImage(spr(149),7,118);playFont(ctx,`${h.hp}/${h.maxHp}`,17,118);
  ctx.drawImage(spr(165),44,118);ctx.drawImage(spr(166),52,118);playFont(ctx,''+g.damage(h),58,118);
  playFont(ctx,g.text('s_nextlvl')+((g.g.xp_req[h.level+1]??65535)-h.xp),74,118);
  if(play.inventory){
    playWindow(ctx,[g.text('s_backpack')],16,2,96);
    const lines=g.inventory.map(it=>it?(it===h.weapon?'$ ':'')+g.itemName(it):g.text('s_empty','###'));
    playWindow(ctx,lines,16,12,96,play.cursor);
    const thing=g.inventory[play.cursor]?.id;   // its picture below the backpack
    if(thing<=30&&itemPictures.complete){ctx.fillStyle=PAL_CSS[9];ctx.fillRect(16,74,34,34);ctx.drawImage(itemPictures,(thing-1)*32,0,32,32,17,75,32,32);}
    if(play.menu){const it=g.inventory[play.cursor];const command=it?.type===1?(h.weapon===it?'s_unequip':'s_equip'):'s_use';playWindow(ctx,[g.text(command),g.text('s_discard')],35,25+play.cursor*6,70,play.action);}
  }
  if(play.look){            // the window keeps away from the monster
    const lines=g.monsterLines(play.look),high=lines.length*7+6,y=play.look.y>h.y?33:114-high,w=Math.max(...lines.map(playTextWidth))+7,right=play.look.x<h.x,id=play.look.id;
    playWindow(ctx,lines,right?124-w:4,y,w);
    const px=right?87:7;if(monsterPictures.complete){ctx.fillStyle=PAL_CSS[9];ctx.fillRect(px,y-33,34,34);ctx.drawImage(monsterPictures,id*32,0,32,32,px+1,y-32,32,32);}
  } else if(now<play.nobodyUntil&&!play.inventory&&!g.modal){const line=g.text('s_look_none'),w=playTextWidth(line)+7;playWindow(ctx,[line],63-(w>>1),24,w);}
  if(g.modal&&g.face) {
    const y=g.answers?39:46;playWindow(ctx,g.modal,4,y,120);
    ctx.fillStyle=PAL_CSS[9];ctx.fillRect(7,y-33,34,34);if(g.face>11)ctx.drawImage(laterFaces,(g.face-12)*32,0,32,32,8,y-32,32,32);else ctx.drawImage(playFace(g.face-1),8,y-32);
    if(g.answers)playWindow(ctx,g.answers,4,y+g.modal.length*7+6,120,g.answer);
  } else if(g.modal&&g.answers){playWindow(ctx,g.modal,4,46,120);playWindow(ctx,g.answers,4,46+g.modal.length*7+6,120,g.answer);
  } else if(g.modal){const lines=g.introPages?[...g.modal,...Array(9-g.modal.length).fill(''),`${g.introPage+1}/${g.introPages.length}  >`]:g.modal;playWindow(ctx,lines,5,g.picture?42:12,118);if(g.picture)playPicture(ctx,g.picture,42);}
  if(play.paused)playWindow(ctx,g.g.language==='pl'?['^pauza','','^p: wróć do gry']:['^paused','','^press ^p to resume'],18,46,92);
  if(g.state==='dead')playWindow(ctx,g.g.language==='pl'?['^śmierć','',...wrapPlayText(`^zabójca: ${g.killer}`,25),`piętro ${g.depth}.`,'','^x / ^enter: ponów']:['^you died','',...wrapPlayText(`Killed by ${g.killer}`,25),`on floor ${g.depth}.`,'','^x / ^enter: retry'],14,38,100);if(g.state==='dead')playPicture(ctx,7,38);
  if(g.state==='won')playWindow(ctx,[...g.g.windows.ml_win,'',g.g.language==='pl'?'^x / ^enter: nowa gra':'^x / ^enter: new run'],4,38,120);if(g.state==='won')playPicture(ctx,8,38);
}
// Event picture n (1..8, art-exchange/events) standing on a box whose top is at y.
function playPicture(ctx,n,y){ctx.fillStyle=PAL_CSS[9];ctx.fillRect(7,y-33,34,34);ctx.drawImage(playFace(99+n),8,y-32);}
function wrapPlayText(s,n) {const lines=[];let line='';for(const word of s.split(' ')){if((line+' '+word).length>n){lines.push(line);line=word;}else line+=(line?' ':'')+word;}if(line)lines.push(line);return lines;}
function playRefresh() {
  if(!play.ui?.isConnected)return;
  const {summary,bag,log,message}=play.panels,g=play.game;
  if(!g){summary.textContent='A JavaScript port using the current game data.';bag.replaceChildren();log.replaceChildren();message.textContent='Press Enter or click Embark.';return;}
  const h=g.hero;summary.replaceChildren(...[['Floor',g.depth],['HP',`${h.hp} / ${h.maxHp}`],['Attack',g.damage(h)],['Level',h.level],['XP',`${h.xp} / ${g.g.xp_req[h.level+1]??'max'}`],['Turns',g.turn]].map(([k,v])=>hElementStat(g.g.language==='pl'?({Floor:'Piętro',Attack:'Atak',Level:'Poziom',Turns:'Tury'}[k]||k):k,v)));
  message.textContent=play.paused?'Paused.':play.look?'Space: next monster. Any other key closes.':g.modal&&g.answers?'↑↓ choose, Enter confirms.':g.modal?'Press Enter to continue reading.':play.inventory?'Backpack: ↑↓ select, Enter use/equip, C close.':g.state==='dead'?'You died. Press Enter to retry this seed.':g.state==='won'?'Victory! Press Enter for a new run.':'Arrow keys / WASD move and interact. X opens backpack, Space shows the monsters in sight.';
  if(g.g.language==='pl')message.textContent=play.paused?'Pauza.':play.look?'Spacja: następny potwór. Inny klawisz zamyka.':g.modal&&g.answers?'↑↓ wybierz, Enter zatwierdza.':g.modal?'Naciśnij Enter, aby czytać dalej.':play.inventory?'Plecak: ↑↓ wybór, Enter użyj/załóż, C zamknij.':g.state==='dead'?'Śmierć. Enter: spróbuj ponownie.':g.state==='won'?'Zwycięstwo! Enter: nowa gra.':'Strzałki / WASD: ruch i interakcja. X: plecak, spacja: potwory w zasięgu wzroku.';
  bag.replaceChildren(...g.inventory.map((it,i)=>{
    const row=hElementRow(it,i,g);return row;
  }));
  log.replaceChildren(...g.messages.slice(-14).map(e=>hElementLog(e)));log.scrollTop=log.scrollHeight;
}
function hElementStat(k,v){return h('div',{},h('span',{class:'note'},k),h('strong',{},v));}
function hElementLog(e){return h('div',{},h('span',{class:'note'},`${e.turn} · `),playClean(e.message));}
function hElementRow(it,i,g){
  const row=h('div',{class:'play-item'},h('span',{class:'note'},i+1));
  if(!it){row.append(h('span',{class:'note'},g.g.language==='pl'?'Pusto':'Empty'));return row;}
  row.append(h('span',{},(it===g.hero.weapon?'⚔ ':'')+playClean(g.itemName(it))));
  const command=it.type===1?(it===g.hero.weapon?'unequip':'equip'):'use';
  for(const action of [command,'discard'])row.append(h('button',{class:'small',disabled:g.state!=='playing'||!!g.modal||play.paused,onclick:()=>{const before=g.turn;g.itemAction(i,action);playAfterAction(before);play.canvas?.focus();}},playClean(g.text('s_'+action,action))));return row;
}
function playSyncArtwork(){
  if(!play.game)return;
  const live=play.game.g;
  for(const key of new Set([...Object.keys(CRYPT_ART.original),...Object.keys(G.reference_matches||{})])){const n=+key,page=n>=256?'sheet2':'sheet';artPut(live[page],n&255,artTile(G[page],n&255));}
  live.overhangs=clone(G.overhangs||{});
  live.wall_decorations=G.wall_decorations;
  for(const def of Object.values(live.overhangs)){
    const target=def.top>=256?live.sheet2:live.sheet,source=def.top>=256?G.sheet2:G.sheet;
    if(live.monsters.some(m=>entFrames(m).includes(def.top))){def.enabled=false;continue;}
    artPut(target,def.top&255,artTile(source,def.top&255));
  }
  live.art_style=G.art_style;live.art_revision=G.art_revision;
  play.sprites=playSprites(live);
}
VIEWS.play=()=>{
  playSyncArtwork();
  const box=h('div',{class:'play-page'});play.ui=box;
  box.append(h('div',{class:'play-heading'},h('div',{},h('h2',{},G.language==='pl'?'Graj: Dusiołek':'Play Dusiołek'),h('p',{class:'note'},'Test the current game data. Use Live artwork to change walls and objects instantly. Other edits take effect when you restart.'))));
  const controls=h('div',{class:'actions lab-controls'},
    labField('Seed',numInput(play,'seed',{min:0,max:4294967295})),
    labField('Starting floor (test)',numInput(play,'depth',{min:1,max:G.params.last_floor})),
    labField('Hero level (test)',numInput(play,'level',{min:1,max:50})),
    h('label',{},G.language==='pl'?'Trudność ':'Difficulty ',h('select',{onchange:e=>{play.difficulty=+e.target.value;}},...[0,1,2].map(n=>h('option',{value:n,selected:n===play.difficulty},G.texts[`s_diff${n}`]||['easy','medium','hard'][n])))),
    h('button',{class:'primary',onclick:playStart},play.game?'Apply edits & restart':'Embark'),
    h('button',{onclick:()=>{play.seed=(play.seed+1)>>>0;playStart();}},'New seed & restart'),
    h('button',{onclick:()=>{restoreBundledArtwork();render();}},'Use latest dungeon artwork'),
    h('button',{onclick:()=>{playCommand('pause');play.canvas?.focus();}},'Pause / resume'),
    h('label',{class:'chk'},h('input',{type:'checkbox',checked:play.sound,onchange:e=>{play.sound=e.target.checked;if(play.sound)playSound(34);}}),'Sound'),
    h('button',{onclick:()=>play.canvas?.requestFullscreen?.()},'Fullscreen'));
  box.append(controls,h('p',{class:'note','data-art-status':'true'},`Artwork: ${ART_STYLES.find(p=>p.id===G.art_style)?.name||'Mixed / custom'} · Tall props: ${Object.values(G.overhangs||{}).filter(p=>p.enabled).length}. Artwork syncs when you open Play; rule changes need a restart.`));
  const canvas=h('canvas',{width:128,height:128,class:'px play-screen',tabindex:0,'aria-label':'Playable game. Arrow keys or WASD move, X backpack, Space monsters in sight, C close, P pause.'});play.canvas=canvas;
  canvas.addEventListener('keydown',e=>{
    const keys={ArrowLeft:'left',a:'left',ArrowRight:'right',d:'right',ArrowUp:'up',w:'up',ArrowDown:'down',s:'down',x:'select',v:'select',m:'select',Enter:'select',' ':'look',c:'close',z:'close',Escape:'close',n:'close',p:'pause','.':'wait'};
    const cmd=keys[e.key]||keys[e.key.toLowerCase()];if(!cmd||e.ctrlKey||e.metaKey||e.altKey)return;
    e.preventDefault();if(e.repeat&&(!['left','right','up','down','wait'].includes(cmd)||performance.now()-play.lastInput<135))return;
    playCommand(cmd);
  });
  canvas.addEventListener('pointerdown',e=>{canvas.focus();});
  const message=h('p',{class:'note',role:'status'}),summary=h('div',{class:'play-stats'}),bag=h('div'),log=h('div',{class:'play-log',tabindex:0,'aria-label':'Game event log'});
  play.panels={summary,bag,log,message};
  const pad=h('div',{class:'play-pad'});
  for(const [label,cmd] of [['↑','up'],['←','left'],['↓','down'],['→','right'],['X · backpack / select','select'],['Space · monsters','look'],['C · close','close'],['Wait · .','wait']])pad.append(h('button',{onclick:()=>{playCommand(cmd);play.canvas?.focus();}},label));
  const view=h('div',{class:'play-display'},canvas,message,pad,h('p',{class:'note'},`Move into enemies to attack and into props to interact. Collect supplies, equip weapons, do the characters’ errands and descend ${G.params.last_floor} floors to the wizard. Stairs lead back to the floor above. Waiting with “.” is an editor convenience.`));
  const side=h('aside',{class:'play-sidebar panel'},summary,h('h3',{},G.language==='pl'?'Plecak':'Backpack'),bag,h('h3',{},G.language==='pl'?'Ostatnie zdarzenia':'Recent events'),log);
  box.append(h('div',{class:'play-layout'},view,side));
  box.append(h('div',{class:'play-tools-row'},playArtPanel()));
  box.append(h('details',{class:'panel play-details'},h('summary',{},'Port fidelity and testing'),
    h('p',{class:'note'},'Gameplay follows the VBXE assembly and original cartridge: room drift and doors, furniture, floor budgets, fog, enemy awareness and pursuit, all 19 abilities, fixed damage, status timing, XP, cursed and enchanted items, altar, anvil, well, traps, floor transitions and victory. Custom maps, sprites, stats, texts and rules use the editor data snapshot.'),
    h('p',{class:'note'},'Differences: seeded browser RNG replaces POKEY entropy, so layouts and random outcomes are not byte-identical. Browser animation, camera, sound timbres and modal timing approximate VBXE. Sound uses the cartridge notes with browser oscillators; music is omitted as in the Atari port. Levers retain the source’s blocking behavior; gates open with the key of the floor’s mission.'),
    h('button',{disabled:!play.game,onclick:()=>{
      const f=clone(play.game.rawFloor);f.name=`Playtest floor ${play.game.depth} seed ${play.game.seed}`;
      G.floors.push(f);curFloor=G.floors.length-1;G.floor_plan[play.game.depth-1]=curFloor;changed('Starting layout saved and assigned to its floor.');tab='floors';render();
    }},'Save starting layout as custom floor')));
  requestAnimationFrame(()=>{playRefresh();playDraw(performance.now());});return box;
};
TABS.unshift(['play','▶ Play']);
if(location.hash==='#play')tab='play';
setInterval(()=>{
  if(tab!=='play'||!play.canvas?.isConnected)return;
  const now=performance.now(),g=play.game;
  if(!play.paused&&g?.state==='playing'&&!g.modal&&!play.inventory&&g.hero.paralysis>0&&now-play.lastInput>650)playCommand('wait');
  playDraw(play.paused?play.moveAt+240:now);
},1000/30);
render();

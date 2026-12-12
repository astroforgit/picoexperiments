(() => {
  const dialog=$('player'),screen=$('screen'),ctx=screen.getContext('2d',{alpha:false});
  const image=ctx.createImageData(256,240),pixels=new Uint32Array(image.data.buffer);
  const input={ArrowLeft:4,ArrowRight:8,ArrowUp:1,ArrowDown:2,ShiftLeft:32,ShiftRight:32,Space:16,KeyR:64,KeyS:128};
  const held=new Map();
  let machine,raf,paused,pending,last,elapsed,audio,osc,gain;
  let demo=null;
  function demoKeys(){
    const d=demo,x=machine.rw(d.sym.px),y=machine.rw(d.sym.py);
    const grounded=machine.m[d.sym.ground]>0;
    const steps=[
      [0,d.frames>=25,'Watch the cave escape'],
      [8,x>=188,'Run to the right edge'],
      [9,d.frames>=8,'Jump right'],
      [8,grounded&&y===968&&x>=239,'Land on the small shelf'],
      [4,x<=219,'Turn left'],
      [5,d.frames>=8,'Jump left'],
      [4,grounded&&y===944&&x<=166,'Land on the new foothold'],
      [8,x>=175,'Turn right'],
      [9,d.frames>=8,'Jump right'],
      [8,grounded&&y===912,'Land on the upper passage']
    ];
    if(steps[d.index][1]){d.index++;d.frames=0;}
    if(d.index===steps.length||d.frames>120||machine.m[d.sym.respawn]){
      $('game-status').textContent=d.index===steps.length?'Upper passage reached. You have control.':'The route was interrupted. You have control.';
      demo=null;resetInput();return 0;
    }
    $('game-status').textContent=steps[d.index][2];d.frames++;
    return steps[d.index][0];
  }
  function resetInput(){held.clear();if(machine)machine.keys=0;}
  function silence(){if(gain)gain.gain.value=0;}
  function setPaused(value){
    paused=value;resetInput();silence();last=0;elapsed=0;
    $('game-pause').textContent=value?'Resume':'Pause';
    $('game-status').textContent=value?'Paused':'';
  }
  function toggle(){if(machine){setPaused(!paused);screen.focus();}}
  function animate(now){
    if(!dialog.open || !machine)return;
    try{
      elapsed+=last?Math.min(now-last,80):20;last=now;
      if(!paused){
        machine.keys=0;
        for(const v of held.values())machine.keys|=v;
        while(elapsed>=20){if(demo)machine.keys=demoKeys();machine.frame();elapsed-=20;}
        machine.paint(pixels);ctx.putImageData(image,0,0);
        if(osc){
          osc.frequency.value=Math.min(18000,63921/(machine.m[0xd206]+1));
          gain.gain.value=(machine.m[0xd207]&15)*0.004;
        }
      } else elapsed=0;
      raf=requestAnimationFrame(animate);
    }catch(error){setPaused(true);$('game-status').textContent=error.message;}
  }
  async function start(cave=false){
    if(!ready||busy)return;
    if(pending)pending.abort();cancelAnimationFrame(raf);demo=null;machine=null;resetInput();silence();
    if(!dialog.open)dialog.showModal();ctx.fillStyle='#0c110e';ctx.fillRect(0,0,256,240);
    $('game-pause').disabled=true;$('game-status').textContent=cave?'Preparing cave escape…':'Preparing '+$('area').selectedOptions[0].text+'…';
    const request=new AbortController();pending=request;
    try{
      if(window.AudioContext && !audio){
        audio=new AudioContext();osc=audio.createOscillator();gain=audio.createGain();
        osc.type='square';gain.gain.value=0;osc.connect(gain);gain.connect(audio.destination);osc.start();
      }
      if(audio)audio.resume().catch(()=>{});
      const res=await fetch(cave?'/cave-demo':'/play',{method:'POST',headers:{'Content-Type':'application/json'},
        body:JSON.stringify({area,levels}),signal:request.signal});
      if(!res.ok)throw Error((await res.json()).error||'Could not start game.');
      const bytes=new Uint8Array(await res.arrayBuffer());
      if(request.signal.aborted)return;
      if(cave){
        const split=bytes.indexOf(10);
        demo={sym:JSON.parse(new TextDecoder().decode(bytes.subarray(0,split))),index:0,frames:0};
        machine=new RumcajsMachine(bytes.subarray(split+1));
      }else machine=new RumcajsMachine(bytes);
      setPaused(false);
      $('game-pause').disabled=false;screen.focus();raf=requestAnimationFrame(animate);
    }catch(error){if(!request.signal.aborted)$('game-status').textContent=error.message;}
  };
  $('play').onclick=()=>start();
  $('game-demo').onclick=$('cave-demo').onclick=()=>start(true);
  window.addEventListener('editor-ready',()=>{
    if(location.hash==='#cave-demo')start(true);
  });
  $('game-close').onclick=()=>dialog.close();
  $('game-pause').onclick=toggle;
  dialog.onclose=()=>{if(pending)pending.abort();cancelAnimationFrame(raf);resetInput();silence();machine=null;$('play').focus();};
  dialog.addEventListener('keydown',e=>{
    if(e.code==='KeyP'&&!e.repeat){toggle();e.preventDefault();}
    if(input[e.code] && e.target.tagName!=='BUTTON'){held.set(e.code,input[e.code]);e.preventDefault();}
  });
  window.addEventListener('keyup',e=>held.delete(e.code));
  window.addEventListener('blur',()=>{if(dialog.open&&machine)setPaused(true);});
  document.addEventListener('visibilitychange',()=>{if(document.hidden&&dialog.open&&machine)setPaused(true);});
  for(const button of dialog.querySelectorAll('[data-input]')){
    button.onpointerdown=e=>{e.preventDefault();button.setPointerCapture(e.pointerId);held.set(e.pointerId,+button.dataset.input);};
    button.onlostpointercapture=e=>held.delete(e.pointerId);
  }
})();

const {chromium}=require('playwright-core');
(async()=>{let b=await chromium.launch({channel:'chrome'}),p=await b.newPage({viewport:{width:960,height:540}});p.on('pageerror',console.error);await p.goto(require('url').pathToFileURL(require('path').resolve(__dirname,'../Orbita.html')).href);
console.log(await p.evaluate(()=>{let results=[];for(let level=0;level<6;level++){reset(level);let wait=0,kinds=new Set;while(mode==='run'&&idx<150){let g=route[idx];kinds.add(g.kind);keys.clear();if(wait++>15&&Math.abs(g.goal+angle)>.028)keys.add(g.goal+angle>0?'ArrowLeft':'ArrowRight');if(wait>15){let target=g.hole?Math.hypot(...port(idx).slice(0,2)):.83;if(Math.abs(target-radius)>.01)keys.add(target>radius?"ArrowDown":"ArrowUp")}let old=idx;step();if(idx!==old)wait=0}results.push([level,idx,mode,level===0?[...kinds]:kinds.size])}return results}));
await p.keyboard.press('4');await p.evaluate(()=>{time=1.96;step();stop('pause');menu.hidden=true;draw()});console.log(await p.evaluate(()=>{reset();angle=-route[1].goal;radius=.32;const clear=!blocked(1);radius=.55;const clipped=blocked(1);radius=.32;angle=0;const miss=blocked(1);return {clear,clipped,miss}}));await b.close()})()




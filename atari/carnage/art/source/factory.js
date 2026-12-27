// Run node art/source/factory.js. Requires ImageMagick 6 and Node.
const run=require('child_process').execFileSync
process.chdir(__dirname)
const palette=[[0,0,0],[10,136,135],[255,110,5],[255,248,235]]
function save(name,rows,opaque=false){
 const w=rows[0].length,h=rows.length
 if(rows.some(r=>r.length!==w))throw Error(name+JSON.stringify(rows))
 const pixels=Buffer.alloc(w*h*4)
 let k=0
 for(let c of rows.join('')){
 if(!'.#toa'.includes(c))throw Error(c)
 for(let channel of palette[Math.max(0,'#toa'.indexOf(c))])pixels[k++]=channel
 pixels[k++]=c==='.'&&!opaque?0:255
 }
 run('convert',['-size',w+'x'+h,'-depth','8','rgba:-','-strip','PNG32:../'+name+'.png'],{input:pixels})
}
function reduce(path,w,h,crop){
 let args=[path];if(crop)args.push('-crop',crop,'+repage')
 let raw=run('convert',args.concat(['-fuzz','17%','-trim','+repage','-filter','Box','-resize',w+'x'+h+'!','-depth','8','rgb:-']))
 return Array.from({length:h},(_,y)=>Array.from({length:w},(_,x)=>{
 let i=3*(y*w+x),r=raw[i],g=raw[i+1],b=raw[i+2]
 return r>133&&g>136&&b>104?'a':r>96&&r>g*1.12?'o':g>55?'t':'#'
 }).join(''))
}

// Aiming silhouettes. Upper half turn, then reflected westward.
// Paired x/y marks are alternating feet.
const actors=['pig','butcher','sausage']
const masks=[
[
'...aa... ...at... .o.aa.o. .aaaaaa. .taaaat. .atataa. ..taat.. ..x..y..',
'......aa .o...aat .aa.aat. .aaaaao. .taaaat. .aataa.. .xtat... ....y...',
'........ o.aa.... .aaaa... .aatoaaa .taootta .aaat... .x..y... ........',
'....o... .xaaa... .aaaao.. .ta#oa.. .aooaaa. ..aataa. .y...aaa .......a',
'..x..y.. .oaaaao. .aaaaaa. .t#oo#t. .aooooa. ..aaat.. ...aa... ...at...'
],[
'...a.... ...aa... ...ata.. ..aaaa.. .aattaa. .oaaaao. ..taat.. ..x..y..',
'.......a .....taa ..aa.aa. .aaaata. .ataaao. .oaaa... .xatt... ....y...',
'..a..... .aaaa... .aaat... .t#oaaaa .ao#taat .taa.... .x..y... ........',
'..a..... .xaaa... .aaat... .t#oo... .aa#ta.. ..aaata. .y...taa .......a',
'..x..y.. ..aaaa.. .aaaaaa. ..o##o.. .oaaaao. ..taat.. ...aa... ....a...'
],[
'...aa... ...aa... ..taat.. .aaooaa. .atoota. .aaaaaa. ..taat.. ..x..y..',
'......aa .....aaa ..ooaat. .aooat.. .ataaa.. .aaaaa.. .xatt... ....y...',
'..o..... .too.... .aoot... .a#ataaa .ataaaaa .aaat... .x..y... ........',
'..o..... .xoo.... .aoot... .a#ata.. .ataaa.. .aaataa. .y...aaa ......aa',
'..x..y.. ...oo... .aaooaa. .at##ta. .aaaaaa. ..taat.. ...aa... ...aa...'
]]
function hero(n){
 let sheet=[]
 for(let step=0;step<2;step++){
 let turn=masks[n].map((s,d)=>s.replace('.x..y... ',step?'..aa.... ':'aa..at.. ').replace('..x..y..',step?'....ta..':'..at....').replace(/x/g,step?'.':'a').replace(/y/g,step?'a':'.').split(' '))
 for(let k=3;k>0;k--)turn.push(turn[k].map(r=>[...r].reverse().join('')))
 for(let y=0;y<8;y++)sheet.push(turn.map(a=>a[y]).join(''))
 }
 save('hero/'+actors[n],sheet)
 let pic=reduce('large/crew.png',48,48,'724x724+'+724*n+'+0')
 save('hero/'+actors[n]+'-portrait',pic,true)
 portraits.push(pic);frames.push(sheet)
}
let portraits=[],frames=[]
actors.forEach((s,i)=>hero(i))

function grid(w,h,c='#'){return Array.from({length:h},()=>Array(w).fill(c))}
function blit(canvas,rows,x,y,k=1){
 rows.forEach((s,j)=>[...s].forEach((c,i)=>{
 for(let u=0;u<k;u++)for(let v=0;v<k;v++)canvas[y+j*k+v][x+i*k+u]=c
 }))
}
function picture(name,canvas){save('source/'+name,canvas.map(r=>r.join('')),true)}
let card=grid(900,342)
for(let i=0;i<3;i++){
 let x=i*300
 blit(card,portraits[i],x+54,6,4)
 for(let j=0;j<8;j++){
 let a=frames[i].slice(0,8).map(r=>r.slice(j*8,j*8+8))
 blit(card,a,x+34+j*32,212)
 blit(card,a,x+8+j*36,237,4)
 blit(card,frames[i].slice(8).map(r=>r.slice(j*8,j*8+8)),x+8+j*36,285,4)
 }
}
picture('heroes',card)
function tile(fn){return grid(12,12).map((r,y)=>r.map((_,x)=>fn(x,y)).join(''))}
let sheets=[]
function wall(id,...tiles){
 let sheet=tiles[0].map((_,y)=>tiles.map(t=>t[y]).join(''))
 if(sheet.some(s=>s.length!==48)||new Set(tiles.map(t=>t.join(''))).size!==4)throw Error(id)
 save('walls/s'+id,sheet,true);sheets.push(tiles)
}
const plank=tile((x,y)=>y%4===0?'#':'t')
wall(1,plank,
 tile((x,y)=>y%4===0||(y%4===2&&(x===1||x===10))?'#':'t'),
 tile((x,y)=>x===5||x===6?'t':x===0||x===11||Math.abs(x-5.5)===Math.abs(y-5.5)?'t':'#'),
 tile((x,y)=>y<2||y>9?(x===1||x===10?'a':'t'):x===0||x===11?'t':(x+y)%6<2?'t':'#'))

// Carve 12x12 masks from the shapes on the factory reference sheet.
// X and Y wrap at multiples of 12. All ordinary tiles use only two inks.
function art(str){let a=str.split(' ');if(a.length!==12||a.some(r=>r.length!==12))throw Error(str);return a}
function stencil(mask){return tile((x,y)=>mask(x,y)?'t':'#')}
let pipes=stencil((x,y)=>x%6>=1&&x%6<=4)
wall(2,pipes,
 stencil((x,y)=>{let q=x%6,r=(y+(x<6?0:6))%12;return r===3||r===6?false:r===4||r===5?true:q>0&&q<5}),
 stencil((x,y)=>y<[4,9,5,3,6,4,8,10,5,3,5,6][x]||y===11),
 art('tttttttttttt ttaattttattt tttttttttttt #tttt#ttt#tt #att##tt##tt ##tt##tt###t ##t###at#### #######t#### #######t#### ############ ############ #tttt#ttttt#'))
const rail=stencil((x,y)=>y%6===1||y%6===2||y%6===4)
wall(3,rail,
 stencil((x,y)=>y===1||y===2||y===9||y===10||x%6===2||x%6===3),
 art('####tttt#### ###tt##tt### ###tt##tt### ###tt##tt### ####tttt#### #####tt##### ####tttt#### ###tt##tt### ###tt##tt### ###tt##tt### ####tttt#### #####tt#####'),
 art('tttttttttttt #####aa##### ####t##t#### ####t##t#### #####tt##### ######tt#### ###t###tt### ##tt####t### ##tt###tt### ###ttttt#### ####ttt##### ############'))
let ceramic=stencil((x,y)=>x%6&&y%6)
wall(4,ceramic,
 stencil((x,y)=>x%6&&y%6&&!(x%6===1&&y%6===1)),
 stencil((x,y)=>x>0&&y>0&&(x<=2||y<=2||x>=10||y>=10||x%2===0)),
 art('####t####### ###ttt###### ##t#ttt##### #ttttttt#### #attttttt### ##attttt#### ###attt#t### ####at###tt# ########t#tt #########ttt ##########t# ############'))
wall(5,stencil((x,y)=>y%3!==0&&(x+Math.floor(y/3)*3)%6!==0),
 stencil((x,y)=>y%4!==0&&(x+Math.floor(y/4)*3)%6!==0),
 stencil((x,y)=>y<2||y>=10||x%3===0),
 art('###tttttt### ##tt####tt## #tt######tt# tt#t#tt#t#tt tt#t#tt#t#tt tt#t#tt#t#tt tt#t#tt#t#tt tt#t#tt#t#tt tt#t#tt#t#tt tt#o##o###tt tttttttttttt ############'))
wall(6,stencil((x,y)=>[0,2,3,4,6,8,9,10].includes(y)),
 stencil((x,y)=>{let d=(x-10)*(x-10)+(y-1)*(y-1);return d>=24&&d<94||d>=4&&d<16}),
 stencil((x,y)=>x===1||x===10||((x===2||x===9)&&y%3!==0)||y===3||y===8||(y===5||y===6)&&x>3&&x<8),
 art('####tttt#### ##tttttttt## #tt##tt##tt# #t###tt###t# tt###tt###tt tttttoottttt tttttoottttt tt###tt###tt #t###tt###t# #tt##tt##tt# ##tttttttt## ####tttt####'))
wall(7,stencil((x,y)=>y===1||y===10||(y>1&&y<10&&x%3!==0)),
 stencil((x,y)=>y===1||y===10||x===1||x===10||(x+y>=10&&x+y<=12)),
 art('############ tttttttttttt ############ ##tt####tt## #t##t##t##t# #t##t##t##t# ##tt####tt## ############ tttttttttttt #tt######tt# #tt######tt# ############'),
 art('############ #tttttttttt# #tttttttttt# #tt######tt# #tt#atta#tt# #tt#atta#tt# #tt######tt# #tt#t#tt#tt# #tttttttttt# #tttttttttt# ############ ############'))
wall(8,stencil((x,y)=>(x+2*y)%12<6),
 stencil((x,y)=>y===0||y===11||x>1&&x<10&&(x+2*y)%8<5),
 stencil((x,y)=>y<2||y>9||Math.abs(x%6-2.5)<(6-y)*0.6||Math.abs((x+3)%6-2.5)<(y-5)*0.6),
 art('#####tt##### #tt##tt##tt# #tttttttttt# ##tt####tt## ##t##tt##t## ttt#toot#ttt ttt#toot#ttt ##t##tt##t## ##tt####tt## #tttttttttt# #tt##tt##tt# #####tt#####'))
let preview=grid(768,8*72)
sheets.forEach((tiles,i)=>{
 tiles.forEach((t,j)=>blit(preview,t,6+68*j,i*72+6,5))
 for(let y=0;y<2;y++)for(let x=0;x<13;x++)blit(preview,tiles[[0,1,0,2,0,3,1,2,1,0,2,0,1][(x+7*y)%13]],294+x*36,i*72+y*36,3)
})
picture('departments',preview)


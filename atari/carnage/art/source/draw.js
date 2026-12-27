// Run node art/source/draw.js. Requires ImageMagick 6 and Node.
const run=require('child_process').execFileSync
process.chdir(__dirname)
const palette=[[0,0,0],[10,136,135],[255,110,5],[255,248,235]]
function save(name,rows,opaque=false){
 const w=rows[0].length,h=rows.length
 if(rows.some(r=>r.length!==w))throw Error(name+JSON.stringify(rows))
 const pixels=Buffer.from([].concat(...rows.join('').split('').map(c=>[...palette['#toa'.indexOf(c)<0?0:'#toa'.indexOf(c)],c==='.'&&!opaque?0:255])))
 run('convert',['-size',w+'x'+h,'-depth','8','rgba:-','-strip','PNG32:../'+name+'.png'],{input:pixels})
}
function sprite(n,a,b){
 let rows=a.split(' '), alt=b&&b.split(' ')
 if(b&&alt.length!==rows.length)throw Error(n)
 save('monsters/m'+('0'+n).slice(-2),rows.map((r,i)=>r+(b?alt[i]:'')))
}
let mirror=s=>s+s.split('').reverse().join('')
let worm=['.o....','..o.tt','..ttat','.ttttt','ot#oot','tto###','toaaaa','.oa#a#','.o####','toa#a#','otoaaa','.ttooo','..tttt']
for(let i=0;i<5;i++)worm.push('..t#oo',i%2?'..tt#o':'.oot#o',i%2?'...tat':'oo.tat',i%2?'...#tt':'o..#tt')
worm.push('..ot#o','.o.ttt','...#to','....ot','...ott','...o.a','..o..a','.....a','.....o')
sprite(3,worm.map(mirror).join(' '))
// Clamping orange ticks, flapping stingrays and snapping jaws
sprite(20,'.o.....o. .tooooot. ottoootto .o#####o. .oaa#aao. .to###ot. o.tooot.o o..a.a..o ...t.t...',
'..o...o.. o.tooot.o .ooooooo. .o#####o. tooaaaoot o.tooot.o ..ta#at.. .o.t.t.o. o.......o')
sprite(21,'a......a at....ta .toooot. .o####o. ..oaao.. .ttoott. .t.oo.t. ...tt...',
'...oo... ..oooo.. .o####o. ttoaaott attootta a.toot.a ..t..t.. ...oo...')
sprite(22,'..tttt.. .toooot. ooaaaaoo oa####ao t######t .oa##ao. .toaaot. ..toot..',
't......t .toooot. oooooooo .oaaaao. .oa##ao. toooooot ..tttt.. .t....t.')
function reduce(path,w,h,crop){
 let args=[path];if(crop)args.push('-crop',crop,'+repage')
 let raw=run('convert',args.concat(['-fuzz','17%','-trim','+repage','-filter','Box','-resize',w+'x'+h+'!','-depth','8','rgb:-']))
 return Array.from({length:h},(_,y)=>Array.from({length:w},(_,x)=>{
 let i=3*(y*w+x),r=raw[i],g=raw[i+1],b=raw[i+2]
 return r>133&&g>136&&b>104?'a':r>96&&r>g*1.12?'o':g>55?'t':'#'
 }).join(''))
}
let logo={
 M:'1100011 1110111 1111111 1101011 1100011 1100011 1100011',
 A:'011110 110011 110011 111111 110011 110011 110011',
 S:'011111 110000 110000 011110 000011 000011 111110',
 Z:'111111 000011 000110 001100 011000 110000 111111',
 Y:'110011 110011 110011 011110 001100 001100 001100',
 N:'1100011 1110011 1111011 1101111 1100111 1100011 1100011',
 K:'110011 110011 110110 111100 110110 110011 110011',
 D:'111110 110011 110011 110011 110011 110011 111110',
 O:'011110 110011 110011 110011 110011 110011 011110',
 I:'1111 0110 0110 0110 0110 0110 1111',
 E:'111111 110000 110000 111110 110000 110000 111111 000110 000011',
 ' ':'0 0 0 0 0 0 0'
}
let screen=Array.from({length:136},()=>Array(160).fill('#'))
function line(str,y,c){
 let x=Math.floor((160-([...str].reduce((n,k)=>n+logo[k].indexOf(' ')*2+3,0)-3))/2)
 for(let k of str){
 let rows=logo[k].split(' ')
 for(let shadow of [1,0])rows.forEach((s,j)=>[...s].forEach((a,i)=>{
 if(a==='1')for(let dx=0;dx<2;dx++)for(let dy=0;dy<3;dy++)screen[y+j*3+dy+shadow*2][x+i*2+dx+shadow]=(shadow?'t':c)
 }))
 x+=rows[0].length*2+3
 }
}
line('MASZYNKA',2,'a');line('DO MIESA',29,'o')
let machine=reduce('large/grinder.png',107,74)
machine.forEach((r,y)=>[...r].forEach((c,x)=>screen[60+y][26+x]=c))
function title(){
 let data=screen.map(r=>r.join(''))
 save('title/title',data,true)
 run('convert',['../title/title.png','-sample','640x272!','title-preview.png'])
}
title()

// Tiny monsters: cutlass wheel, blinking eye, mandibles, fly, crab, sentry.
sprite(13,'...aa.. ...a... a..o... aaotoaa ...o..a ...a... ..aa...',
'.aa.... ..a..aa ..otoa. ..tot.. .aoto.. aa..a.. ....aa.')
sprite(14,'..ooo.. .oaaao. oaa#aao oa###ao oaa#aao .oaaao. ..ooo..',
'...t... .tooot. ooooooo taaaaat ooooooo .tooot. ...t...')
sprite(38,'.t...t. toaoaot .a...a. o.....o .a...a. toaoaot .t...t.',
'o.....o .ottto. .ooooo. .aaaaa. .ooooo. .ottto. o.....o')
sprite(8,'aa...aa aaotoaa .attta. ..oao.. .tooot. ..tot.. ...o...',
'..o.o.. ..ttt.. aaoaoaa aaoooaa .atota. ..tot.. ...t...')
sprite(16,'aa.....aa oto...oto ot.ooo.to .toaaaot. ..ot#to.. .t.ooo.t. t.t...t.t t.t...t.t .t.....t.',
'..a...a.. .aoo.ooa. .ottttto. .tooooot. t.oaaao.t .ttooott. t..ttt..t ..t...t.. .t.....t.')
sprite(18,'...ttt... .ttotott. .tooooot. .o#####o. ttoaaaott .ot###to. .tooooot. .t.oto.t. ...tat...',
'.t.....t. .ottttto. t.ooooo.t to#####ot .o#aaa#o. .toaaaot. ..ta#at.. ...aaa... ....o....')
sprite(41,'..a.. .ooo. at#ta .ooo. ..a..','a...a .tot. .oao. .tot. a...a')
sprite(54,'o..o .aa. .tt. o..o','.oo. taat taat .oo.')
sprite(37,'..aa.. o.oo.o .oaao. .oaao. ot..to t....t')
sprite(45,'.toot. ttaatt .o##o. .oaao. .tttt. .o..o. a....a')
sprite(52,'a..o..a .tooot. ot###to .oaaao. .ta#at. ot.o.to a..t..a')
sprite(39,'o...a...o ot.ooo.to .toaaaot. .oa###ao. toa#o#aot .oa###ao. .toaaaot. ot.ooo.to o...a...o')
sprite(19,'.t.oo.t. .oooooo. ot#aa#to .ttoott. o..tt..o ...aa...')
// Convert the nine painted silhouettes to target pixel grids.
function cut(rows){
 let h=rows.length,w=rows[0].length, grid=rows.map(r=>[...r])
 function flood(x,y){
 if(x<0||x>=w||y<0||y>=h||grid[y][x]!=='#')return
 grid[y][x]='.'
 flood(x-1,y);flood(x+1,y);flood(x,y-1);flood(x,y+1)
 }
 for(let x=0;x<w;x++){flood(x,0);flood(x,h-1)}
 for(let y=0;y<h;y++){flood(0,y);flood(w-1,y)}
 return grid.map(r=>r.join(''))
}
function beast(n,cell,w,h,distance,details=[]){
 const x=[0,420,830,1254],y=[0,386,815,1254],i=cell%3,j=Math.floor(cell/3)
 let rows=reduce('large/beasts.png',w,h,(x[i+1]-x[i])+'x'+(y[j+1]-y[j])+'+'+x[i]+'+'+y[j]).map(r=>[...r])
 function stamp(x,y,pattern){
 pattern.split(' ').forEach((r,j)=>[...r].forEach((c,i)=>{if(c!=='.'&&rows[j+y]&&x+i>=0&&x+i<w)rows[j+y][i+x]=c}))
 }
 if(distance){
 let cy=Math.floor(h/2)+8
 for(let dir of [-1,1]){
 let cx=Math.floor(w/2)+distance*dir
 stamp(cx-4,cy-4,'..ttttt.. .ttaaatt. tt#####tt to#ooo#ot to#oao#ot to#ooo#ot tt#####tt .ttttttt. ..ttttt..')
 }
 }
 details.forEach(p=>stamp(...p))
 sprite(n,cut(rows.map(r=>r.join(''))).join(' '))
}
beast(35,0,77,35,30)
beast(47,1,37,67,16)
beast(36,2,83,38,28)
beast(50,3,43,44,17)
beast(42,4,96,44,36,[[26,7,'####tttttttttttttttttttt#### #aaa####tttttttttttt####aaa# #aaaaaoo####tttt####ooaaaaa# .##aaaooaa##tttt##aaooaaa##. ...########tttttt########...']])
beast(10,6,20,20,0,[[7,7,'aaaaaa aaooaa ao##oa ao##aa aaooaa aaaaaa']])
beast(25,7,22,22,0,[[7,6,'######## #aa##aa# t######t to#oo#ot to#oo#ot']])
beast(29,8,27,27)

// Half masks with a shared centre column on odd-width creatures.
function mask(n,s,odd=false){
 let rows=s.split(' ')
 sprite(n,rows.map(r=>r+[...r].reverse().slice(odd?1:0).join('')).join(' '))
}
// Razor boar
mask(5,'a...... aa..ooo .atoott .toooot ..o#### .ot#aa# oootooo ot#toot .a#t#oo .aat### ..aaata ...oot# ..ttt.. ..tt...')
// Broad gliding manta
mask(9,'aa....... .aa....oo .taat.ooo .tttaoooo ..ttot### ..tooo#aa ..toottoo .tot.tt## .ot...taa .t.....ot t......to ........t .......aa')
// Floating torch skull
mask(11,'..o..o. ..oo.oo .tooooo .toaaaa .oaaaaa ta####a to#oo#a .aaaa## .toatat ..taaaa ...too# ..oo.oo ..o..ot .....o.')
// Armoured walker with twin chain guns
mask(12,'......tt ..ot.ttt .ootttoo .otttttt .tt#ooo# tt##aaa# tttt#### .oo.tttt ttttot#o taat#ooo t##t.ott taat.tt# ....tt#. ...ott.. ..tttt.. ..aaaa..')
// Spiked shell and cannon
mask(24,'a......o aa..a.oo .at.aoot .tttoott ..tooooo .to##### .o#aaaaa oo#at### oott##oo tt.t#oaa .o.t#oa# .o.tt#oa .tt.tt## ..o..ttt .aa...ot a.....tt')
// Bell with hanging hooks
mask(26,'......aa .....att .....to# ....tttt ...toooo ..tootto .too#### .tooa##a tttttttt ..o.taoo ..o..too .ttt..oo .a....ot .a.a..t. .aaa..a. ..a.....')
// Three-eyed turret
mask(28,'...o.... ...oo.tt ..ootttt .tttttoo .t#aa#oa .to##ooo .ottt### oo#taaaa ot.to### .o..taaa .tt.oooo ..ott.tt ..tt..ot .tta..ta aaa....a',true)
// Floating squid and drill
mask(27,'....oo ...oot ..tooo .oo### .o#aaa too### .tttoo .o.tot ot.t.t o..o.o ...a..',true)
mask(30,'a....t at..tt .tttoo .toooo oo#### otaa#a .otttt .o.aaa t..to# ...#ao .....a',true)


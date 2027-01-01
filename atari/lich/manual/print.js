const {chromium}=require(process.env.PLAYWRIGHT||'playwright');
(async()=>{const b=await chromium.launch(process.env.CHROMIUM?{executablePath:process.env.CHROMIUM}:{});
const p=await b.newPage();await p.goto('file://'+process.argv[2],{waitUntil:'load'});await p.evaluate(()=>document.fonts.ready);
const over=await p.evaluate(()=>[...document.querySelectorAll('.page')].map((s,i)=>{const r=s.getBoundingClientRect();const m=(s.querySelector('.in')||s);const b=m.getBoundingClientRect();let mx=0,mr=0;m.querySelectorAll('*').forEach(e=>{const q=e.getBoundingClientRect();mx=Math.max(mx,q.bottom);mr=Math.max(mr,q.right)});return (mx>b.bottom+1||mr>b.right+1)?`page ${i+1}: over by ${Math.round(mx-b.bottom)} / ${Math.round(mr-b.right)}`:null}).filter(Boolean));
console.log(over.join('\n')||'no overflow');
await p.pdf({path:process.argv[3],width:'148mm',height:'210mm',printBackground:true,preferCSSPageSize:true});await b.close()})()

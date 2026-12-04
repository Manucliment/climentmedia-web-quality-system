// EST-07 · a cell with grid-column: span 2 fills two tracks (4-dec-2026). Run in a real Chrome:
//   perl qa-master.pl --snippet > /tmp/snip.js; node span-dos.cjs /tmp/snip.js
// Expected: 10 + span-2 -> 0 uneven rows; 11 plain -> 1; 10 plain -> 1.
const pp=require(process.env.PUPPETEER||"puppeteer-core");
const cell='<li style="height:60px;border:1px solid #ccc">x</li>';
const pag=(n,span)=>`<!doctype html><html><body><main><h1>t</h1><ul class="rejilla" style="display:grid;grid-template-columns:repeat(6,1fr);list-style:none;padding:0">${cell.repeat(n)}${span?'<li style="height:60px;grid-column:span 2">+13</li>':''}</ul><footer>f</footer></main></body></html>`;
(async()=>{const b=await pp.launch({executablePath:process.env.CHROME||'/usr/bin/google-chrome',args:['--no-sandbox']});
for(const [n,s,esp] of [[10,true,0],[11,false,1],[10,false,1]]){const p=await b.newPage();await p.setViewport({width:1298,height:900});await p.setContent(pag(n,s));
const r=await p.evaluate(fs.readFileSync('process.argv[2]','utf8'));const o=typeof r==='string'?JSON.parse(r):r;console.log(`${n} celdas${s?' + 1 de span 2':''}: filas_cojas=${o.filas_cojas} (espera ${esp}) ${o.filas_cojas===esp?'OK':'MAL'}`);await p.close();}
await b.close();})().catch(e=>{console.error(e);process.exit(1)});

const {chromium}=require('playwright'),http=require('http'),fs=require('fs');
const sv=http.createServer((q,r)=>{const f=__dirname+decodeURI(q.url.split('?')[0]);if(!fs.existsSync(f)){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':f.endsWith('js')?'text/javascript':f.endsWith('html')?'text/html':'application/octet-stream'});fs.createReadStream(f).pipe(r)}).listen(8123);
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage();p.on('pageerror',e=>console.log(String(e)));p.on('console',m=>m.type()=='error'&&console.log(m.text()));
await p.goto('http://localhost:8123/t3.html');await p.waitForFunction('window.ready');
const J=JSON.parse(fs.readFileSync(process.argv[2]));for(const [n,c] of Object.entries(J)){const d=await p.evaluate(c=>shot(c),c);console.log(n,JSON.stringify((await p.evaluate('last')).slice(0,1)));fs.writeFileSync(__dirname+'/../'+n+'.png',Buffer.from(d.split(',')[1],'base64'))}
await b.close();sv.close()})()

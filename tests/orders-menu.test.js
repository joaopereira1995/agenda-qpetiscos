'use strict';
const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const read=p=>fs.readFileSync(p,'utf8');
(async()=>{const browser=await chromium.launch({headless:true,args:['--no-sandbox']});fs.mkdirSync('qa-orders',{recursive:true});
try{for(const native of [false,true])for(const theme of ['white','night','lightbrown','brown']){
 const page=await browser.newPage({viewport:native?{width:390,height:844}:{width:1366,height:768}});const errors=[];page.on('pageerror',e=>errors.push(e.message));
 // Real production HTML and menu markup; isolate external session and backend only.
 await page.route('**/*',async r=>{const u=new URL(r.request().url());if(u.origin==='https://qa.invalid'){let p=u.pathname.replace(/^\/beta\//,'').replace(/^\//,'');if(!p)p='index.html';if(p==='core/bootstrap.js'||p==='core/build-info.js'){await r.fulfill({contentType:'application/javascript',body:''});return;}if(fs.existsSync(p)&&fs.statSync(p).isFile()){await r.fulfill({path:p});return;}}if(u.hostname==='cdn.jsdelivr.net'){await r.fulfill({contentType:'application/javascript',body:'window.supabase={createClient:()=>({auth:{onAuthStateChange:()=>{}},rpc:async()=>({data:[]})})};'});return;}await r.abort();});
 if(native)await page.addInitScript(()=>{window.QPetiscosNative={isBeta:()=>true,betaEditing:()=>true};});
 await page.goto('https://qa.invalid/beta/');await page.evaluate(t=>{document.documentElement.dataset.theme=t;user={id:'qa'};device={id:'qa-device'};document.querySelector('main').hidden=false;document.getElementById('login').hidden=true;setTab('more');},theme);
 const menu=page.locator('#moreOrders');await menu.waitFor({state:'visible'});assert.equal(await page.evaluate(()=>typeof window.qpOrderDirectoryOpen),'function');
 await menu.click();await page.locator('#qpOrderDirectory[open]').waitFor();await page.getByText('Sem pedidos ativos.',{exact:true}).waitFor();await page.getByRole('button',{name:'Histórico',exact:true}).click();await page.getByText('Sem pedidos encerrados.',{exact:true}).waitFor();
 await page.locator('#qpOrderDirectory input[type=search]').fill('Mesa 4');await page.locator('#qpOrderDirectory input[type=date]').fill('2026-12-10');await page.locator('#qpOrderDirectory select').selectOption('dinner');await page.getByRole('button',{name:'Pesquisar',exact:true}).click();await page.getByText('Sem pedidos encerrados.',{exact:true}).waitFor();
 await page.screenshot({path:'qa-orders/menu-'+(native?'native':'web')+'-'+theme+'.png',fullPage:true});assert.deepEqual(errors,[]);await page.close();console.log('PASS real menu '+(native?'native bridge':'web')+' '+theme);
}}finally{await browser.close()}})().catch(e=>{console.error(e);process.exitCode=1;});

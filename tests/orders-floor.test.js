'use strict';
const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const read=p=>fs.readFileSync(p,'utf8');
const src=read('core/tables.js'),prefix=src.slice(src.indexOf('const G1 ='),src.indexOf('const B5=')),mount=src.slice(src.indexOf('window.qpMountTables=function'),src.indexOf('\n})();\nfunction qpSwapAndroidNavigation'));
(async()=>{const browser=await chromium.launch({headless:true,args:['--no-sandbox']});
fs.mkdirSync('qa-orders',{recursive:true});
try{for(const [width,height] of [[1366,900],[820,1100],[390,844]])for(const theme of ['white','night','lightbrown','brown']){
 const page=await browser.newPage({viewport:{width,height},hasTouch:width<500,isMobile:width<500});const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.setContent('<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><html class="'+(width>=768?'qpDesktop':'')+'" data-theme="'+theme+'"><body><main><section id="tablesPanel"><div class="qpTablesHeading"></div><div id="tablesHost"></div></section><div id="syncBanner"></div></main></body></html>');
 await page.addStyleTag({content:read('shared/themes.css')+'\n'+read('shared/base.css')+'\n'+(width>=768?read('desktop/desktop.css')+'\n':'')+read('shared/tables.css')});
 await page.addScriptTag({content:`
 const qpBeta=true,user={id:'qa'},device={id:'qa-device'},busy=false,tab='tables',searching=false,events=[{id:'reservation'}],qpReadOnly=()=>false,today=()=> '2026-12-10',iso=d=>d.toISOString().slice(0,10),refresh=async()=>{},feedback=()=>{},openForm=()=>{},showDetails=e=>window.reservation=e.id,qi=()=>'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor"><path d="M4 4H20V20H4Z"/></svg>';
 `+prefix+`
 const v={id:'layout',geometry_version:2,revision:1,groups:G2.groups.map((g,i)=>({id:'group-'+(i+1),number:i+1,members:g.map(id=>({...G2.parts.find(p=>p.id===id),unit_id:id,rotation:0}))}))};
 const pending=[{id:'reservation',group_id:'group-5',number:5,name:'Rui Costa',time:'20:15',people:5}];
 const occ={id:'occupancy',group_id:'group-4',name:'Cláudia Moreira',time:'19:30',people:3};
 const record={has:true,fresh:true,value:v,lastRead:Date.now(),ops:{server_time:'2026-12-10T19:30:00Z',receivedAt:performance.now(),pending,occupancies:[occ]}};
 const B5={context:(date,service)=>({date,service,key:date+'/'+service}),entry:()=>record,online:()=>true,closed:()=>false,stateFor:(e,g)=>g.id==='group-4'?'occupied':g.id==='group-5'?'reserved':'free',stateLabel:s=>({occupied:'Ocupada',reserved:'Reservada',free:'Livre'})[s],rows:v=>v.groups,rt:()=> 'ready',read:async()=>v,message:e=>e.message,watch:()=>{},occupant:(e,g)=>g.id==='group-4'?occ:null,pendingFor:(e,g)=>pending.filter(p=>p.group_id===g.id)};
 window.orderOpens=[];window.qpOrderOpen=(id,n)=>window.orderOpens.push([id,n]);window.qpOrderActive=id=>id==='group-4';window.qpOrderSummary=id=>id==='group-4'?{count:3,cents:2360}:null;
 `+mount+`
 window.qpMountTables(document.getElementById('tablesHost'));window.qpTablesOpen('2026-12-10','dinner');
 `});
 const table=n=>page.locator('.qpTable[data-table="'+n+'"]');
 const detail=page.locator('#qpTablesDetail');
 await table(4).locator('rect').first().click();await detail.getByRole('button',{name:'Pedido de mesa',exact:true}).waitFor();assert.equal(await page.evaluate(()=>window.orderOpens.length),0);assert.equal(await detail.getByRole('button',{name:'Pedido de mesa',exact:true}).count(),1);assert.equal(await detail.getByRole('button',{name:'Libertar mesa',exact:true}).count(),1);
 const primary=await detail.getByRole('button',{name:'Pedido de mesa',exact:true}).evaluate(e=>({bg:getComputedStyle(e).backgroundColor,fg:getComputedStyle(e).color}));assert.notEqual(primary.bg,'rgba(0, 0, 0, 0)');assert.notEqual(primary.bg,primary.fg);
 await page.screenshot({path:'qa-orders/floor-'+width+'-'+theme+'.png',fullPage:true});
 await detail.getByRole('button',{name:'Pedido de mesa',exact:true}).click();assert.deepEqual(await page.evaluate(()=>window.orderOpens),[['group-4',4]]);
 await table(2).locator('rect').first().click();assert.equal(await detail.getByRole('button',{name:'Ocupar mesa',exact:true}).count(),1);assert.equal(await detail.getByRole('button',{name:/pedido/i}).count(),0);
 await table(5).locator('rect').first().click();assert.equal(await detail.getByRole('button',{name:'Confirmar chegada',exact:true}).count(),1);await detail.getByRole('button',{name:'Consultar reserva',exact:true}).click();assert.equal(await page.evaluate(()=>window.reservation),'reservation');
 await page.locator('#qpTablesEdit').click();await table(1).locator('rect').first().click();const split=detail.getByRole('button',{name:'Separar mesas',exact:true});assert.equal(await split.count(),1);await split.click();assert.match(await page.locator('.qpTableStatus').textContent(),/Arrasta o componente/);
 await page.screenshot({path:'qa-orders/split-'+width+'-'+theme+'.png',fullPage:true});
 assert.deepEqual(errors,[]);console.log('PASS floor '+width+' '+theme+' occupied/free/reserved, explicit order, reserve and split controls');await page.close();
}}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});

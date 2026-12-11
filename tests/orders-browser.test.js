'use strict';
const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const read=p=>fs.readFileSync(p,'utf8');
(async()=>{
const browser=await chromium.launch({headless:true,args:['--no-sandbox']});
fs.mkdirSync('qa-orders',{recursive:true});
try {
const tapPage=await browser.newPage({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
await tapPage.setContent('<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><svg id="svg" width="300" height="300" style="touch-action:pan-y"><g data-table="3"><rect x="20" y="20" width="120" height="100" fill="red"/></g></svg>');
const tableSource=read('core/tables.js'),handlers=tableSource.slice(tableSource.indexOf('let orderTap=null;'),tableSource.indexOf("svg.addEventListener('keydown'",tableSource.indexOf('let orderTap=null;')));
await tapPage.evaluate(handlers=>{
 const svg=document.querySelector('#svg'),qpBeta=true;let editing=false,drag=null,selection=null,splitting=false;
 const canEdit=()=>true,locked=()=>false,say=()=>{},select=n=>selection=n,sessionOwner=()=> 'owner',key=()=> 'service',groupRow=()=>({id:'group'});window.opened=[];window.occupied=true;window.selectedTable=()=>selection;const currentOccupant=()=>window.occupied?{}:null;
 window.qpOrderOpen=()=>{};const openOrderFor=n=>window.opened.push(n);
 const renderTables=()=>{svg.innerHTML='<g data-table="3"><rect x="20" y="20" width="120" height="100" fill="red"/></g>';};
 eval(handlers);
},handlers);
await tapPage.touchscreen.tap(60,60);assert.deepEqual(await tapPage.evaluate(()=>window.opened),[]);assert.equal(await tapPage.evaluate(()=>window.selectedTable()),3);await tapPage.evaluate(()=>window.occupied=false);await tapPage.touchscreen.tap(60,60);assert.deepEqual(await tapPage.evaluate(()=>window.opened),[]);console.log('PASS Chromium occupied and free tables select without opening');
await tapPage.close();

for(const [width,height] of [[1366,768],[390,844]]){
 for(const theme of ['white','night','lightbrown','brown']){
 const page=await browser.newPage({viewport:{width,height},hasTouch:width<500,isMobile:width<500});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 const index=read('index.html'),menu=index.match(/<button[^>]*id="moreOrders"[^>]*>[\s\S]*?<\/button>/)[0];
 await page.setContent('<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><html data-theme="'+theme+'"><body><section id="morePanel" class="mgPanel">'+menu+'</section></body></html>');
 await page.addStyleTag({content:read('shared/themes.css')+'\n'+read('shared/base.css')});
 await page.addScriptTag({content:`
 window.qpActiveProfile=()=>({id:'joao'});const feedback=()=>{};window.qpProfiles={lookup:id=>id==='miguel'?{id,name:'MIGUEL',avatar:'assets/profiles/miguel.webp'}:id==='joao'?{id,name:'JOÃO',avatar:'assets/profiles/joao.webp'}:null};let lockHolder='miguel';const qpBeta=true,user={id:'qa'},device={id:'qa-device'},qpReadOnly=()=>false;
 const store=new Map();Object.defineProperty(window,'localStorage',{value:{getItem:k=>store.get(k)||null,setItem:(k,v)=>store.set(k,v),removeItem:k=>store.delete(k)}});
 let request=null,revision=0,confirmed=null,closeCalls=0,directoryCalls=[],directoryEditable=false,targets=[];const setTab=t=>targets.push(t);window.qpTablesTarget=(...args)=>targets.push(args);
 const db={rpc:async(name,args)=>{if(name==='qp_order_directory'){directoryCalls.push(args);return {data:confirmed?[{...confirmed,table_number:3,group_id:'qa-group',service_date:'2026-12-10',service:'dinner',state:args.p_state,id:'qa-order',updated_at:'2026-12-10T19:30:00Z',can_edit:directoryEditable,occupancy_id:'qa-occ',author_profile:'joao'}]:[]};}if(name==='qp_order_edit_lock_v2')return {data:{acquired:args.p_release||!lockHolder,profile:lockHolder}};if(name==='qp_order_close'){closeCalls++;return {data:{}};}if(name==='qp_order_submit_v2'){request=args;revision++;confirmed={revision,total_cents:args.p_lines.reduce((sum,l)=>sum+QPOrderCore.catalog.find(v=>v.id===l.id).cents*l.quantity,0),notes:args.p_notes,lines:args.p_lines.map(l=>({...QPOrderCore.catalog.find(v=>v.id===l.id),quantity:l.quantity,notes:l.notes}))};return {data:confirmed};}throw Error(name);},from:()=>{const q={select:()=>q,eq:()=>q,maybeSingle:async()=>({data:confirmed}),then:(resolve)=>resolve({data:confirmed?[{group_id:'qa-group'}]:[]})};return q;}};
 `});
 await page.addScriptTag({content:read('core/orders-core.js')});await page.addScriptTag({content:read('core/orders-ui.js')});
 assert.ok(await page.locator('#moreOrders').isVisible());assert.equal(await page.evaluate(()=>typeof window.qpOpenOrderDirectory),'function');
 await page.evaluate(()=>qpOrderOpen('qa-group',3,()=>{}));const lock=page.locator('.qpOrderLockPanel');await lock.waitFor();assert.match(await lock.textContent(),/MIGUEL/);assert.equal(await lock.locator('img').getAttribute('src'),'assets/profiles/miguel.webp');assert.equal(await page.locator('.qpOrderProduct').first().isDisabled(),true);await page.screenshot({path:'qa-orders/lock-'+width+'-'+theme+'.png'});await page.evaluate(()=>lockHolder=null);await lock.waitFor({state:'hidden',timeout:8000});assert.equal(await page.locator('.qpOrderProduct').first().isEnabled(),true);
 const card=page.locator('.qpOrderProduct').filter({hasText:'“A Madeirense”'}).first();await card.click();
 const panel=page.locator('.qpOrderPanel');await panel.waitFor();
 const rect=await panel.boundingBox();assert.ok(rect.width<=480.1);assert.ok(rect.x>=0&&rect.y>=0&&rect.x+rect.width<=width+.1&&rect.y+rect.height<=height+.1);
 if(width>500){assert.ok(Math.abs(rect.x+rect.width/2-width/2)<2);assert.ok(Math.abs(rect.y+rect.height/2-height/2)<2);}
 else assert.ok(Math.abs(rect.y+rect.height-height)<2);
 assert.equal(await panel.locator('.qpOrderDose').count(),2);assert.equal(await panel.locator('.qpOrderDose[aria-pressed=true] strong').textContent(),'1');
 assert.equal(await panel.locator('.qpOrderIngredient').count(),8);const egg=panel.locator('.qpOrderIngredient').filter({hasText:'ovo'});await egg.click();assert.match(await egg.textContent(),/SEM ovo/);
 const eggs=await egg.evaluate(x=>({fg:getComputedStyle(x).color,bg:getComputedStyle(x).backgroundColor}));assert.equal(eggs.fg,'rgb(255, 255, 255)');assert.equal(eggs.bg,'rgb(152, 47, 53)');
 await panel.locator('.qpOrderDose').first().click();await panel.locator('.qpOrderQuantity button').last().click();
 await panel.locator('textarea').fill('Bem passado');
 await page.screenshot({path:'qa-orders/'+width+'-'+theme+'.png'});
 const save=panel.getByRole('button',{name:'Adicionar ao pedido (2)'});const saveRect=await save.boundingBox();assert.ok(saveRect&&saveRect.y>=0&&saveRect.y+saveRect.height<=height+.1,'Save button outside viewport');
 await save.click();assert.equal(await page.locator('.qpOrderCount').textContent(),'2');
 if(width<500){await page.locator('.qpOrderCartButton').click();assert.equal(await page.locator('.qpOrderSearch').isVisible(),false);assert.equal(await page.locator('.qpOrderCatBar').isVisible(),false);assert.equal(await page.locator('.qpOrderDesktopTitle').isVisible(),false);}await page.screenshot({path:'qa-orders/cart-'+width+'-'+theme+'.png'});
 assert.match(await page.locator('.qpOrderLines').textContent(),/SEM OVO/);assert.match(await page.locator('.qpOrderLines').textContent(),/1\/2/);
 await page.locator('.qpOrderSend').click();await page.waitForFunction(()=>!!request);const submitted=await page.evaluate(()=>request);
 assert.equal(submitted.p_lines[0].quantity,2);assert.equal(submitted.p_lines[0].id,'2-1-1');assert.equal(submitted.p_lines[0].notes,'SEM OVO · Bem passado');
 await page.getByText('Pedido enviado.',{exact:true}).waitFor();
 if(width<500)await page.locator('.qpOrderCartTitle').getByRole('button',{name:'Voltar à ementa',exact:true}).click();
 await page.locator('#qpOrderEditor').getByRole('button',{name:'Fechar',exact:true}).click();
 await page.evaluate(()=>{lockHolder='joao';});await page.evaluate(()=>qpOrderOpen('qa-group',3,()=>{}));await lock.waitFor();assert.match(await lock.textContent(),/JOÃO/);await page.evaluate(()=>{confirmed.lines[0].quantity=3;confirmed.total_cents=confirmed.lines[0].cents*3;confirmed.revision=++revision;lockHolder=null;});await lock.waitFor({state:'hidden',timeout:8000});assert.equal(await page.locator('.qpOrderCount').textContent(),'3');
 await page.context().setOffline(true);await page.evaluate(()=>window.dispatchEvent(new Event('offline')));await lock.waitFor();assert.equal(await page.locator('.qpOrderProduct').first().isDisabled(),true);
 await page.context().setOffline(false);await page.evaluate(()=>window.dispatchEvent(new Event('online')));await lock.waitFor({state:'hidden',timeout:8000});assert.equal(await page.locator('.qpOrderCount').textContent(),'3');await page.locator('#qpOrderEditor').getByRole('button',{name:'Fechar',exact:true}).click();
 await page.evaluate(()=>{window.confirm=()=>{throw Error('Native confirm forbidden');};window.closeResult=qpOrderClose({date:'2026-12-10',service:'dinner'},{revision:1},{id:'occ',group_id:'qa-group'});});
 const confirmation=page.locator('#qpOrderConfirm');await confirmation.waitFor();
 assert.match(await confirmation.textContent(),/Libertar mesa e encerrar pedido/);
 const bounds=await confirmation.boundingBox();assert.ok(bounds.x>=0&&bounds.y>=0&&bounds.x+bounds.width<=width+1&&bounds.y+bounds.height<=height+1);
 await page.screenshot({path:'qa-orders/close-'+width+'-'+theme+'.png'});
 await confirmation.getByRole('button',{name:'Cancelar',exact:true}).click();assert.equal(await page.evaluate(()=>window.closeResult),null);assert.equal(await page.evaluate(()=>closeCalls),0);
 await page.evaluate(()=>{window.closeResult=qpOrderClose({date:'2026-12-10',service:'dinner'},{revision:1},{id:'occ',group_id:'qa-group'});});
 await confirmation.getByRole('button',{name:'Libertar mesa',exact:true}).click();assert.equal(await page.evaluate(()=>window.closeResult),true);assert.equal(await page.evaluate(()=>closeCalls),1);
 await page.locator('#moreOrders').click();const directory=page.locator('#qpOrderDirectory');await directory.locator('.qpDirectoryRow').first().waitFor();
 assert.equal(await directory.locator('.qpDirectoryPager').isVisible(),false);assert.match(await directory.locator('.qpDirectoryRow').first().textContent(),/10\/12\/2026/);
 const list=directory.locator('.qpDirectoryList'),detail=directory.locator('.qpDirectoryDetail');
 assert.equal(await list.isVisible(),true);assert.equal(await detail.isVisible(),width>=768);
 await directory.locator('input[type=search]').fill('Mesa 3');await page.waitForFunction(()=>directoryCalls.at(-1)?.p_query==='Mesa 3');await directory.locator('.qpDirectoryRow').first().waitFor();
 await directory.locator('input[type=date]').fill('2026-12-10');await directory.locator('select').selectOption('dinner');await page.waitForFunction(()=>directoryCalls.at(-1)?.p_service==='dinner');await directory.locator('.qpDirectoryRow').first().waitFor();assert.deepEqual(await page.evaluate(()=>{const a=directoryCalls.at(-1);return [a.p_query,a.p_date,a.p_service];}),['Mesa 3','2026-12-10','dinner']);
 await directory.getByRole('button',{name:'Limpar filtros'}).click();await directory.locator('.qpDirectoryRow').first().waitFor();assert.equal(await directory.locator('input[type=search]').inputValue(),'');
 await page.screenshot({path:'qa-orders/directory-'+width+'-'+theme+'.png'});
 await directory.locator('.qpDirectoryRow').first().click();assert.equal(await detail.isVisible(),true);assert.equal(await list.isVisible(),width>=768);
 assert.match(await detail.textContent(),/Total do pedido/);assert.match(await detail.textContent(),/Última edição: JOÃO/);assert.match(await detail.textContent(),/SEM OVO/);assert.equal(await detail.getByRole('button',{name:'Editar pedido'}).count(),0);
 const footer=await detail.locator('.qpDirectoryFooter').boundingBox();assert.ok(footer&&footer.y+footer.height<=height+1);
 await page.screenshot({path:'qa-orders/directory-detail-'+width+'-'+theme+'.png'});
 if(width<768){await detail.getByRole('button',{name:'Voltar aos pedidos'}).click();assert.equal(await list.isVisible(),true);}
 await directory.getByRole('button',{name:'Histórico',exact:true}).click();await directory.locator('.qpDirectoryRow').first().waitFor();await directory.locator('.qpDirectoryRow').first().click();assert.match(await detail.textContent(),/Encerrado/);assert.equal(await page.evaluate(()=>directoryCalls.at(-1).p_state),'closed');
 await directory.locator('.qpDirectoryHeader h2').click();assert.equal(await directory.isVisible(),true);await page.mouse.click(2,2);await directory.waitFor({state:'hidden'});
 await page.locator('#moreOrders').click();await directory.locator('.qpDirectoryRow').first().waitFor();await directory.locator('.qpDirectoryHeader').getByRole('button',{name:'Fechar',exact:true}).click();await directory.waitFor({state:'hidden'});
 await page.evaluate(()=>directoryEditable=true);await page.locator('#moreOrders').click();await directory.locator('.qpDirectoryRow').first().waitFor();await directory.locator('.qpDirectoryRow').first().click();await detail.getByRole('button',{name:'Editar pedido'}).click();assert.deepEqual(await page.evaluate(()=>targets),['tables',['2026-12-10','dinner','qa-group','order','qa-occ']]);await directory.waitFor({state:'hidden'});
 assert.deepEqual(errors,[]);
 console.log('PASS '+width+' '+theme+' editor, confirmation, actual menu markup, directory, search and filters');
 await page.close();
 }
}
}finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});

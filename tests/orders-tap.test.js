'use strict';
const fs=require('node:fs'),assert=require('node:assert/strict');
const src=fs.readFileSync('core/tables.js','utf8');
const handlers=src.slice(src.indexOf('let orderTap=null;'),src.indexOf("svg.addEventListener('keydown'",src.indexOf('let orderTap=null;')));
assert.ok(handlers.includes("pointerdown"));
function setup(occupied=false){
const listeners={},opened=[],svg={addEventListener:(k,v)=>listeners[k]=v,setPointerCapture:()=>{}};
let editing=false,drag=null,selection=null,splitting=false,owner='owner',context='today',group='group-3';
const qpBeta=true,window={qpOrderOpen:()=>{}},canEdit=()=>true,locked=()=>false,say=()=>{},renderTables=()=>{},select=n=>selection=n,sessionOwner=()=>owner,key=()=>context,groupRow=()=>({id:group}),openOrderFor=n=>opened.push(n),currentOccupant=()=>occupied?{}:null;
eval(handlers);
const event=(target,x=10,y=10,id=1)=>({button:0,target:{closest:()=>target?{dataset:{table:3}}:null},pointerId:id,clientX:x,clientY:y});
return {listeners,opened,event,changeGroup:()=>group='other',selected:()=>selection};
}
let t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[]);assert.equal(t.selected(),3);
t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointermove(t.event(false,10,40));t.listeners.pointerup(t.event(false,10,40));assert.deepEqual(t.opened,[]);
t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointercancel(t.event(false));t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[]);
t=setup();t.listeners.pointerdown(t.event(true));t.changeGroup();t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[]);
t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointerup(t.event(false,10,10,2));assert.deepEqual(t.opened,[]);t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[]);assert.equal(t.selected(),3);
t=setup(true);t.listeners.pointerdown(t.event(true));t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[]);assert.equal(t.selected(),3);
console.log('PASS: occupied table selected without opening order');
console.log('PASS: all tables only select, never auto-open an order');

// Native TEST WebView must intercept bundled order scripts, not request absent Stable files.
const index=fs.readFileSync('index.html','utf8');
const activity=fs.readFileSync('android-app/app/src/main/java/pt/qpetiscos/agenda/MainActivity.java','utf8');
for(const path of ['core/orders-core.js','core/orders-ui.js']){
 assert.ok(index.includes('src="'+path+'"'));
 assert.ok(activity.includes('!local.equals("'+path+'")'));
 assert.ok(fs.existsSync(path));
}
console.log('PASS: Android WebView bundled order module whitelist');

// Android TEST navigation swap; Web and Stable keep original navigation.
const navSource=src.slice(src.indexOf('function qpSwapAndroidNavigation('),src.indexOf('(function(){const host=document.getElementById(\'tablesHost\')',src.indexOf('function qpSwapAndroidNavigation(')));
const swap=new Function(navSource+';return qpSwapAndroidNavigation;')();
function fixture(){const slot={dataset:{tab:'events'},innerHTML:'Eventos'},more={innerHTML:'Mesas'},opened=[];return {slot,more,opened,nav:{querySelector:()=>slot},go:t=>opened.push(t)};}
for(const [native,beta,expected] of [[{},true,true],[null,true,false],[{},false,false]]){const f=fixture();assert.equal(swap(native,beta,f.nav,f.more,n=>'<svg>'+n+'</svg>',f.go),expected);assert.equal(f.slot.dataset.tab,expected?'tables':'events');if(expected){assert.ok(f.slot.innerHTML.includes('Mesas'));assert.ok(f.more.innerHTML.includes('Eventos'));f.more.onclick();assert.deepEqual(f.opened,['events']);}else assert.equal(f.more.innerHTML,'Mesas');}
console.log('PASS: Android TEST main navigation and Events relocation; Web and Stable unchanged');

assert.ok(src.includes("B5.stateFor(record(),groupRow(n))!=='occupied'"));
assert.ok(src.includes("add('Separar mesas'"));
assert.ok(src.includes("add('Consultar reserva'"));
const widget=fs.readFileSync('android-app/app/src/main/java/pt/qpetiscos/agenda/TablesWidget.java','utf8');
assert.ok(widget.includes('target+"&action=order"'));assert.ok(widget.includes('&action=release'));assert.ok(widget.includes('&occupancy='));assert.ok(index.includes('id="moreOrders"'));
console.log('PASS: explicit occupied-only order, reserve and split actions, widget route and menu guards');

const desktop=fs.readFileSync('desktop/desktop.js','utf8');assert.ok(desktop.includes("...(qpBeta?[['orders','Pedidos','list']]:[])"));assert.ok(desktop.includes("if(t==='orders')$('moreOrders').click()"));assert.ok(widget.includes('(known||late)&&selected!=null&&"occupied".equals(selected.state)'));assert.ok(widget.includes('hitIntent(c,v,j==0?orderIntent:releaseIntent'));assert.ok(widget.includes('releaseIntent!=null?releaseIntent:intent'));console.log('PASS: desktop entry and independent guarded widget intents');

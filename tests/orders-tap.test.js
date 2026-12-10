'use strict';
const fs=require('node:fs'),assert=require('node:assert/strict');
const src=fs.readFileSync('core/tables.js','utf8');
const handlers=src.slice(src.indexOf('let orderTap=null;'),src.indexOf("svg.addEventListener('keydown'",src.indexOf('let orderTap=null;')));
assert.ok(handlers.includes("pointerdown"));
function setup(){
const listeners={},opened=[],svg={addEventListener:(k,v)=>listeners[k]=v,setPointerCapture:()=>{}};
let editing=false,drag=null,selection=null,splitting=false,owner='owner',context='today',group='group-3';
const qpBeta=true,window={qpOrderOpen:()=>{}},canEdit=()=>true,locked=()=>false,say=()=>{},renderTables=()=>{},select=n=>selection=n,sessionOwner=()=>owner,key=()=>context,groupRow=()=>({id:group}),openOrderFor=n=>opened.push(n);
eval(handlers);
const event=(target,x=10,y=10,id=1)=>({button:0,target:{closest:()=>target?{dataset:{table:3}}:null},pointerId:id,clientX:x,clientY:y});
return {listeners,opened,event,changeGroup:()=>group='other'};
}
let t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[3]);
t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointermove(t.event(false,10,40));t.listeners.pointerup(t.event(false,10,40));assert.deepEqual(t.opened,[]);
t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointercancel(t.event(false));t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[]);
t=setup();t.listeners.pointerdown(t.event(true));t.changeGroup();t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[]);
t=setup();t.listeners.pointerdown(t.event(true));t.listeners.pointerup(t.event(false,10,10,2));assert.deepEqual(t.opened,[]);t.listeners.pointerup(t.event(false));assert.deepEqual(t.opened,[3]);
console.log('PASS: pointer capture, redraw, scroll, cancellation, changed group and pointer identity');

// Native TEST WebView must intercept bundled order scripts, not request absent Stable files.
const index=fs.readFileSync('index.html','utf8');
const activity=fs.readFileSync('android-app/app/src/main/java/pt/qpetiscos/agenda/MainActivity.java','utf8');
for(const path of ['core/orders-core.js','core/orders-ui.js']){
 assert.ok(index.includes('src="'+path+'"'));
 assert.ok(activity.includes('!local.equals("'+path+'")'));
 assert.ok(fs.existsSync(path));
}
console.log('PASS: Android WebView bundled order module whitelist');

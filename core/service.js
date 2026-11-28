// Operational service dashboard. Wide web only; existing events remain authoritative.
function svcAvailable(){return !window.QPetiscosNative&&matchMedia('(min-width:768px)').matches;}
let svcPeriod=null,svcAutoPeriod=null,svcDay='',svcExpanded={reserva:false,takeaway:false};
const svcStates={reserva:['pending','arrived','completed'],takeaway:['pending','preparing','ready','completed']};
const svcLabels={pending:'Pendente',arrived:'Chegou',preparing:'Em preparação',ready:'Pronto',completed:'Concluído'};
const svcActionIcons={reserva:['userCheck','userCheck'],takeaway:['chef','packageCheck','packageCheck']};
const svcActions={reserva:['Chegou','Chegou'],takeaway:['Preparar','Pronto','Pronto']};
// Reservations complete on arrival; takeaways complete on ready, including legacy intermediate records.
function svcNext(e){return !e.done&&(e.kind==='reserva'||(e.kind==='takeaway'&&['preparing','ready'].includes(svcState(e))))?'completed':svcStates[e.kind][svcStates[e.kind].indexOf(svcState(e))+1];}
function svcTransitionAllowed(e,target){const old=svcState(e),steps=svcStates[e.kind],i=steps.indexOf(old);return steps.includes(target)&&(target===svcNext(e)||target===steps[i-1]||(e.done&&target==='pending'));}
function svcNow(){const p=new Intl.DateTimeFormat('en-GB',{timeZone:'Europe/Lisbon',hour:'2-digit',minute:'2-digit',hourCycle:'h23'}).formatToParts(new Date());return Number(p.find(x=>x.type==='hour').value)*60+Number(p.find(x=>x.type==='minute').value);}
function svcRows(){const day=localDay();if(day!==svcDay){svcDay=day;svcPeriod=null;svcExpanded={reserva:false,takeaway:false};}const automatic=svcNow()<900?'lunch':'dinner';if(!svcPeriod||svcAutoPeriod!==automatic)svcPeriod=automatic;svcAutoPeriod=automatic;return events.filter(e=>e.date===day&&(svcPeriod==='lunch'?e.time<'15:00':e.time>='15:00')).sort((a,b)=>a.time.localeCompare(b.time)||a.name.localeCompare(b.name));}
function svcState(e){return e.done?'completed':svcStates[e.kind]?.includes(e.service)?e.service:'pending';}
function svcCard(e){const state=svcState(e),steps=svcStates[e.kind],i=steps.indexOf(state),done=state==='completed',disabled=busy||qpReadOnly()||$('syncBanner').dataset.state!=='ok'?' disabled':'',id=esc(e.id);return '<article class="svcCard" data-kind="'+esc(e.kind)+'" data-state="'+state+'"><div class="svcCardInfo"><div class="svcCardTitle"><strong>'+esc(e.time)+'</strong><b>'+esc(e.name)+'</b></div>'+(e.kind==='reserva'?'<small>'+qi('users')+' '+esc(e.people??'–')+' pessoas</small>':'')+(e.notes?'<div class="svcNotes">'+esc(e.notes)+'</div>':'')+'</div><div class="svcCardActions"><span class="qpSvcStateLine">'+qpTableBadge(e)+'<span class="svcState">'+qi(({pending:'clock',arrived:'userCheck',preparing:'chef',ready:'packageCheck',completed:'success'})[state])+' '+svcLabels[state]+'</span></span><div>'+(i>0?'<button type="button" class="svcUndo" data-svc-id="'+id+'" data-svc-state="'+(done?'pending':steps[i-1])+'" aria-label="'+(done?'Reabrir':'Reverter estado')+'"'+disabled+'>'+qi('undo')+'</button>':'')+(!done?'<button type="button" class="svcPrimary" data-svc-id="'+id+'" data-svc-state="'+svcNext(e)+'"'+disabled+'>'+qi(svcActionIcons[e.kind][i])+' '+svcActions[e.kind][i]+'</button>':'')+'<button type="button" class="svcDetail" data-svc-detail="'+id+'" aria-label="Ver detalhes">'+qi('edit')+'</button></div></div></article>';}
function svcFitHeight(){
 const panel=$('servicePanel');if(!svcAvailable()||panel.hidden||document.querySelector('main').hidden)return;
 const viewport=window.visualViewport?.height||window.innerHeight;
 const top=panel.getBoundingClientRect().top+window.scrollY;
 const bottom=parseFloat(getComputedStyle(document.querySelector('main')).paddingBottom)||0;
 panel.style.setProperty('--svc-available-height',Math.max(360,Math.floor(viewport-top-bottom))+'px');
}
window.addEventListener('resize',svcFitHeight);
window.visualViewport?.addEventListener('resize',svcFitHeight);
if(window.ResizeObserver){const observer=new ResizeObserver(svcFitHeight);observer.observe($('appHeader'));observer.observe($('syncBanner'));}
function renderService(){if(!svcAvailable()||tab!=='service'||searching)return;const rows=svcRows(),r=rows.filter(e=>e.kind==='reserva'),t=rows.filter(e=>e.kind==='takeaway'),count=(a,s)=>a.filter(e=>svcState(e)===s).length;
 $('svcHeaderDate').textContent=parse(svcDay).toLocaleDateString('pt-PT',{weekday:'long',day:'numeric',month:'long'});document.querySelectorAll('[data-svc-period]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.svcPeriod===svcPeriod)));
 $('svcMetrics').innerHTML=[[r.filter(e=>!e.done).length,'Por chegar','users'],[count(r,'completed'),'Reservas concluídas','userCheck'],[count(t,'preparing'),'Em preparação','chef'],[count(t,'completed'),'Takeaways concluídos','packageCheck']].map(([n,l,icon])=>'<div>'+qi(icon)+'<strong>'+n+'</strong><span>'+l+'</span></div>').join('');
 const host=$('svcColumns'),scroll=[...host.querySelectorAll('.svcScroll')].map(e=>e.scrollTop);host.innerHTML=[['reserva','Reservas',r],['takeaway','Takeaways',t]].map(([k,label,a])=>{const active=a.filter(e=>!e.done),finished=a.filter(e=>e.done);return '<section class="svcColumn"><h3><span>'+qi(k==='reserva'?'users':'bag')+' '+label+'</span><small>'+a.length+' '+(k==='reserva'?(a.length===1?'reserva':'reservas')+' · '+a.reduce((n,e)=>n+Number(e.people||0),0)+' '+(a.reduce((n,e)=>n+Number(e.people||0),0)===1?'pessoa':'pessoas'):(a.length===1?'pedido':'pedidos'))+'</small></h3><div class="svcScroll">'+(active.length?active.map(svcCard).join(''):'<p class="muted">Sem eventos ativos.</p>')+'<button type="button" class="svcCompleted" data-svc-expand="'+k+'" aria-expanded="'+svcExpanded[k]+'"><span>'+qi('success')+' Concluídos ('+finished.length+')</span> '+qi(svcExpanded[k]?'chevronUp':'chevronDown')+'</button>'+(svcExpanded[k]?finished.map(svcCard).join(''):'')+'</div></section>';}).join('');host.querySelectorAll('.svcScroll').forEach((el,i)=>el.scrollTop=scroll[i]||0);svcFitHeight();
 const ok=$('syncBanner').dataset.state==='ok';$('svcMessage').hidden=ok;$('svcMessage').textContent=dataLoaded?'Sem sincronização. Alterações indisponíveis.':'A carregar eventos…';$('svcFooter').innerHTML=(ok?qi('success'):qi('wifi'))+' '+(ok?'Sincronizado':'Sem ligação')+' · '+rows.filter(e=>e.done).length+'/'+rows.length+' concluídos';
}
$('moreService').remove();
$('svcHeaderRefresh').onclick=()=>{if(svcAvailable()&&device)refresh();};
$('servicePanel').onclick=async ev=>{const b=ev.target.closest('button');if(!b||!svcAvailable())return;if(b.dataset.svcPeriod){svcPeriod=b.dataset.svcPeriod;renderService();return;}if(b.dataset.svcExpand){const k=b.dataset.svcExpand;svcExpanded[k]=!svcExpanded[k];renderService();return;}if(b.dataset.svcDetail){showDetails(events.find(e=>e.id===b.dataset.svcDetail));return;}if(!b.dataset.svcId||busy||!device||qpReadOnly()||$('syncBanner').dataset.state!=='ok')return;const e=events.find(x=>x.id===b.dataset.svcId),target=b.dataset.svcState;if(!e||e.date!==localDay())return;const old=svcState(e),steps=svcStates[e.kind],i=steps.indexOf(old);if(!svcTransitionAllowed(e,target))return;await mutate(async()=>{check(await db.from('events').update({service_status:target,updated_by:device.id}).eq('id',e.id).eq('service_status',old).eq('completed',!!e.done).is('deleted_at',null).select('id').single());});renderService();};
const svcBack=window.qpBack;window.qpBack=()=>{if(svcBack())return true;if(tab==='service'){goHome();return true;}return false;};

// Local operational alert; one display per event per browser/device, persisted across reloads.
function svcAlertEligible(e,day,seconds){const parts=String(e.time).split(':').map(Number),remaining=parts[0]*3600+parts[1]*60-seconds;return e.kind==='takeaway'&&e.date===day&&!e.done&&['pending','preparing'].includes(svcState(e))&&remaining>0&&remaining<=300;}
const svcAlertSeen=new Set();let svcAlertHost=null,svcAlertDay='';
function svcAlerts(day,seconds){
 if(!svcAlertHost){svcAlertHost=document.createElement('aside');svcAlertHost.id='svcAlerts';svcAlertHost.setAttribute('aria-live','polite');document.body.append(svcAlertHost);}
 if(!svcAvailable()||tab!=='service'||searching||document.hidden||!device||$('syncBanner').dataset.state!=='ok'){svcAlertHost.hidden=true;return;}
 if(svcAlertDay!==day){svcAlertDay=day;svcAlertSeen.clear();svcAlertHost.replaceChildren();try{for(const id of JSON.parse(qpStorage.getItem('svc-alerts:'+device.id+':'+day)||'[]'))svcAlertSeen.add(id);}catch{}}
 svcAlertHost.hidden=false;
 const eligible=events.filter(e=>svcAlertEligible(e,day,seconds));
 for(const card of [...svcAlertHost.children])if(!eligible.some(e=>e.id===card.dataset.eventId))card.remove();
 for(const e of eligible){if(svcAlertSeen.has(e.id))continue;svcAlertSeen.add(e.id);try{qpStorage.setItem('svc-alerts:'+device.id+':'+day,JSON.stringify([...svcAlertSeen]));}catch{}
 const card=document.createElement('article');card.dataset.eventId=e.id;card.innerHTML='<div class="svcAlertHead">'+qi('clock')+'<strong>Takeaway a sair</strong><button type="button" aria-label="Fechar aviso">'+qi('close')+'</button></div><b>'+esc(e.time)+' · '+esc(e.name)+'</b><small>Entrega dentro de 5 minutos</small>';card.querySelector('button').onclick=()=>card.remove();svcAlertHost.append(card);setTimeout(()=>card.remove(),5000);}
}

const svcClockFormat=new Intl.DateTimeFormat('en-GB',{timeZone:'Europe/Lisbon',hour:'2-digit',minute:'2-digit',second:'2-digit',hourCycle:'h23'});
function svcTick(){if(!svcAvailable()||tab!=='service'||searching||document.hidden){if(svcAlertHost)svcAlertHost.hidden=true;return;}const now=svcClockFormat.formatToParts(new Date()),part=k=>now.find(x=>x.type===k).value;$('svcClockHM').textContent=part('hour')+':'+part('minute');$('svcClockSeconds').textContent=':'+part('second');if(svcDay!==localDay()||svcAutoPeriod!==(svcNow()<900?'lunch':'dinner'))renderService();svcAlerts(localDay(),Number(part('hour'))*3600+Number(part('minute'))*60+Number(part('second')));}
setInterval(svcTick,1000);document.addEventListener('visibilitychange',svcTick);


// Dedicated Service display. Fullscreen the document so dialogs and alerts remain visible.
const svcDisplayRoot=document.documentElement;
const svcDisplayButton=$('svcFullscreen');
let svcDisplayMode=false,svcDisplayBusy=false,svcNativeFull=false,svcWakeLock=null,svcWakePending=false,svcWakeGeneration=0,svcWakeAttempted=false;
const svcDisplayActive=()=>svcAvailable()&&tab==='service'&&!searching&&!document.querySelector('main').hidden;
const svcFullElement=()=>document.fullscreenElement||document.webkitFullscreenElement||null;
const svcFullRequest=()=>svcDisplayRoot.requestFullscreen||svcDisplayRoot.webkitRequestFullscreen;
const svcFullExit=()=>document.exitFullscreen||document.webkitExitFullscreen;
function svcDisplayPaint(){
 const active=svcDisplayActive();
 svcDisplayButton.hidden=!active;
 svcDisplayRoot.classList.toggle('svcFullscreen',active&&svcDisplayMode);
 svcDisplayButton.setAttribute('aria-pressed',String(svcDisplayMode));
 const label=svcDisplayMode?'Sair do ecrã inteiro':'Ativar ecrã inteiro';
 svcDisplayButton.title=label;svcDisplayButton.setAttribute('aria-label',label);
 svcDisplayButton.querySelector('path').setAttribute('d',svcDisplayMode?'M8 3v3a2 2 0 0 1-2 2H3m13-5v3a2 2 0 0 0 2 2h3m0 8h-3a2 2 0 0 0-2 2v3M3 16h3a2 2 0 0 1 2 2v3':'M8 3H5a2 2 0 0 0-2 2v3m13-5h3a2 2 0 0 1 2 2v3m0 8v3a2 2 0 0 1-2 2h-3M8 21H5a2 2 0 0 1-2-2v-3');
}
function svcWakeSync(){
 const wanted=svcDisplayActive()&&!document.hidden;
 if(!wanted){
  svcWakeGeneration++;svcWakeAttempted=false;
  const lock=svcWakeLock;svcWakeLock=null;
  if(lock)Promise.resolve(lock.release()).catch(()=>{});
  return;
 }
 if(!navigator.wakeLock?.request||svcWakeLock||svcWakePending||svcWakeAttempted)return;
 svcWakePending=true;svcWakeAttempted=true;const generation=svcWakeGeneration;
 (async()=>{
  try{
   const lock=await navigator.wakeLock.request('screen');
   if(generation!==svcWakeGeneration||!svcDisplayActive()||document.hidden){await lock.release();return;}
   svcWakeLock=lock;
   lock.addEventListener('release',()=>{if(svcWakeLock===lock)svcWakeLock=null;},{once:true});
  }catch(e){console.debug('Service screen wake lock unavailable',e);}
  finally{svcWakePending=false;if(generation!==svcWakeGeneration)svcWakeSync();}
 })();
}
async function svcDisplayLeave(){
 svcDisplayMode=false;svcDisplayPaint();
 if(svcNativeFull&&svcFullElement()===svcDisplayRoot){
  const exit=svcFullExit();if(exit)try{await exit.call(document);}catch(e){console.debug('Service fullscreen exit unavailable',e);}
 }
 svcNativeFull=false;
}
function svcDisplaySync(){
 if(!svcDisplayActive()&&svcDisplayMode)void svcDisplayLeave();
 svcDisplayPaint();svcWakeSync();
}
svcDisplayButton.onclick=async()=>{
 if(!svcDisplayActive()||svcDisplayBusy)return;
 svcDisplayBusy=true;
 try{
  if(svcDisplayMode){await svcDisplayLeave();return;}
  svcDisplayMode=true;svcDisplayPaint();
  const request=svcFullRequest();
  if(request&&!svcFullElement()){
   try{await request.call(svcDisplayRoot);svcNativeFull=svcFullElement()===svcDisplayRoot;}
   catch(e){console.debug('Using expanded Service layout without browser fullscreen',e);}
  }
  if(!svcDisplayActive())await svcDisplayLeave();
  svcWakeAttempted=false;svcWakeSync();
 }finally{svcDisplayBusy=false;svcDisplayPaint();}
};
function svcFullChanged(){
 if(svcFullElement()===svcDisplayRoot&&svcDisplayMode)svcNativeFull=true;
 else if(svcNativeFull){svcNativeFull=false;svcDisplayMode=false;}
 svcDisplayPaint();
}
document.addEventListener('fullscreenchange',svcFullChanged);
document.addEventListener('webkitfullscreenchange',svcFullChanged);
document.addEventListener('visibilitychange',()=>{svcWakeAttempted=false;svcDisplaySync();});
matchMedia('(min-width:768px)').addEventListener('change',svcDisplaySync);
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&svcDisplayMode&&!svcNativeFull&&!document.querySelector('dialog[open]'))void svcDisplayLeave();});
window.addEventListener('pagehide',()=>{const lock=svcWakeLock;svcWakeGeneration++;svcWakeLock=null;svcWakeAttempted=false;if(lock)Promise.resolve(lock.release()).catch(()=>{});});
window.addEventListener('pageshow',svcDisplaySync);

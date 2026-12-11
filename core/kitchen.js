/* PROT-11 Rev.0.4. Beta-only, isolated kitchen view and preferences. */
(function(){
'use strict';if(!qpBeta)return;
const e=(tag,t,c)=>{const n=document.createElement(tag);if(t!=null)n.textContent=t;if(c)n.className=c;return n;};
const b=(t,f,c)=>{const n=e('button',t,c);n.type='button';n.onclick=f;return n;};
const sizes={12:160,16:195,18:210,22:245,26:290};
const themes={white:['#fff','#F3EFE9','#402817','#795E49','#D8C8BA','#966039','#fff'],night:['#000','#1C1C1C','#fff','#ccc','#454545','#C49A73','#000'],lightbrown:['#966039','#80502E','#fff','#FFF1E2','#D7A77F','#F5D5A9','#402817'],brown:['#402817','#5A3D29','#fff','#E9D9CA','#92745E','#E5A363','#402817']};
const style=e('style');style.textContent=`
#qpKitchen{box-sizing:border-box;position:fixed;inset:0;width:100%;height:100%;max-width:none;max-height:none;margin:0;padding:0;border:0;background:var(--kbg);color:var(--kfg);font:var(--kfs,12px)/1.4 system-ui,sans-serif;overflow:hidden}
#qpKitchen[open]{display:flex;flex-direction:column}
#qpKitchen *{box-sizing:border-box;min-width:0}
#qpKitchen button,#qpKitchen select{font:inherit;background:var(--kcard);color:var(--kfg);border:1px solid var(--kline);border-radius:8px;min-height:44px;padding:8px;cursor:pointer}
#qpKitchen button:disabled{opacity:.55;cursor:default}
#qpKitchen button:focus-visible,#qpKitchen select:focus-visible,#qpKitchen [tabindex]:focus-visible{outline:2px solid var(--kaccent);outline-offset:-2px}
#qpKitchen h2,#qpKitchen h3,#qpKitchen p{margin:0}
#qpKitchen .qpKHead{display:flex;align-items:center;justify-content:space-between;gap:8px;flex-wrap:wrap;padding:10px 12px;border-bottom:1px solid var(--kline);flex-shrink:0}
#qpKitchen .qpKHead h2{font-size:18px}
#qpKitchen .qpKTools{display:flex;flex-wrap:wrap;gap:6px}
#qpKitchen .qpKIndicators{display:flex;align-items:center;gap:12px;padding:8px 12px;overflow-x:auto;white-space:nowrap;flex-shrink:0}
#qpKitchen .qpKIndicators strong{margin-left:4px}
#qpKitchen .qpKStatus{color:var(--ksub);padding:0 12px 6px}
#qpKitchen .qpKGrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,var(--kmin,160px)),1fr));align-content:start;align-items:start;gap:9px;padding:0 12px 12px;min-height:240px;flex:1;overflow:auto}
#qpKitchen .qpKTicket{background:var(--kcard);border:1px solid var(--kline);border-radius:9px;padding:9px;overflow-wrap:anywhere;cursor:pointer}
#qpKitchen .qpKTicket.alert{border:2px solid var(--kaccent);padding:8px}
#qpKitchen .qpKTitle{display:flex;align-items:center;justify-content:space-between;gap:5px;margin-bottom:8px}
#qpKitchen .qpKTitle h3{font-size:var(--kfs);font-weight:800}
#qpKitchen .qpKTimer{font-weight:700;color:var(--kaccent);white-space:nowrap}
#qpKitchen .qpKItem{padding:5px 3px;border-top:1px solid var(--kline);white-space:pre-wrap}
#qpKitchen .qpKItem.changed{background:#FCEAC0;color:#402817;border-color:#D7A77F;border-radius:4px}
#qpKitchen .qpKItem.removed{background:#F4CECD;color:#742424;border-color:#c88989;border-radius:4px}
#qpKitchen .qpKItem small{display:block;font-size:inherit;line-height:1.35}
#qpKitchen .qpKTag{display:block;font-size:inherit;font-weight:800}
#qpKitchen .qpKActions{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:5px;margin-top:8px}
#qpKitchen .qpKActions button{min-height:48px}
#qpKitchen .qpKAccent{background:var(--kaccent);color:var(--kink);border-color:var(--kaccent);font-weight:700}
#qpKitchen .qpKOverlay{position:absolute;inset:0;background:#0008;display:grid;place-items:center;padding:12px;z-index:5}
#qpKitchen .qpKPanel{background:var(--kbg);border:1px solid var(--kline);border-radius:12px;padding:14px;width:min(520px,100%);max-height:100%;overflow:auto}
#qpKitchen .qpKPanel h3{font-size:16px;margin-bottom:10px}
#qpKitchen .qpKPanel label{display:flex;align-items:center;justify-content:space-between;gap:8px;margin:8px 0}
#qpKitchen .qpKNotice{position:absolute;bottom:12px;left:12px;right:12px;padding:9px;background:var(--kcard);border:1px solid var(--kline);border-radius:9px;display:flex;align-items:center;justify-content:space-between;gap:8px;z-index:8}
#qpKitchen .qpKEmpty{color:var(--ksub);padding:20px;grid-column:1/-1;text-align:center}
#qpKitchen.focusmode .qpKHead .qpKTools button:not(.qpKExitFocus),#qpKitchen.focusmode .qpKHead h2{display:none}
#qpKitchen.focusmode .qpKHead{justify-content:flex-end;padding:4px 12px}
`;document.head.append(style);
const dlg=e('dialog');dlg.id='qpKitchen';dlg.setAttribute('aria-label','Modo Cozinha');document.body.append(dlg);
let state=null,interval=0,clock=0,noticeTimer=0,wake=null,audio=null;
const actor=()=>user?.id&&device?.id&&window.qpActiveProfile?.()?.id?{owner:user.id,device:device.id,profile:window.qpActiveProfile().id}:null;
const valid=s=>state===s&&actor()?.owner===s.owner&&actor()?.device===s.device;
const current=s=>valid(s)&&actor()?.profile===s.profile;
function prefs(s){try{const p=JSON.parse(localStorage.getItem('qp-kitchen:'+s.owner+':'+s.device)||'{}');return {theme:themes[p.theme]?p.theme:'brown',size:sizes[p.size]?Number(p.size):12,sound:p.sound!==false};}catch{return {theme:'brown',size:12,sound:true};}}
function save(s){try{localStorage.setItem('qp-kitchen:'+s.owner+':'+s.device,JSON.stringify(s.prefs));}catch{}apply(s);}
function apply(s){const values=themes[s.prefs.theme];['bg','card','fg','sub','line','accent','ink'].forEach((k,i)=>dlg.style.setProperty('--k'+k,values[i]));dlg.style.setProperty('--kfs',s.prefs.size+'px');dlg.style.setProperty('--kmin',sizes[s.prefs.size]+'px');}
function armAudio(){try{audio=audio||new (window.AudioContext||window.webkitAudioContext)();void audio.resume().catch(()=>{});}catch{}}
function beep(s){if(!s.prefs.sound||!audio||audio.state!=='running')return;try{const o=audio.createOscillator(),g=audio.createGain();o.frequency.value=740;g.gain.setValueAtTime(.08,audio.currentTime);g.gain.exponentialRampToValueAtTime(.001,audio.currentTime+.24);o.connect(g);g.connect(audio.destination);o.start();o.stop(audio.currentTime+.25);}catch{}}
async function awake(s){if(!valid(s)||document.hidden)return;try{window.QPetiscosNative?.kitchenKeepAwake?.(true);if(!wake&&navigator.wakeLock){const w=await navigator.wakeLock.request('screen');if(!valid(s)||document.hidden){void w.release();return;}wake=w;w.addEventListener('release',()=>{if(wake===w)wake=null;});}}catch{}}
function releaseWake(){try{window.QPetiscosNative?.kitchenKeepAwake?.(false);if(wake)void wake.release().catch(()=>{});}catch{}wake=null;}
function close(){const s=state;state=null;clearInterval(interval);clearInterval(clock);clearTimeout(noticeTimer);releaseWake();if(document.fullscreenElement===document.documentElement)void document.exitFullscreen().catch(()=>{});if(dlg.open)dlg.close();dlg.classList.remove('focusmode');if(s)dlg.replaceChildren();}
dlg.addEventListener('cancel',ev=>{ev.preventDefault();if(state?.overlay){state.overlay=null;render(state);}else close();});
dlg.addEventListener('close',()=>{if(!dlg.open&&state)close();});
document.addEventListener('visibilitychange',()=>{if(!state)return;if(document.hidden)releaseWake();else{void awake(state);void load(state);}});
window.addEventListener('online',()=>{if(state)void load(state);});window.addEventListener('offline',()=>{if(state){state.error='Sem ligação. Última informação recebida; ações indisponíveis.';render(state);}});
window.addEventListener('pagehide',close);
document.addEventListener('fullscreenchange',()=>{if(state&&!document.fullscreenElement&&state.focus){state.focus=false;dlg.classList.remove('focusmode');render(state);}});
function minute(o){return Math.max(0,Math.floor((Date.now()-Date.parse(o.arrived_at))/60000))||0;}
function hidden(o){return Number(o.hidden_revision)===Number(o.revision);}
function unread(o){return Number(o.seen_revision)<Number(o.revision);}
function key(l){return JSON.stringify([l.id,l.notes||'']);}
function aggregate(lines){const m=new Map();for(const l of lines||[]){const k=key(l);const prev=m.get(k);m.set(k,{...l,quantity:Number(l.quantity)+(prev?.quantity||0)});}return m;}
function changes(o){const old=aggregate(o.previous_lines),now=aggregate(o.lines),peak=new Map(old);for(const snapshot of o.unseen_snapshots||[])for(const [k,l] of aggregate(snapshot)){if(!peak.has(k)||peak.get(k).quantity<l.quantity)peak.set(k,l);}return {current:[...now].map(([k,l])=>({...l,mark:unread(o)?!old.has(k)?'NOVO':old.get(k).quantity!==l.quantity?'ALTERADO':'':''})),removed:unread(o)?[...peak].filter(([k,l])=>!now.has(k)||now.get(k).quantity<l.quantity).map(([k,l])=>({...l,quantity:l.quantity-(now.get(k)?.quantity||0),mark:'RETIRADO'})):[]};}
function item(l){const n=e('div',null,'qpKItem'+(l.mark==='RETIRADO'?' removed':l.mark?' changed':''));if(l.mark)n.append(e('span',l.mark,'qpKTag'));const variant=l.variant==='Meia dose'?'1/2 ':'';n.append(e('strong',l.quantity+' × '+variant+l.name+(!['','Meia dose','Inteira','1 dose',null,undefined].includes(l.variant)?' · '+l.variant:'')));if(l.notes)n.append(e('small',l.notes));return n;}
function notice(s,t,undo){s.notice={t,undo};clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>{if(valid(s)){s.notice=null;render(s);}},5000);render(s);}
async function action(s,o,act){if(!current(s)||s.busy||s.error||qpReadOnly()||!navigator.onLine)return;s.busy=true;render(s);try{const r=await db.rpc('qp_kitchen_action',{p_device:s.device,p_profile:s.profile,p_order:o.id,p_revision:o.revision,p_action:act});if(r.error||r.data!==true)throw r.error||Error('action');if(!valid(s))return;await load(s);if(!valid(s))return;notice(s,act==='seen'?'Notificação reconhecida':act==='hide'?'Comanda ocultada':'Comanda recuperada',act==='hide'?()=>void action(s,o,'recover'):null);}catch{if(valid(s)){await load(s);notice(s,'A comanda mudou ou a ligação falhou. Confirma o estado atual.');}}finally{s.busy=false;if(valid(s))render(s);}}
async function load(s){if(!valid(s)||s.loading)return;s.loading=true;try{const a=actor();if(!a||a.profile!==s.profile){close();return;}if(!navigator.onLine)throw Error('offline');const r=await db.rpc('qp_kitchen_read',{p_device:s.device,p_profile:s.profile});if(r.error||!Array.isArray(r.data))throw r.error||Error('response');if(!valid(s))return;const next=r.data;const changed=s.loaded&&next.some(o=>unread(o)&&(!s.known.has(o.id)||s.known.get(o.id)<Number(o.revision)));const redraw=!s.loaded||!!s.error||JSON.stringify(s.rows)!==JSON.stringify(next);s.known=new Map(next.map(o=>[o.id,Number(o.revision)]));s.rows=next;s.loaded=true;s.error='';if(changed)beep(s);if(redraw)render(s);}catch{if(valid(s)){s.error='Ligação indisponível. A recuperar automaticamente…';render(s);}}finally{s.loading=false;}}
function ticket(s,o,expanded=false){const n=e('article',null,'qpKTicket'+(unread(o)?' alert':''));if(!expanded){n.tabIndex=0;n.setAttribute('aria-label','Consultar Mesa '+o.table_number);n.onclick=()=>{s.overlay={kind:'ticket',id:o.id};render(s);};n.onkeydown=ev=>{if(ev.target===n&&(ev.key==='Enter'||ev.key===' ')){ev.preventDefault();n.click();}};}
const title=e('div',null,'qpKTitle');title.append(e('h3','MESA '+o.table_number),e('span',minute(o)+' min','qpKTimer'));title.lastChild.dataset.arrived=o.arrived_at;n.append(title);const diff=changes(o);for(const l of diff.current)n.append(item(l));for(const l of diff.removed)n.append(item(l));if(o.notes)n.append(e('p','Obs.: '+o.notes,'qpKItem'+(unread(o)&&o.notes!==(o.previous_notes||'')?' changed':'')));else if(unread(o)&&o.previous_notes)n.append(e('p','RETIRADO · Obs.: '+o.previous_notes,'qpKItem removed'));
const actions=e('div',null,'qpKActions');const add=(text,act,cls)=>{const button=b(text,ev=>{ev.stopPropagation();void action(s,o,act);},cls);button.disabled=s.busy||!!s.error||qpReadOnly()||!navigator.onLine;actions.append(button);};
if(unread(o)&&!hidden(o))add('Visto','seen','qpKAccent');add(hidden(o)?'Recuperar':'Ocultar',hidden(o)?'recover':'hide');n.append(actions);return n;}
async function focus(s){if(!valid(s))return;if(s.focus){s.focus=false;dlg.classList.remove('focusmode');if(document.fullscreenElement===document.documentElement)try{await document.exitFullscreen();}catch{}render(s);return;}s.focus=true;dlg.classList.add('focusmode');try{if(document.documentElement.requestFullscreen)await document.documentElement.requestFullscreen();}catch{}if(valid(s))render(s);}
function render(s){if(!valid(s)||!dlg.open)return;const scroll=dlg.querySelector('.qpKGrid')?.scrollTop||0;dlg.replaceChildren();apply(s);const h=e('header',null,'qpKHead'),tools=e('div',null,'qpKTools');h.append(e('h2','QPetiscos | Cozinha'));tools.append(b(s.prefs.sound?'Som: ligado':'Som: desligado',()=>{armAudio();s.prefs.sound=!s.prefs.sound;save(s);if(s.prefs.sound)beep(s);render(s);}),b(s.focus?'Sair do ecrã inteiro':'Ecrã inteiro',()=>void focus(s),'qpKExitFocus'),b('Definições',()=>{s.overlay={kind:'settings'};render(s);}),b('Fechar',close));h.append(tools);dlg.append(h);
const shown=s.rows.filter(o=>!hidden(o)),concealed=s.rows.filter(hidden),counts=e('div',null,'qpKIndicators');for(const [label,val] of [['Pedidos ativos',shown.length],['Atualizados',shown.filter(unread).length],['Artigos',shown.reduce((a,o)=>a+(o.lines||[]).reduce((n,l)=>n+Number(l.quantity),0),0)]]){const n=e('span',label);n.append(e('strong',String(val)));counts.append(n);}counts.append(b('Recuperar ocultos ('+concealed.length+')',()=>{s.showHidden=!s.showHidden;render(s);}));dlg.append(counts);if(s.error||!s.loaded)dlg.append(e('p',s.error||'A consultar comandas…','qpKStatus'));
const grid=e('div',null,'qpKGrid');const rows=(s.showHidden?concealed:shown).slice().sort((a,b)=>Date.parse(a.arrived_at)-Date.parse(b.arrived_at)||String(a.id).localeCompare(String(b.id)));if(!rows.length&&s.loaded)grid.append(e('p',s.showHidden?'Sem comandas ocultas.':'Sem pedidos ativos.','qpKEmpty'));for(const o of rows)grid.append(ticket(s,o));dlg.append(grid);grid.scrollTop=scroll;
if(s.overlay){for(const node of dlg.children)node.inert=true;const shade=e('div',null,'qpKOverlay'),panel=e('section',null,'qpKPanel');panel.setAttribute('role','dialog');panel.setAttribute('aria-label',s.overlay.kind==='settings'?'Definições da cozinha':'Comanda');const dismiss=b('Fechar',()=>{s.overlay=null;render(s);});if(s.overlay.kind==='settings'){panel.append(e('h3','Definições'));for(const [label,opts,val,fn] of [['Tema',[['white','Diurno'],['night','Noturno'],['lightbrown','Castanho claro'],['brown','Castanho escuro']],s.prefs.theme,v=>s.prefs.theme=v],['Tamanho do texto',Object.keys(sizes).map(v=>[v,v]),String(s.prefs.size),v=>s.prefs.size=Number(v)]]){const row=e('label',label),select=e('select');select.setAttribute('aria-label',label);for(const [v,t] of opts){const o=e('option',t);o.value=v;select.append(o);}select.value=val;select.onchange=()=>{fn(select.value);save(s);render(s);};row.append(select);panel.append(row);}panel.append(e('p','Preferências independentes por dispositivo.'),e('p',window.QPetiscosNative||navigator.wakeLock?'Ecrã ligado enquanto o modo está ativo, sujeito ao sistema.':'O navegador não disponibiliza controlo de ecrã ligado.'));}
else{const o=s.rows.find(x=>x.id===s.overlay.id);if(o)panel.append(ticket(s,o,true),e('p','Impressão física disponível na fase seguinte de impressão.'));else panel.append(e('p','Pedido já encerrado.'));}panel.append(dismiss);shade.append(panel);dlg.append(shade);}
if(s.notice){const n=e('div',s.notice.t,'qpKNotice');n.setAttribute('role','status');if(s.notice.undo)n.append(b('Anular',s.notice.undo));dlg.append(n);}
}
window.qpOpenKitchen=()=>{const a=actor();if(!a){feedback('Aguarda pela ligação à agenda.','warning');return;}if(state||document.querySelector('#qpOrderEditor[open],#qpOrderDirectory[open]'))return;const s={...a,prefs:null,rows:[],known:new Map(),loaded:false,loading:false,busy:false,error:'',showHidden:false,focus:false,overlay:null,notice:null};s.prefs=prefs(s);state=s;armAudio();apply(s);dlg.showModal();render(s);void awake(s);void load(s);interval=setInterval(()=>{if(!current(s)){close();return;}if(!document.hidden){void load(s);void awake(s);}},3000);clock=setInterval(()=>{if(valid(s))for(const n of dlg.querySelectorAll('[data-arrived]'))n.textContent=minute({arrived_at:n.dataset.arrived})+' min';},15000);};
const prev=window.qpBack;window.qpBack=()=>{if(state){if(state.overlay){state.overlay=null;render(state);}else close();return true;}return prev?.();};
const entry=document.getElementById('moreKitchen');if(entry){entry.hidden=false;entry.onclick=window.qpOpenKitchen;}
})();

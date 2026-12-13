/* PROT-11 Rev.0.5. Beta-only, isolated kitchen view and preferences. */
(function(){
'use strict';if(!qpBeta)return;
const e=(tag,t,c)=>{const n=document.createElement(tag);if(t!=null)n.textContent=t;if(c)n.className=c;return n;};
const b=(t,f,c)=>{const n=e('button',t,c);n.type='button';n.onclick=f;return n;};
const sizes={12:210,16:245,18:275,22:315,26:350};
const themes={white:['#fff','#F3EFE9','#402817','#795E49','#D8C8BA','#966039','#fff'],night:['#000','#1C1C1C','#fff','#ccc','#454545','#C49A73','#000'],lightbrown:['#966039','#80502E','#fff','#FFF1E2','#D7A77F','#F5D5A9','#402817'],brown:['#402817','#5A3D29','#fff','#E9D9CA','#92745E','#E5A363','#402817']};
// Independent kitchen theme: Shadow DOM isolates desktop dialog selectors.
const shellCSS=e('style');shellCSS.textContent=`
#qpKitchen{box-sizing:border-box;position:fixed;inset:0;width:100%;height:100%;max-width:none;max-height:none;margin:0;padding:0;border:0;border-radius:0;background:var(--kbg);color:var(--kfg);overflow:hidden;box-shadow:none}
#qpKitchen[open]{display:flex;flex-direction:column;overflow:hidden}
#qpKitchen::backdrop{background:#0007}
`;document.head.append(shellCSS);
const dlg=e('dialog');dlg.id='qpKitchen';dlg.setAttribute('aria-label','Modo Cozinha');
const host=e('div');host.id='qpKitchenSurface';host.style.cssText='display:flex;flex:1;min-height:0;min-width:0;width:100%';
const shadow=host.attachShadow({mode:'open'}),style=e('style'),surface=e('div',null,'qpKRoot');
style.textContent=`
:host{display:flex;flex:1;min-height:0;min-width:0}
*{box-sizing:border-box;min-width:0}
.qpKRoot{position:relative;display:flex;flex-direction:column;flex:1 1 0;min-height:0;width:100%;background:var(--kbg);color:var(--kfg);font:13px/1.4 system-ui,sans-serif;overflow:hidden;--ksoft:#704E35}
button,select{font:inherit;background:var(--kcard);color:var(--kfg);border:1px solid var(--kline);border-radius:8px;min-height:36px;padding:9px 11px;cursor:pointer;margin:0}
button:disabled{opacity:.55;cursor:default}
button:focus-visible,select:focus-visible,[tabindex]:focus-visible{outline:2px solid var(--kaccent);outline-offset:-2px}
h2,h3,p{margin:0;color:inherit}
svg{width:17px;height:17px;flex-shrink:0;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round}
.qpKHead{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap;padding:16px;border-bottom:1px solid var(--kline);flex-shrink:0}
.qpKBrand{display:flex;align-items:center;gap:10px}
.qpKBrandIcon{width:37px;height:37px;display:grid;place-items:center;background:var(--kaccent);color:var(--kink);border-radius:10px}
.qpKBrand h2{font-size:19px;color:var(--kfg)}
.qpKBrand small{font-size:11px;color:var(--ksub);display:block}
.qpKTools{display:flex;flex-wrap:wrap;gap:6px;align-items:center}
.qpKTools button{display:flex;align-items:center;gap:6px;font-size:11px}
.qpKIndicators{display:flex;align-items:center;gap:8px;padding:12px 16px;overflow-x:auto;white-space:nowrap;flex-shrink:0;border-bottom:1px solid var(--kline)}
.qpKMetric{display:flex;align-items:center;gap:9px;border:1px solid var(--kline);background:var(--kcard);padding:8px 11px;border-radius:8px;white-space:nowrap;min-width:110px;flex-shrink:0}
.qpKMetric strong{font-size:21px;line-height:1;font-variant-numeric:tabular-nums;color:var(--kfg)}
.qpKMetric span{font-size:11px;color:var(--ksub)}
.qpKMetric.alert strong{color:var(--kaccent)}
.qpKIndicators>button{margin-left:auto;white-space:nowrap;display:flex;align-items:center;gap:6px;flex-shrink:0;font-size:11px}
.qpKStatus,.qpKLive{color:var(--ksub);padding:6px 16px 12px;font-size:11px;flex-shrink:0}
.qpKLive{display:flex;align-items:center;gap:6px}.qpKLiveDot{width:7px;height:7px;border-radius:50%;background:#65C78B}
.qpKGrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,var(--kmin,210px)),1fr));grid-auto-rows:max-content;align-content:start;align-items:start;justify-items:stretch;gap:10px;padding:14px;min-height:0;width:100%;flex:1 1 0;overflow-y:auto;overflow-x:hidden}
.qpKTicket{background:var(--kcard);color:var(--kfg);border:1px solid var(--kline);border-radius:10px;overflow:hidden;font-size:var(--kfs);width:100%;max-width:100%;min-height:max-content;overflow-wrap:anywhere;cursor:pointer}
.qpKTicket.alert{border:2px solid var(--kaccent)}
.qpKTitle{display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:6px;padding:12px 10px;border-bottom:1px solid var(--kline);background:var(--ksoft)}
.qpKTitle h3{font-size:var(--kfs);font-weight:800;color:var(--kfg);overflow-wrap:anywhere}
.qpKTimer{display:flex;align-items:center;gap:4px;font-weight:700;color:var(--kfg);white-space:nowrap;font-variant-numeric:tabular-nums}
.qpKTimer svg{width:13px;height:13px}
.qpKState{display:flex;align-items:center;gap:5px;padding:7px 10px;color:var(--ksub);font-size:10px;font-weight:650}
.qpKState.alert{color:var(--kaccent)}.qpKDot{width:7px;height:7px;border-radius:50%;background:currentColor;flex:none}
.qpKLines{padding:0 9px 9px;display:flex;flex-direction:column;gap:5px}
.qpKItem{display:flex;gap:8px;padding:8px 6px;border-radius:5px;border-bottom:1px solid var(--kline);color:var(--kfg)}
.qpKItem:last-child{border-bottom:0}
.qpKItem.changed{background:#FFE6AD;color:#65450B;border:0}
.qpKItem.removed{background:#FFD7D5;color:#862C2C;border:0}
.qpKQty{font-weight:800;min-width:20px;white-space:nowrap}
.qpKItemText{flex:1;overflow-wrap:anywhere}
.qpKItemText b{display:block;font-weight:650;color:inherit}
.qpKItem small{display:block;font-size:var(--kfs);line-height:1.35;color:inherit;white-space:pre-wrap;margin-top:3px}
.qpKTag{display:block;font-size:9px;font-weight:800;letter-spacing:.5px;margin-bottom:3px;color:inherit}
.qpKGeneral{background:var(--ksoft);color:var(--kfg);padding:7px;border-radius:5px;white-space:pre-wrap}
.qpKGeneral.changed{background:#FFE6AD;color:#65450B}.qpKGeneral.removed{background:#FFD7D5;color:#862C2C}
.qpKActions{border-top:1px solid var(--kline);display:flex;gap:6px;padding:9px}
.qpKActions button{flex:1;display:flex;align-items:center;justify-content:center;gap:5px;font-size:11px;min-height:37px;padding:8px 4px}
.qpKAccent{background:var(--kaccent);color:var(--kink);border-color:var(--kaccent);font-weight:700}
.qpKOverlay{position:absolute;inset:0;background:#0008;display:grid;place-items:center;padding:15px;z-index:5}
.qpKPanel{background:var(--kbg);color:var(--kfg);border:1px solid var(--kline);border-radius:12px;padding:16px;width:min(440px,100%);max-height:90%;overflow:auto}
.qpKPanel>h3{font-size:17px;margin-bottom:14px}
.qpKPanel label{display:flex;align-items:center;justify-content:space-between;gap:8px;margin:12px 0}
.qpKPanel>button:last-child{margin-top:12px;width:100%}
.qpKNotice{position:absolute;bottom:15px;left:15px;right:15px;padding:10px 12px;background:var(--kcard);color:var(--kfg);border:1px solid var(--kline);border-radius:9px;display:flex;align-items:center;justify-content:space-between;gap:8px;z-index:8;font-weight:650}
.qpKEmpty{color:var(--ksub);padding:35px;grid-column:1/-1;text-align:center}
.focusmode .qpKBrand,.focusmode .qpKTools button:not(.qpKExitFocus){display:none}
.focusmode .qpKHead{justify-content:flex-end;padding:6px 12px}
@media(max-width:500px){
.qpKHead{padding:12px}.qpKTools{width:100%;gap:5px}.qpKTools button{padding:8px;min-height:44px}
.qpKGrid{grid-template-columns:repeat(auto-fill,minmax(min(100%,max(155px,calc(var(--kmin) - 40px))),1fr));padding:9px;gap:7px}
.qpKIndicators{padding:8px}.qpKMetric{min-width:98px;padding:8px}.qpKActions button{min-height:44px}
}
`;shadow.append(style,surface);dlg.append(host);document.body.append(dlg);
function glyph(name){const paths=window.QP_ICON_PATHS||{};const n=document.createElementNS('http://www.w3.org/2000/svg','svg');n.setAttribute('viewBox','0 0 24 24');n.setAttribute('aria-hidden','true');n.setAttribute('focusable','false');n.dataset.qpIcon=name;n.innerHTML=paths[name]||paths.info||'';return n;}
function ib(t,name,fn,cls){const node=b(t,fn,cls);node.prepend(glyph(name));return node;}
let state=null,interval=0,clock=0,noticeTimer=0,wake=null,audio=null;
const actor=()=>user?.id&&device?.id&&window.qpActiveProfile?.()?.id?{owner:user.id,device:device.id,profile:window.qpActiveProfile().id}:null;
const valid=s=>state===s&&actor()?.owner===s.owner&&actor()?.device===s.device;
const current=s=>valid(s)&&actor()?.profile===s.profile;
function prefs(s){try{const p=JSON.parse(localStorage.getItem('qp-kitchen:'+s.owner+':'+s.device)||'{}');return {theme:themes[p.theme]?p.theme:'brown',size:sizes[p.size]?Number(p.size):12,sound:p.sound!==false};}catch{return {theme:'brown',size:12,sound:true};}}
function save(s){try{localStorage.setItem('qp-kitchen:'+s.owner+':'+s.device,JSON.stringify(s.prefs));}catch{}apply(s);}
function apply(s){const values=themes[s.prefs.theme];surface.style.setProperty('--ksoft',({white:'#E9DED2',night:'#333333',lightbrown:'#704629',brown:'#704E35'})[s.prefs.theme]);['bg','card','fg','sub','line','accent','ink'].forEach((k,i)=>dlg.style.setProperty('--k'+k,values[i]));dlg.style.setProperty('--kfs',s.prefs.size+'px');dlg.style.setProperty('--kmin',sizes[s.prefs.size]+'px');}
function armAudio(){try{audio=audio||new (window.AudioContext||window.webkitAudioContext)();void audio.resume().catch(()=>{});}catch{}}
function beep(s){if(!s.prefs.sound||!audio||audio.state!=='running')return;try{const o=audio.createOscillator(),g=audio.createGain();o.frequency.value=740;g.gain.setValueAtTime(.08,audio.currentTime);g.gain.exponentialRampToValueAtTime(.001,audio.currentTime+.24);o.connect(g);g.connect(audio.destination);o.start();o.stop(audio.currentTime+.25);}catch{}}
async function awake(s){if(!valid(s)||document.hidden)return;try{window.QPetiscosNative?.kitchenKeepAwake?.(true);if(!wake&&navigator.wakeLock){const w=await navigator.wakeLock.request('screen');if(!valid(s)||document.hidden){void w.release();return;}wake=w;w.addEventListener('release',()=>{if(wake===w)wake=null;});}}catch{}}
function releaseWake(){try{window.QPetiscosNative?.kitchenKeepAwake?.(false);if(wake)void wake.release().catch(()=>{});}catch{}wake=null;}
function close(){const s=state;state=null;clearInterval(interval);clearInterval(clock);clearTimeout(noticeTimer);releaseWake();if(document.fullscreenElement===document.documentElement)void document.exitFullscreen().catch(()=>{});if(dlg.open)dlg.close();surface.classList.remove('focusmode');if(s)surface.replaceChildren();}
dlg.addEventListener('cancel',ev=>{ev.preventDefault();if(state?.overlay){state.overlay=null;render(state);}else close();});
dlg.addEventListener('close',()=>{if(!dlg.open&&state)close();});
document.addEventListener('visibilitychange',()=>{if(!state)return;if(document.hidden)releaseWake();else{void awake(state);void load(state);}});
window.addEventListener('online',()=>{if(state)void load(state);});window.addEventListener('offline',()=>{if(state){state.error='Sem ligação. Última informação recebida; ações indisponíveis.';render(state);}});
window.addEventListener('pagehide',close);
document.addEventListener('fullscreenchange',()=>{if(state&&!document.fullscreenElement&&state.focus){state.focus=false;surface.classList.remove('focusmode');render(state);}});
function minute(o){return Math.max(0,Math.floor((Date.now()-Date.parse(o.arrived_at))/60000))||0;}
function hidden(o){return Number(o.hidden_revision)===Number(o.revision);}
function unread(o){return Number(o.seen_revision)<Number(o.revision);}
function key(l){return JSON.stringify([l.id,l.notes||'']);}
function aggregate(lines){const m=new Map();for(const l of lines||[]){const k=key(l);const prev=m.get(k);m.set(k,{...l,quantity:Number(l.quantity)+(prev?.quantity||0)});}return m;}
function changes(o){const old=aggregate(o.previous_lines),now=aggregate(o.lines),peak=new Map(old);for(const snapshot of o.unseen_snapshots||[])for(const [k,l] of aggregate(snapshot)){if(!peak.has(k)||peak.get(k).quantity<l.quantity)peak.set(k,l);}return {current:[...now].map(([k,l])=>({...l,mark:unread(o)?!old.has(k)?'NOVO':old.get(k).quantity!==l.quantity?'ALTERADO':'':''})),removed:unread(o)?[...peak].filter(([k,l])=>!now.has(k)||now.get(k).quantity<l.quantity).map(([k,l])=>({...l,quantity:l.quantity-(now.get(k)?.quantity||0),mark:'RETIRADO'})):[]};}
function item(l){const n=e('div',null,'qpKItem'+(l.mark==='RETIRADO'?' removed':l.mark?' changed':'')),body=e('div',null,'qpKItemText');n.append(e('span',l.quantity+'×','qpKQty'),body);if(l.mark)body.append(e('span',l.mark,'qpKTag'));const variant=l.variant==='Meia dose'?'1/2 ':'';body.append(e('b',variant+l.name+(!['','Meia dose','Inteira','1 dose',null,undefined].includes(l.variant)?' · '+l.variant:'')));if(l.notes)body.append(e('small',l.notes));return n;}
function notice(s,t,undo){s.notice={t,undo};clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>{if(valid(s)){s.notice=null;render(s);}},5000);render(s);}
async function action(s,o,act){if(!current(s)||s.busy||s.error||qpReadOnly()||!navigator.onLine)return;s.busy=true;render(s);try{const r=await db.rpc('qp_kitchen_action',{p_device:s.device,p_profile:s.profile,p_order:o.id,p_revision:o.revision,p_action:act});if(r.error||r.data!==true)throw r.error||Error('action');if(!valid(s))return;await load(s);if(!valid(s))return;notice(s,act==='seen'?'Notificação reconhecida':act==='hide'?'Comanda ocultada':'Comanda recuperada',act==='hide'?()=>void action(s,o,'recover'):null);}catch{if(valid(s)){await load(s);notice(s,'A comanda mudou ou a ligação falhou. Confirma o estado atual.');}}finally{s.busy=false;if(valid(s))render(s);}}
async function load(s){if(!valid(s)||s.loading)return;s.loading=true;try{const a=actor();if(!a||a.profile!==s.profile){close();return;}if(!navigator.onLine)throw Error('offline');const r=await db.rpc('qp_kitchen_read',{p_device:s.device,p_profile:s.profile});if(r.error||!Array.isArray(r.data))throw r.error||Error('response');if(!valid(s))return;const next=r.data;const changed=s.loaded&&next.some(o=>unread(o)&&(!s.known.has(o.id)||s.known.get(o.id)<Number(o.revision)));const redraw=!s.loaded||!!s.error||JSON.stringify(s.rows)!==JSON.stringify(next);s.known=new Map(next.map(o=>[o.id,Number(o.revision)]));s.rows=next;s.loaded=true;s.error='';if(changed)beep(s);if(redraw)render(s);}catch{if(valid(s)){s.error='Ligação indisponível. A recuperar automaticamente…';render(s);}}finally{s.loading=false;}}
function ticket(s,o,expanded=false){const n=e('article',null,'qpKTicket'+(unread(o)?' alert':''));if(!expanded){n.tabIndex=0;n.setAttribute('aria-label','Consultar Mesa '+o.table_number);n.onclick=()=>{s.overlay={kind:'ticket',id:o.id};render(s);};n.onkeydown=ev=>{if(ev.target===n&&(ev.key==='Enter'||ev.key===' ')){ev.preventDefault();n.click();}};}
const title=e('div',null,'qpKTitle'),timer=e('span',null,'qpKTimer');timer.dataset.arrived=o.arrived_at;timer.append(glyph('clock'),e('span',minute(o)+' min','qpKTimeText'));title.append(e('h3','MESA '+o.table_number),timer);n.append(title);
const status=e('div',null,'qpKState'+(unread(o)?' alert':''));status.append(e('span',null,'qpKDot'),e('span',unread(o)?Number(o.revision)===1?'Novo pedido':'Pedido atualizado':'Visto'));n.append(status);
const lines=e('div',null,'qpKLines'),diff=changes(o);for(const move of o.table_changes||[]){lines.append(e('p',move.action==='reopen'?'Pedido reaberto · Mesa '+move.to:move.action==='join'?'Pedidos unificados · Mesa '+move.to:move.action==='split'?'Mesa separada · Pedido na Mesa '+move.to:'Mudança de mesa: '+move.from+' → '+move.to,'qpKGeneral changed'));}for(const l of diff.current)lines.append(item(l));for(const l of diff.removed)lines.append(item(l));if(o.notes)lines.append(e('p','Obs.: '+o.notes,'qpKGeneral'+(unread(o)&&o.notes!==(o.previous_notes||'')?' changed':'')));else if(unread(o)&&o.previous_notes)lines.append(e('p','RETIRADO · Obs.: '+o.previous_notes,'qpKGeneral removed'));n.append(lines);
const actions=e('div',null,'qpKActions');const add=(text,icon,act,cls)=>{const button=ib(text,icon,ev=>{ev.stopPropagation();void action(s,o,act);},cls);button.disabled=s.busy||!!s.error||qpReadOnly()||!navigator.onLine;actions.append(button);};
if(unread(o)&&!hidden(o))add('Visto','check','seen','qpKAccent');add(hidden(o)?'Recuperar':'Ocultar',hidden(o)?'refresh':'eyeOff',hidden(o)?'recover':'hide');n.append(actions);return n;}
async function focus(s){if(!valid(s))return;if(s.focus){s.focus=false;surface.classList.remove('focusmode');if(document.fullscreenElement===document.documentElement)try{await document.exitFullscreen();}catch{}render(s);return;}s.focus=true;surface.classList.add('focusmode');try{if(document.documentElement.requestFullscreen)await document.documentElement.requestFullscreen();}catch{}if(valid(s))render(s);}
function render(s){if(!valid(s)||!dlg.open)return;const scroll=surface.querySelector('.qpKGrid')?.scrollTop||0;surface.replaceChildren();apply(s);surface.classList.toggle('focusmode',s.focus);
const h=e('header',null,'qpKHead'),brand=e('div',null,'qpKBrand'),brandIcon=e('div',null,'qpKBrandIcon'),name=e('div'),tools=e('div',null,'qpKTools');brandIcon.append(glyph('reserve'));name.append(e('h2','QPetiscos | Cozinha'),e('small','Comandas digitais'));brand.append(brandIcon,name);h.append(brand);
tools.append(ib(s.prefs.sound?'Som ligado':'Som desligado',s.prefs.sound?'volume2':'volumeX',()=>{armAudio();s.prefs.sound=!s.prefs.sound;save(s);if(s.prefs.sound)beep(s);render(s);}),ib(s.focus?'Sair do ecrã inteiro':'Ecrã inteiro','maximize',()=>void focus(s),'qpKExitFocus'),ib('Definições','settings',()=>{s.overlay={kind:'settings'};render(s);}),ib('Fechar','close',close));h.append(tools);surface.append(h);
const shown=s.rows.filter(o=>!hidden(o)),concealed=s.rows.filter(hidden),counts=e('div',null,'qpKIndicators');for(const [label,val,alert] of [['Pedidos ativos',shown.length,false],['Por ver',shown.filter(unread).length,true],['Artigos',shown.reduce((a,o)=>a+(o.lines||[]).reduce((n,l)=>n+Number(l.quantity),0),0),false]]){const n=e('div',null,'qpKMetric'+(alert?' alert':''));n.append(e('strong',String(val)),e('span',label));counts.append(n);}counts.append(ib(s.showHidden?'Voltar aos ativos':'Recuperar ocultos ('+concealed.length+')','refresh',()=>{s.showHidden=!s.showHidden;render(s);}));surface.append(counts);if(s.error||!s.loaded)surface.append(e('p',s.error||'A consultar comandas…','qpKStatus'));
const grid=e('div',null,'qpKGrid');const rows=(s.showHidden?concealed:shown).slice().sort((a,b)=>Date.parse(a.arrived_at)-Date.parse(b.arrived_at)||String(a.id).localeCompare(String(b.id)));if(!rows.length&&s.loaded)grid.append(e('p',s.showHidden?'Sem comandas ocultas.':'Sem pedidos ativos.','qpKEmpty'));for(const o of rows)grid.append(ticket(s,o));surface.append(grid);grid.scrollTop=scroll;if(s.loaded&&!s.error){const live=e('div',null,'qpKLive');live.append(e('span',null,'qpKLiveDot'),e('span','Cozinha ativa · Sincronização a cada 3 s'));surface.append(live);}
if(s.overlay){for(const node of surface.children)node.inert=true;const shade=e('div',null,'qpKOverlay'),panel=e('section',null,'qpKPanel');panel.setAttribute('role','dialog');panel.setAttribute('aria-label',s.overlay.kind==='settings'?'Definições da cozinha':'Comanda');const dismiss=b('Fechar',()=>{s.overlay=null;render(s);});if(s.overlay.kind==='settings'){panel.append(e('h3','Definições'));for(const [label,opts,val,fn] of [['Tema',[['white','Diurno'],['night','Noturno'],['lightbrown','Castanho claro'],['brown','Castanho escuro']],s.prefs.theme,v=>s.prefs.theme=v],['Tamanho do texto',Object.keys(sizes).map(v=>[v,v]),String(s.prefs.size),v=>{s.prefs.size=Number(v);const grid=surface.querySelector('.qpKGrid');if(grid)grid.scrollTop=0;}]]){const row=e('label',label),select=e('select');select.setAttribute('aria-label',label);for(const [v,t] of opts){const o=e('option',t);o.value=v;select.append(o);}select.value=val;select.onchange=()=>{fn(select.value);save(s);render(s);};row.append(select);panel.append(row);}const soundRow=e('label','Som');soundRow.append(ib(s.prefs.sound?'Ligado':'Desligado',s.prefs.sound?'volume2':'volumeX',()=>{armAudio();s.prefs.sound=!s.prefs.sound;save(s);if(s.prefs.sound)beep(s);render(s);}));panel.append(soundRow);panel.append(e('p','Preferências independentes por dispositivo.'),e('p',window.QPetiscosNative||navigator.wakeLock?'Ecrã ligado enquanto o modo está ativo, sujeito ao sistema.':'O navegador não disponibiliza controlo de ecrã ligado.'));}
else{const o=s.rows.find(x=>x.id===s.overlay.id);if(o)panel.append(ticket(s,o,true),e('p','Impressão física disponível na fase seguinte de impressão.'));else panel.append(e('p','Pedido já encerrado.'));}panel.append(dismiss);shade.append(panel);surface.append(shade);}
if(s.notice){const n=e('div',s.notice.t,'qpKNotice');n.setAttribute('role','status');if(s.notice.undo)n.append(b('Anular',s.notice.undo));surface.append(n);}
}
window.qpOpenKitchen=()=>{const a=actor();if(!a){feedback('Aguarda pela ligação à agenda.','warning');return;}if(state||document.querySelector('#qpOrderEditor[open],#qpOrderDirectory[open]'))return;const s={...a,prefs:null,rows:[],known:new Map(),loaded:false,loading:false,busy:false,error:'',showHidden:false,focus:false,overlay:null,notice:null};s.prefs=prefs(s);state=s;armAudio();apply(s);dlg.showModal();render(s);void awake(s);void load(s);interval=setInterval(()=>{if(!current(s)){close();return;}if(!document.hidden){void load(s);void awake(s);}},3000);clock=setInterval(()=>{if(valid(s))for(const n of surface.querySelectorAll('[data-arrived]'))n.querySelector('.qpKTimeText').textContent=minute({arrived_at:n.dataset.arrived})+' min';},15000);};
const prev=window.qpBack;window.qpBack=()=>{if(state){if(state.overlay){state.overlay=null;render(state);}else close();return true;}return prev?.();};
const entry=document.getElementById('moreKitchen');if(entry){entry.hidden=false;entry.onclick=window.qpOpenKitchen;}
})();

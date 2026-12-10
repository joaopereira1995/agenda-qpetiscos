/* v0.13.0 TEST order editor. Uses existing authenticated WebView/Web session. */
(function(){
'use strict';
if(!qpBeta)return;
const core=window.QPOrderCore;
const money=c=>new Intl.NumberFormat('pt-PT',{style:'currency',currency:'EUR'}).format(c/100);
const el=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt!=null)n.textContent=txt;if(cls)n.className=cls;return n;};
const btn=(txt,fn,cls)=>{const b=el('button',txt,cls);b.type='button';b.onclick=fn;return b;};
const uuid=()=>crypto.randomUUID?crypto.randomUUID():Array.from(crypto.getRandomValues(new Uint8Array(16)),(v,i)=>{if(i===6)v=(v&15)|64;if(i===8)v=(v&63)|128;return ([4,6,8,10].includes(i)?'-':'')+v.toString(16).padStart(2,'0');}).join('');
const copy=x=>JSON.parse(JSON.stringify(x));
const css=el('style');css.textContent=`
#qpOrderEditor{box-sizing:border-box;position:fixed;inset:0;width:100%;height:100%;max-width:none;max-height:none;margin:0;padding:0;border:0;background:var(--bg,#fff);color:var(--fg,inherit)}
#qpOrderEditor[open]{display:flex;flex-direction:column}
#qpOrderEditor::backdrop{background:#0008}
#qpOrderEditor button{font:inherit;min-height:40px;padding:8px 12px;border:1px solid currentColor;border-radius:10px;background:transparent;color:inherit;cursor:pointer}
#qpOrderEditor button:disabled{opacity:.5;cursor:default}
#qpOrderEditor button[aria-pressed=true],#qpOrderEditor .qpOrderPrimary{background:var(--accent,#966039);color:var(--accenttext,#fff);border-color:transparent}
#qpOrderEditor .qpOrderHead,#qpOrderEditor .qpOrderFoot{display:flex;align-items:center;gap:8px;padding:12px;flex-shrink:0;border-bottom:1px solid #8885}
#qpOrderEditor .qpOrderFoot{border-top:1px solid #8885;border-bottom:0;justify-content:space-between}
#qpOrderEditor .qpOrderHead h2{flex:1;margin:0;font-size:1.15rem}
#qpOrderEditor .qpOrderCats{display:flex;gap:6px;overflow-x:auto;padding:8px 12px;flex-shrink:0}
#qpOrderEditor .qpOrderCats button{white-space:nowrap}
#qpOrderEditor .qpOrderBody{display:grid;grid-template-columns:minmax(0,1fr) minmax(270px,36%);flex:1;min-height:0;overflow:hidden}
#qpOrderEditor .qpOrderProducts{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));align-content:start;gap:8px;padding:12px;overflow:auto}
#qpOrderEditor .qpOrderProduct{text-align:left;display:flex;flex-direction:column;justify-content:center;gap:4px;min-height:74px;background:var(--panel,transparent)}
#qpOrderEditor .qpOrderLines{overflow:auto;padding:12px;border-left:1px solid #8885}
#qpOrderEditor .qpOrderLine{padding:10px 0;border-bottom:1px solid #8885}
#qpOrderEditor .qpOrderLine small,#qpOrderEditor .qpOrderProduct small{display:block}
#qpOrderEditor .qpOrderQty{display:flex;gap:8px;align-items:center;justify-content:flex-end}
#qpOrderEditor input,#qpOrderEditor textarea,#qpOrderEditor select{font:inherit;color:inherit;background:var(--panel,transparent);border:1px solid currentColor;border-radius:8px;padding:8px;box-sizing:border-box;width:100%}
#qpOrderEditor .qpOrderStatus{margin:0;padding:4px 12px;min-height:1.5em}
#qpOrderEditor .qpOrderPanel{padding:12px;overflow:auto}
@media(max-width:767px){#qpOrderEditor .qpOrderBody{display:block}#qpOrderEditor .qpOrderProducts,#qpOrderEditor .qpOrderLines{height:100%;box-sizing:border-box}#qpOrderEditor .qpOrderLines{display:none;border:0}#qpOrderEditor.qpOrderCart .qpOrderProducts{display:none}#qpOrderEditor.qpOrderCart .qpOrderLines{display:block}}
 
/* PROT-12 Rev.0.5 / PROT-14 Rev.0.4: approved modal geometry, grids and semantic palette. */
#qpOrderEditor{font:14px system-ui,sans-serif;--qpPrice:#80502e;--qpDanger:#982f35;--qpMuted:#66554a;--qpBorder:#a18c7b;--qpDisabled:#e2d9cf;--qpDisabledText:#66554a}
:root[data-theme=night] #qpOrderEditor{--qpPrice:#c49a73;--qpDanger:#ffb5b5;--qpMuted:#c9c9c9;--qpBorder:#8c8c8c;--qpDisabled:#333;--qpDisabledText:#dadada}
:root[data-theme=lightbrown] #qpOrderEditor{--qpPrice:#f5d5a9;--qpDanger:#ffe0e0;--qpMuted:#fff;--qpBorder:#e5c5a3;--qpDisabled:#63442f;--qpDisabledText:#fff}
:root[data-theme=brown] #qpOrderEditor{--qpPrice:#e5a363;--qpDanger:#ffb5b5;--qpMuted:#e8d9ca;--qpBorder:#b99a80;--qpDisabled:#705744;--qpDisabledText:#fff}
#qpOrderEditor *{box-sizing:border-box}
#qpOrderEditor button{font-weight:600;background:var(--panel);border:1px solid var(--qpBorder);border-radius:8px;padding:9px}
#qpOrderEditor button:disabled{opacity:1;background:var(--qpDisabled);color:var(--qpDisabledText);border-color:var(--qpBorder)}
#qpOrderEditor button[aria-pressed=true]:not(:disabled),#qpOrderEditor .qpOrderPrimary:not(:disabled){background:var(--accent);color:var(--accenttext);border-color:var(--accent)}
#qpOrderEditor .qpOrderBody{grid-template-columns:minmax(0,75fr) minmax(245px,25fr)}
#qpOrderEditor .qpOrderProducts{grid-template-columns:repeat(auto-fill,minmax(min(100%,150px),1fr));gap:7px;padding:8px}
#qpOrderEditor .qpOrderProduct{font-size:12px;min-height:60px;justify-content:space-between;position:relative;overflow-wrap:anywhere}
#qpOrderEditor .qpOrderProduct.hasCount strong{padding-right:22px}
#qpOrderEditor .qpOrderPrices{display:flex;justify-content:space-between;gap:4px;flex-wrap:wrap;font-size:10px;font-weight:650;color:var(--qpPrice);width:100%}
#qpOrderEditor .qpOrderCount{position:absolute;right:5px;top:5px;background:var(--accent);color:var(--accenttext);border-radius:12px;padding:2px 6px}
#qpOrderEditor .qpOrderCatBar{display:flex;gap:6px;padding:8px;border-bottom:1px solid var(--qpBorder)}
#qpOrderEditor .qpOrderCats{flex:1;min-width:0;padding:0;scrollbar-width:none;touch-action:pan-x}
#qpOrderEditor .qpOrderCats::-webkit-scrollbar{display:none}
#qpOrderEditor .qpOrderCats button{flex:0 0 auto;min-height:34px;padding:7px 12px}
#qpOrderEditor .qpOrderLine{background:var(--panel);padding:9px;border-radius:8px;margin-bottom:7px}
#qpOrderEditor .qpOrderQty{flex-wrap:wrap;justify-content:flex-start}
#qpOrderEditor .qpOrderQty button{min-height:34px;padding:5px 8px}
#qpOrderEditor .qpOrderOverlay{position:absolute;inset:0;background:#0009;display:flex;justify-content:center;align-items:center;padding:12px;z-index:10}
#qpOrderEditor .qpOrderPanel{width:480px;max-width:100%;max-height:calc(100dvh - 24px);overflow:auto;background:var(--bg);color:var(--fg);border:1px solid var(--qpBorder);border-radius:12px;padding:15px;box-shadow:0 8px 30px #0005}
#qpOrderEditor .qpOrderPanel h2{font-size:17px;margin:0;flex:1;min-width:0}
#qpOrderEditor .qpOrderPanel p{margin:0}
#qpOrderEditor .qpOrderSection{font-weight:bold;margin:12px 0 7px}
#qpOrderEditor .qpOrderGrid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:7px}
#qpOrderEditor .qpOrderDose{min-height:65px}
#qpOrderEditor .qpOrderDose strong{font-size:24px;display:block;color:inherit}
#qpOrderEditor .qpOrderQuantity{display:flex;align-items:center;justify-content:space-between;background:var(--panel);padding:4px;border-radius:8px}
#qpOrderEditor .qpOrderQuantity strong{font-size:24px;color:var(--fg)}
#qpOrderEditor .qpOrderQuantity button{min-width:54px;font-size:22px}
#qpOrderEditor .qpOrderIngredient{text-align:left;min-height:52px;overflow-wrap:anywhere}
#qpOrderEditor .qpOrderIngredient.off:not(:disabled){background:#982f35;color:#fff;border-color:#982f35}
#qpOrderEditor .qpOrderRemoved{color:var(--qpDanger);font-size:12px;font-weight:750}
#qpOrderEditor .qpOrderMuted{color:var(--qpMuted);font-size:12px}
#qpOrderEditor .qpOrderCustomFooter{position:sticky;bottom:-15px;background:var(--bg);padding:8px 0 4px}
#qpOrderEditor .qpOrderCustomFooter button{width:100%}
#qpOrderEditor .qpOrderSearch{display:flex;gap:8px;padding:8px 12px;border-bottom:1px solid var(--qpBorder);flex-shrink:0}
#qpOrderEditor .qpOrderSearch input{min-width:0;flex:1}
#qpOrderEditor .qpOrderFoot{justify-content:flex-end}
#qpOrderEditor .qpOrderStatus:empty{display:none}
#qpOrderEditor .qpOrderPanel>.qpOrderQuantity:first-child{background:transparent;padding:0;margin-bottom:8px}
#qpOrderEditor .qpOrderPanel>.qpOrderQuantity:first-child button{min-width:40px;font-size:16px}
@media(max-width:767px){#qpOrderEditor:not(.qpOrderCart) .qpOrderFoot .qpOrderTotal,#qpOrderEditor:not(.qpOrderCart) .qpOrderSend{display:none}#qpOrderEditor:not(.qpOrderCart) .qpOrderCartButton{width:100%;min-height:54px}#qpOrderEditor.qpOrderCart .qpOrderFoot{flex-wrap:wrap}#qpOrderEditor.qpOrderCart .qpOrderSend{width:100%}}
@media(min-width:768px){#qpOrderEditor .qpOrderCartButton{display:none}}
@media(min-width:768px) and (max-width:900px){#qpOrderEditor .qpOrderBody{grid-template-columns:minmax(0,55fr) minmax(205px,45fr)}}
@media(max-width:767px){#qpOrderEditor .qpOrderProducts{grid-template-columns:repeat(2,minmax(0,1fr))}#qpOrderEditor .qpOrderProduct{min-height:70px}#qpOrderEditor .qpOrderOverlay{align-items:flex-end;padding:0}#qpOrderEditor .qpOrderPanel{width:100%;max-height:94dvh;border-radius:12px 12px 0 0}}

#qpOrderConfirm{box-sizing:border-box;position:fixed;inset:0;width:min(calc(100% - 32px),440px);height:max-content;max-height:calc(100dvh - 32px);margin:auto;padding:20px;border:1px solid var(--line);border-radius:16px;background:var(--bg);color:var(--fg);overflow:auto;font:14px system-ui,sans-serif}
#qpOrderConfirm::backdrop{background:#0008}
#qpOrderConfirm h2{margin:0 0 16px;font-size:17px;color:var(--fg)}
#qpOrderConfirm .qpConfirmLine,#qpOrderConfirm .qpConfirmTotal{display:flex;justify-content:space-between;align-items:baseline;gap:12px;padding:8px 0}
#qpOrderConfirm .qpConfirmLine span:last-child,#qpOrderConfirm .qpConfirmTotal strong:last-child{white-space:nowrap}
#qpOrderConfirm .qpConfirmTotal{border-top:1px solid var(--line);margin:8px 0;font-weight:700}
#qpOrderConfirm .qpConfirmActions{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:12px}
#qpOrderConfirm button{min-height:44px;border-radius:10px;padding:8px;font:inherit;font-weight:650;background:var(--panel);color:var(--fg);border:1px solid var(--line)}
#qpOrderConfirm button.qpConfirmPrimary{background:var(--accent);color:var(--accenttext);border-color:var(--accent)}

#qpOrderEditor .qpOrderLine{padding:9px 10px;margin-bottom:6px;border:1px solid var(--line)}
#qpOrderEditor .qpOrderQty{gap:5px;margin-top:6px;justify-content:flex-end}
#qpOrderEditor .qpOrderQty button{min-width:32px;min-height:32px;padding:4px 7px;font-size:15px}
#qpOrderEditor .qpOrderQty button:last-child{color:var(--qpDanger)}
#qpOrderEditor .qpOrderQty span{min-width:20px;text-align:center;font-weight:750}
#qpOrderEditor .qpOrderLines textarea{min-height:54px;margin-top:8px}
@media(max-width:767px){
#qpOrderEditor.qpOrderCart .qpOrderSearch,#qpOrderEditor.qpOrderCart .qpOrderCatBar,#qpOrderEditor.qpOrderCart .qpOrderDesktopTitle{display:none}
#qpOrderEditor.qpOrderCart .qpOrderLines{padding:10px}
#qpOrderEditor.qpOrderCart .qpOrderFoot{display:grid;grid-template-columns:1fr auto;gap:8px;padding:10px}
#qpOrderEditor.qpOrderCart .qpOrderSend{grid-column:1/-1;min-height:48px}
}

#qpOrderDirectory{box-sizing:border-box;position:fixed;inset:0;width:min(760px,calc(100% - 24px));height:min(740px,calc(100dvh - 24px));max-width:none;max-height:none;margin:auto;padding:14px;border:1px solid var(--line);border-radius:12px;background:var(--bg);color:var(--fg);font:14px system-ui,sans-serif;overflow:auto}
#qpOrderDirectory::backdrop{background:#0008}
#qpOrderDirectory button,#qpOrderDirectory input,#qpOrderDirectory select{font:inherit;color:var(--fg);background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:8px;min-height:40px}
#qpOrderDirectory button{font-weight:650;cursor:pointer}
#qpOrderDirectory button[aria-pressed=true],#qpOrderDirectory .qpDirectoryPrimary{background:var(--accent);color:var(--accenttext);border-color:var(--accent)}
#qpOrderDirectory .qpDirectoryHeader,#qpOrderDirectory .qpDirectoryFilters,#qpOrderDirectory .qpDirectoryTabs{display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-bottom:12px}
#qpOrderDirectory .qpDirectoryHeader h2{flex:1;margin:0;font-size:20px}
#qpOrderDirectory .qpDirectoryTabs button{flex:1}
#qpOrderDirectory .qpDirectoryFilters input[type=search]{flex:1;min-width:120px}
#qpOrderDirectory .qpDirectoryRow{display:flex;align-items:center;gap:10px;width:100%;margin-bottom:7px;text-align:left;background:var(--panel);color:var(--fg)}
#qpOrderDirectory .qpDirectoryRow .qpDirectoryNumber{min-width:44px;text-align:center;padding:8px;border:1px solid var(--line);background:var(--bg);border-radius:8px;font-size:18px}
#qpOrderDirectory .qpDirectoryRow .qpDirectoryInfo{flex:1;min-width:0}
#qpOrderDirectory small{display:block;color:var(--sub);margin-top:3px}
#qpOrderDirectory .qpDirectoryLine{display:flex;justify-content:space-between;gap:10px;padding:10px 0;border-bottom:1px solid var(--line)}
#qpOrderDirectory .qpDirectoryTotal{font-weight:750;margin:12px 0;text-align:right}
@media(max-width:767px){#qpOrderDirectory{width:100%;height:100%;margin:0;border:0;border-radius:0}}

#qpOrderEditor .qpOrderQty{justify-content:flex-start}
#qpOrderEditor .qpOrderQty .qpOrderEdit{flex:1}
#qpOrderEditor .qpOrderGeneral{padding:8px 0;color:var(--fg)}
#qpOrderEditor .qpOrderGeneral summary{cursor:pointer;font-weight:650}
#qpOrderEditor .qpOrderGeneral textarea{width:100%;margin-top:6px}
#qpOrderEditor .qpOrderCartOverlay{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;padding:12px;background:#0009;z-index:9}
#qpOrderEditor .qpOrderCartPanel{width:min(480px,100%);max-height:calc(100dvh - 24px);background:var(--bg);color:var(--fg);border:1px solid var(--qpBorder);border-radius:12px;padding:15px;display:flex;flex-direction:column;overflow:hidden}
#qpOrderEditor .qpOrderCartTitle{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:8px}
#qpOrderEditor .qpOrderCartTitle h2{margin:0;font-size:17px}
#qpOrderEditor .qpOrderCartPanel>.qpOrderLines{display:block;flex:1;min-height:0;height:auto;overflow:auto;padding:8px 0;border:0}
#qpOrderEditor .qpOrderCartPanel .qpOrderDesktopTitle{display:none}
#qpOrderEditor .qpOrderCartPanel .qpOrderCartFooter{display:flex;flex-wrap:wrap;justify-content:space-between;padding:10px 0 0;gap:8px}
#qpOrderEditor .qpOrderCartPanel .qpOrderTotal{width:100%;text-align:right}
#qpOrderEditor .qpOrderCartPanel .qpOrderSend{width:100%;min-height:46px}
#qpOrderEditor .qpOrderCartPanel .qpOrderCartButton[hidden]{display:none!important}
#qpOrderEditor [hidden]{display:none!important}
`;document.head.append(css);
let session=null;
const dlg=el('dialog');dlg.id='qpOrderEditor';dlg.setAttribute('aria-label','Pedido de mesa');document.body.append(dlg);
const owner=()=>user?.id&&device?.id?user.id+'/'+device.id:'';
const sameSession=s=>!!s&&s.owner===owner()&&!qpReadOnly()&&navigator.onLine;
const allowed=s=>sameSession(s)&&s.ready&&s.leaseUntil>Date.now();
async function lease(s,release=false){if(!sameSession(s)&&!release)return false;const r=await db.rpc('qp_order_edit_lock',{p_group:s.group,p_device:s.device,p_token:s.token,p_release:release});if(r.error)throw r.error;if(!release&&r.data===true){s.lastRenew=Date.now();s.leaseUntil=Date.now()+115000;}return r.data===true;}
function touch(s){if(Date.now()-s.lastRenew<25000||s.renewing)return;s.renewing=true;lease(s).then(ok=>{if(!ok)throw new Error('locked');}).catch(()=>{s.leaseUntil=0;status(s,'Bloqueio indisponível. Fecha e volta a abrir.');if(session===s)render(s);}).finally(()=>{s.renewing=false;});}
function draftKey(s){return 'qp-order-draft-v1:'+s.owner+':'+s.group;}
function save(s){try{localStorage.setItem(draftKey(s),JSON.stringify({revision:s.revision,lines:s.lines,notes:s.notes,pending:s.pending}));return true;}catch{return false;}}
function clear(s){try{localStorage.removeItem(draftKey(s));}catch{}}
function loadDraft(s){try{return JSON.parse(localStorage.getItem(draftKey(s))||'null');}catch{return null;}}
function status(s,t){s.message=t;if(session===s&&s.status)s.status.textContent=t;}
function changed(s){return JSON.stringify(s.lines)!==JSON.stringify(s.confirmed)||s.notes!==s.confirmedNotes;}
function edit(s,fn){if(s.busy||s.pending||!allowed(s))return;touch(s);fn();if(changed(s))save(s);else clear(s);render(s);}
function close(){if(session?.busy)return;const s=session;session=null;if(s&&s.owner===owner())void lease(s,true).catch(()=>{});if(dlg.open)dlg.close();}
dlg.addEventListener('cancel',e=>{e.preventDefault();if(session?.customOverlay?.isConnected){session.customOverlay.remove();session.customOverlay=null;}else if(session?.cart){session.cart=false;render(session);}else close();});
dlg.addEventListener('close',()=>{if(!dlg.open&&session){const s=session;session=null;if(s.owner===owner())void lease(s,true).catch(()=>{});}});
setInterval(()=>{const s=session;if(!s)return;if(s.owner!==owner()||qpReadOnly()){if(!s.busy)close();return;}if(s.ready&&s.leaseUntil<=Date.now()){s.ready=false;status(s,'Bloqueio expirado. Fecha e volta a abrir.');render(s);}},5000);
function doseLabel(v){return v.variant==='Meia dose'?'1/2':v.variant==='Inteira'||v.variant==='1 dose'?'1':v.variant;}
function label(item){return (doseLabel(item)==='1/2'?'1/2 ':'')+item.name+(!['','1','1/2'].includes(doseLabel(item))?' · '+item.variant:'');}
function options(item){let ingredients=['QPetiscos','QFrancesinhas','QHambúrguer','QPratos','QCachorro','Prego Madeirense','QPequeninos','QAcompanhamentos'].includes(item.category)?item.description.split(/,\s*|\s+e\s+/).filter(Boolean):[],variants=['QSobremesas','QSangrias','QBebidas'].includes(item.category)&&item.description?item.description.split(/\s+ou\s+|,\s*/).filter(Boolean):[];if(item.name==='QBelo Prego em Prato'){variants=['Bife de vaca','Frango'];ingredients=ingredients.filter(n=>n!=='Bife de vaca ou frango')}if(item.name==='Tábua de Presunto ou Chouriço')variants=['Presunto','Chouriço'];if(item.name==='Cerveja Super Bock, Sagres (0,33 L)')variants=['Super Bock','Sagres'];return {ingredients,variants};}
const norm=t=>String(t||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
function render(s){
 if(session!==s)return;
 s.customOverlay=null;
 const lastCats=dlg.querySelector('.qpOrderCats')?.scrollLeft||0,lastProducts=dlg.querySelector('.qpOrderProducts')?.scrollTop||0,lastLines=dlg.querySelector('.qpOrderLines')?.scrollTop||0;dlg.replaceChildren();dlg.classList.toggle('qpOrderCart',s.cart);
 const head=el('div',null,'qpOrderHead');head.append(el('h2','Pedido · Mesa '+s.number),btn('Fechar',close));dlg.append(head);
 s.status=el('p',s.message||'','qpOrderStatus');s.status.setAttribute('role','status');dlg.append(s.status);
 const disabled=s.busy||!!s.pending||!allowed(s);
 const searchBar=el('div',null,'qpOrderSearch');const search=el('input');search.type='search';search.placeholder='Pesquisar artigo…';search.value=s.search||'';searchBar.append(search,btn('×',()=>{s.search='';render(s);}));dlg.append(searchBar);
 const cats=el('div',null,'qpOrderCats');
 for(const cat of [...new Set(core.catalog.map(x=>x.category))]){const b=btn(cat,()=>{s.category=cat;s.search='';s.cart=false;render(s);});b.setAttribute('aria-pressed',String(cat===s.category));cats.append(b);}
 const catBar=el('div',null,'qpOrderCatBar');catBar.append(btn('‹',()=>cats.scrollBy({left:-Math.max(100,cats.clientWidth*.7),behavior:'smooth'})),cats,btn('›',()=>cats.scrollBy({left:Math.max(100,cats.clientWidth*.7),behavior:'smooth'})));dlg.append(catBar);
 const body=el('div',null,'qpOrderBody'), products=el('div',null,'qpOrderProducts'), lines=el('aside',null,'qpOrderLines');
 const q=norm(s.search?.trim());const items=core.catalog.filter(x=>q?norm(x.name+' '+x.category+' '+x.description).includes(q):x.category===s.category);
 const groups=new Map();for(const item of items){const k=item.id.split('-').slice(0,2).join('-');if(!groups.has(k))groups.set(k,[]);groups.get(k).push(item);}
 for(const variants of groups.values()){
  const item=variants[variants.length-1], count=s.lines.filter(x=>variants.some(v=>v.id===x.id)).reduce((n,x)=>n+x.quantity,0);
  const b=btn('',()=>{if(disabled)return;if(variants.length===1&&!options(item).ingredients.length&&!options(item).variants.length){edit(s,()=>{s.lines=core.add(s.lines,item.id);});}else customize(s,variants);},'qpOrderProduct');
  b.disabled=disabled;b.append(el('strong',item.name));const prices=el('span',null,'qpOrderPrices');for(const v of variants)prices.append(el('span',(v.variant?doseLabel(v)+': ':'')+money(v.cents)));b.append(prices);if(count){b.classList.add('hasCount');b.append(el('span',String(count),'qpOrderCount'));}products.append(b);
 }
 lines.append(el('h3','Pedido','qpOrderDesktopTitle'));
 if(!s.lines.length)lines.append(el('p','Sem artigos.'));
 if(s.staleDraft)lines.append(btn('Descartar rascunho antigo',async()=>{if(!await orderConfirm('Eliminar o rascunho local antigo?','Eliminar'))return;if(session!==s||!sameSession(s))return;clear(s);s.staleDraft=false;s.ready=true;status(s,'Rascunho descartado.');render(s);}));
 s.lines.forEach((item,i)=>{const row=el('div',null,'qpOrderLine');row.append(el('strong',label(item)),el('small',money(item.cents*item.quantity)));if(item.notes)for(const part of item.notes.split(' · '))row.append(el('small',part,/^SEM /i.test(part)?'qpOrderRemoved':'qpOrderMuted'));const actions=el('div',null,'qpOrderQty');const minus=btn('−',()=>edit(s,()=>{if(item.quantity===1)s.lines.splice(i,1);else s.lines[i]={...item,quantity:item.quantity-1};}));const plus=btn('+',()=>edit(s,()=>{if(item.quantity<999)s.lines[i]={...item,quantity:item.quantity+1};}));minus.disabled=plus.disabled=disabled;const variants=core.catalog.filter(v=>v.id.split('-').slice(0,2).join('-')===item.id.split('-').slice(0,2).join('-'));const modify=btn('Editar',()=>customize(s,variants,i)),dup=btn('⧉',()=>edit(s,()=>{if(item.quantity<999)s.lines[i]={...item,quantity:item.quantity+1};})),remove=btn('×',()=>edit(s,()=>s.lines.splice(i,1)));modify.classList.add('qpOrderEdit');modify.setAttribute('aria-label','Editar artigo');dup.setAttribute('aria-label','Duplicar artigo');remove.setAttribute('aria-label','Remover artigo');modify.disabled=dup.disabled=remove.disabled=disabled;actions.append(minus,el('span',String(item.quantity)),plus,modify,dup,remove);row.append(actions);lines.append(row);});
 const notes=el('textarea');notes.placeholder='Observações gerais';notes.maxLength=2000;notes.value=s.notes;notes.disabled=disabled;notes.oninput=()=>{if(!allowed(s))return;touch(s);s.notes=notes.value;if(changed(s))save(s);else clear(s);const sendButton=dlg.querySelector('.qpOrderSend');if(sendButton)sendButton.disabled=s.busy||!allowed(s)||!s.lines.length||(!s.pending&&!changed(s));};const general=el('details',null,'qpOrderGeneral');general.open=!!s.notes;general.append(el('summary','Observações gerais'),notes);lines.append(general);body.append(products,lines);dlg.append(body);cats.scrollLeft=lastCats;products.scrollTop=lastProducts;lines.scrollTop=lastLines;search.oninput=()=>{const caret=search.selectionStart;s.search=search.value;render(s);const next=dlg.querySelector('.qpOrderSearch input');next?.focus();try{next?.setSelectionRange(caret,caret);}catch{}};
 const foot=el('div',null,'qpOrderFoot'), count=s.lines.reduce((a,x)=>a+x.quantity,0);
 const cart=btn(s.cart?'Voltar à ementa':'Ver pedido · '+count+' artigos · '+money(core.total(s.lines)),()=>{s.cart=!s.cart;render(s);},'qpOrderCartButton qpOrderPrimary');foot.append(cart,el('strong',money(core.total(s.lines)),'qpOrderTotal'));
 const send=btn(s.pending?'Repetir envio':s.revision?'Atualizar pedido':'Enviar pedido',()=>void submit(s),'qpOrderPrimary qpOrderSend');send.disabled=s.busy||!allowed(s)||!s.lines.length||(!s.pending&&!changed(s));foot.append(send);dlg.append(foot);
 if(s.cart&&window.matchMedia('(max-width:767px)').matches){const overlay=el('div',null,'qpOrderCartOverlay'),panel=el('section',null,'qpOrderCartPanel');panel.setAttribute('role','dialog');panel.setAttribute('aria-label','Resumo do pedido');const title=el('div',null,'qpOrderCartTitle'),back=btn('×',()=>{s.cart=false;render(s);});back.setAttribute('aria-label','Voltar à ementa');title.append(el('h2','Pedido · Mesa '+s.number),back);panel.append(title,el('p',count+' artigos'+(s.service?' · '+(s.service==='lunch'?'Almoço':'Jantar'):''),'qpOrderMuted'));head.hidden=true;head.inert=true;searchBar.inert=true;catBar.inert=true;body.inert=true;products.inert=true;lines.inert=false;panel.append(lines);cart.hidden=true;cart.inert=true;foot.classList.add('qpOrderCartFooter');panel.append(s.status,foot);overlay.append(panel);dlg.append(overlay);}

}
function customize(s,variants,index=null){
 if(!allowed(s))return;touch(s);
 const existing=index===null?null:s.lines[index];let qty=existing?.quantity||1,selected=variants.find(v=>v.id===existing?.id)||variants[variants.length-1],choice='',removed=new Set();
 const item=variants[0],opts=options(item);let oldObs=[];if(existing?.notes){for(const part of existing.notes.split(' · ')){if(opts.variants.includes(part))choice=part;else if(/^SEM /i.test(part)){for(const n of opts.ingredients)if(part.slice(4).toUpperCase().split(', ').includes(n.toUpperCase()))removed.add(n);}else oldObs.push(part);}}const overlay=el('div',null,'qpOrderOverlay'),panel=el('div',null,'qpOrderPanel');
 panel.setAttribute('role','dialog');panel.setAttribute('aria-label',item.name);overlay.append(panel);dlg.append(overlay);
 s.customOverlay=overlay;const dismiss=()=>{overlay.remove();s.customOverlay=null;}, head=el('div',null,'qpOrderQuantity');head.append(el('h2',item.name),btn('×',dismiss));panel.append(head,el('p',item.category,'qpOrderMuted'));
 const section=t=>panel.append(el('div',t,'qpOrderSection'));
 const doseButtons=[];
 if(variants.length>1){section(variants.some(v=>['1/2','1'].includes(doseLabel(v)))?'Dose':'Volume');const grid=el('div',null,'qpOrderGrid');for(const v of variants){const button=btn('',()=>{selected=v;touch(s);draw();},'qpOrderDose');button.append(el('strong',doseLabel(v)),el('span',money(v.cents)));doseButtons.push([button,v]);grid.append(button);}panel.append(grid);}
 section('Quantidade');const quantity=el('div',null,'qpOrderQuantity'),minus=btn('−',()=>{qty=Math.max(1,qty-1);touch(s);draw();}),plus=btn('+',()=>{qty=Math.min(999,qty+1);touch(s);draw();}),number=el('strong','1');quantity.append(minus,number,plus);panel.append(quantity);
 const choices=[],ingredients=[];
 if(opts.variants.length){section('Escolher opção');const grid=el('div',null,'qpOrderGrid');for(const n of opts.variants){const button=btn(n,()=>{choice=n;touch(s);draw();});choices.push([button,n]);grid.append(button);}panel.append(grid);}
 if(opts.ingredients.length){section('Toque para retirar ingredientes');const grid=el('div',null,'qpOrderGrid');for(const n of opts.ingredients){const button=btn('',()=>{removed.has(n)?removed.delete(n):removed.add(n);touch(s);draw();},'qpOrderIngredient');ingredients.push([button,n]);grid.append(button);}panel.append(grid,el('p','Toque novamente para repor.','qpOrderMuted'));}
 section('Observações');const note=el('textarea');note.placeholder='Indicações para a cozinha…';note.rows=2;note.maxLength=500;note.value=oldObs.join(' · ');note.oninput=()=>touch(s);panel.append(note);
 const footer=el('div',null,'qpOrderCustomFooter'),preview=el('p');preview.style.textAlign='center';preview.style.fontWeight='bold';preview.style.marginBottom='12px';
 const saveButton=btn('',()=>{if(!allowed(s)||opts.variants.length&&!choice)return;const text=[choice,removed.size?'SEM '+opts.ingredients.filter(n=>removed.has(n)).join(', ').toUpperCase():'',note.value.trim()].filter(Boolean).join(' · ');if(text.length>1000){window.alert('As observações são demasiado longas.');return;}const found=s.lines.find((x,i)=>i!==index&&x.id===selected.id&&x.notes===text&&x.cents===selected.cents);if((found?.quantity||0)+qty>999){window.alert('Quantidade máxima por linha: 999.');return;}edit(s,()=>{if(index!==null)s.lines.splice(index,1);if(found){const pos=s.lines.indexOf(found);s.lines[pos]={...found,quantity:found.quantity+qty};}else s.lines.push({...selected,notes:text,quantity:qty});});},'qpOrderPrimary');
 footer.append(preview,saveButton);panel.append(footer);
 function draw(){number.textContent=String(qty);minus.disabled=qty<=1;plus.disabled=qty>=999;for(const [button,v] of doseButtons)button.setAttribute('aria-pressed',String(selected===v));for(const [button,n] of choices)button.setAttribute('aria-pressed',String(choice===n));for(const [button,n] of ingredients){button.classList.toggle('off',removed.has(n));button.textContent=(removed.has(n)?'− SEM ':'✓ ')+n;}preview.textContent=qty+' x '+label(selected);saveButton.textContent=index===null?'Adicionar ao pedido ('+qty+')':'Guardar alterações';saveButton.disabled=opts.variants.length>0&&!choice;}
 draw();
}
async function submit(s){
 if(session!==s||s.busy||!allowed(s))return;
 if(!s.pending){if(!changed(s)&&s.revision>0){status(s,'Pedido já confirmado.');return;}
 const old=s.confirmed;const altered=old.some(x=>{const y=s.lines.find(z=>z.id===x.id&&z.notes===x.notes);return !y||y.quantity<x.quantity;});
 if(altered){s.busy=true;const ok=await orderConfirm('Confirmar alterações a artigos já enviados?','Confirmar');s.busy=false;if(!ok||session!==s||!allowed(s))return;}
 s.pending={id:uuid(),revision:s.revision,lines:copy(s.lines),notes:s.notes};
 if(!save(s)){s.pending=null;status(s,'Não foi possível guardar o rascunho. Envio interrompido.');return;}}
 s.busy=true;render(s);
 try{if(!await lease(s))throw Object.assign(new Error('locked'),{code:'55P03'});const p=s.pending;const result=await db.rpc('qp_order_submit',{p_group:s.group,p_device:s.device,p_expected:p.revision,p_request:p.id,p_lines:p.lines.map(x=>({id:x.id,quantity:x.quantity,notes:x.notes})),p_notes:p.notes,p_token:s.token});if(result.error)throw result.error;if(session!==s||s.owner!==owner())return;const v=result.data;if(!v||!Number.isInteger(Number(v.revision)))throw new Error('Resposta inválida');s.revision=Number(v.revision);s.confirmed=copy(v.lines);s.lines=copy(v.lines);s.notes=s.confirmedNotes=v.notes||'';s.pending=null;clear(s);status(s,'Pedido enviado.');void window.qpOrderRefreshBadges(true);s.refresh?.();}
 catch(e){if(session===s){status(s,e.code==='40001'?'Pedido alterado noutro dispositivo. Fecha e revê antes de repetir.':'Envio não confirmado. Rascunho preservado; podes repetir.');if(e.code==='40001'||e.code==='22023'||e.code==='23514'||e.code==='42501'){s.pending=null;save(s);if(e.code==='40001'||e.code==='42501')s.ready=false;}if(e.code==='55P03')s.ready=false;}}
 finally{s.busy=false;if(session===s)render(s);}
}
window.qpOrderOpen=async function(group,number,refresh,service){
 if(!group||!owner()||qpReadOnly()||!navigator.onLine)return;if(session){if(session.group===group&&session.owner===owner())return;if(session.busy){feedback('Termina o envio em curso antes de mudar de mesa.','warning');return;}close();}
 const s={group,number,service,owner:owner(),device:device.id,refresh,category:'QFrancesinhas',search:'',cart:false,busy:true,ready:false,token:uuid(),leaseUntil:0,lastRenew:0,revision:0,lines:[],confirmed:[],notes:'',confirmedNotes:'',pending:null,message:'A consultar pedido…'};
 session=s;dlg.showModal();render(s);
 try{if(!await lease(s)){status(s,'Outro funcionário está a editar este pedido.');return;}const r=await db.from('qp_orders').select('id,revision,lines,notes').eq('group_id',group).eq('state','active').maybeSingle();if(r.error)throw r.error;if(session!==s||s.owner!==owner())return;
 const v=r.data;if(v){s.revision=Number(v.revision);s.lines=copy(v.lines);s.confirmed=copy(v.lines);s.notes=s.confirmedNotes=v.notes||'';}
 const draft=loadDraft(s);if(draft&&(draft.revision===s.revision||draft.pending)){s.lines=draft.lines;s.notes=draft.notes;s.pending=draft.pending||null;}
 else if(draft){s.message='Existe um rascunho antigo. Não foi aplicado.';s.staleDraft=true;s.cart=true;return;}
 s.ready=true;s.message='';}catch(e){status(s,e?.message==='QP_ORDER_REQUIRES_OCCUPIED'?'A mesa já não está ocupada.':'Não foi possível consultar o pedido. Fecha e tenta novamente.');return;}
 finally{s.busy=false;if(session===s)render(s);}
};
window.qpOrderHasDraft=function(group){const who=owner();if(!who)return false;return !!loadDraft({group,owner:who});};
let confirmDialog=null;
function orderConfirm(title,action,order=null){
 if(confirmDialog?.open)return Promise.resolve(false);
 const d=el('dialog');d.id='qpOrderConfirm';d.setAttribute('aria-labelledby','qpOrderConfirmTitle');confirmDialog=d;
 const heading=el('h2',title);heading.id='qpOrderConfirmTitle';d.append(heading);
 if(order){for(const item of order.lines){const row=el('div',null,'qpConfirmLine');row.append(el('span',item.quantity+' × '+label(item)),el('span',money(item.quantity*item.cents)));d.append(row);if(item.notes)d.append(el('small',item.notes));}const total=el('div',null,'qpConfirmTotal');total.append(el('strong','Total'),el('strong',money(order.total_cents)));d.append(total);}
 const actions=el('div',null,'qpConfirmActions'),cancel=btn('Cancelar',()=>d.close('cancel')),accept=btn(action,()=>d.close('confirm'),'qpConfirmPrimary');cancel.autofocus=true;actions.append(cancel,accept);d.append(actions);document.body.append(d);
 return new Promise(resolve=>{d.addEventListener('cancel',e=>{e.preventDefault();d.close('cancel');});d.addEventListener('close',()=>{const ok=d.returnValue==='confirm';d.remove();if(confirmDialog===d)confirmDialog=null;resolve(ok);},{once:true});try{d.showModal();}catch{d.remove();confirmDialog=null;resolve(false);}});
}
window.qpOrderClose=async function(c,base,occ){const who=owner();if(!who||qpReadOnly())throw new Error('Edição indisponível.');const group=occ.group_id;if(window.qpOrderHasDraft(group))throw Object.assign(new Error('Resolve primeiro o rascunho do pedido.'),{qpB5Message:'Resolve primeiro o rascunho do pedido.'});const r=await db.from('qp_orders').select('id,revision,total_cents,lines').eq('group_id',group).eq('state','active').maybeSingle();if(r.error)throw r.error;if(!r.data)return false;const o=r.data;if(!await orderConfirm('Libertar mesa e encerrar pedido?','Libertar mesa',o))return null;if(owner()!==who||qpReadOnly()||!navigator.onLine)return null;const res=await db.rpc('qp_order_close',{p_date:c.date,p_service:c.service,p_group:group,p_expected_layout:base.revision,p_occupancy:occ.id,p_device:device.id,p_expected_order:o.revision,p_request:uuid()});if(res.error)throw res.error;void window.qpOrderRefreshBadges(true);return true;};
let badgeOwner='',badgeTime=0,badgeBusy=false,activeGroups=new Set(),summaries=new Map();window.qpOrderSummary=id=>badgeOwner===user?.id?summaries.get(id):null;
window.qpOrderActive=group=>badgeOwner===user?.id&&activeGroups.has(group);
window.qpOrderRefreshBadges=async function(force=false){const who=user?.id;if(who!==badgeOwner){activeGroups=new Set();summaries=new Map();badgeOwner=who;badgeTime=0;}if(!who||!navigator.onLine||badgeBusy||(!force&&Date.now()-badgeTime<10000))return;badgeBusy=true;try{const r=await db.from('qp_orders').select('group_id,total_cents,lines').eq('state','active');if(r.error||who!==user?.id)return;badgeTime=Date.now();const next=new Set(r.data.map(x=>x.group_id));const ns=new Map(r.data.map(x=>[x.group_id,{count:(x.lines||[]).reduce((a,l)=>a+l.quantity,0),cents:x.total_cents}]));const changed=JSON.stringify([...ns])!==JSON.stringify([...summaries]);summaries=ns;activeGroups=next;if(changed)window.qpTablesRefresh?.();}finally{badgeBusy=false;}};

const directory=el('dialog');directory.id='qpOrderDirectory';directory.setAttribute('aria-label','Pedidos');document.body.append(directory);
let ds=null;
function closeDirectory(){ds=null;if(directory.open)directory.close();}
directory.addEventListener('cancel',e=>{e.preventDefault();closeDirectory();});
directory.addEventListener('close',()=>{if(!directory.open)ds=null;});
function openDirectory(){if(!owner()){feedback('Inicia sessão para consultar pedidos.','warning');return;}if(directory.open||dlg.open)return;ds={owner:owner(),mode:'active',search:'',date:'',service:'all',offset:0,rows:[],loading:false,seq:0};directory.showModal();drawDirectory(ds);void loadDirectory(ds);}
async function loadDirectory(s){if(ds!==s||s.owner!==owner())return;const seq=++s.seq;s.loading=true;drawDirectory(s);try{const r=await db.rpc('qp_order_directory',{p_state:s.mode==='active'?'active':'closed',p_date:s.date||null,p_service:s.service==='all'?null:s.service,p_query:s.search.trim(),p_offset:s.offset});if(r.error)throw r.error;if(ds!==s||s.owner!==owner()||seq!==s.seq)return;s.rows=r.data||[];s.error='';}catch{if(ds===s&&seq===s.seq){s.rows=[];s.error='Não foi possível consultar os pedidos.';}}finally{if(ds===s&&seq===s.seq){s.loading=false;drawDirectory(s);}}}
function drawDirectory(s){if(ds!==s)return;directory.replaceChildren();const h=el('div',null,'qpDirectoryHeader');h.append(el('h2','Pedidos'),btn('Fechar',closeDirectory));directory.append(h);
const tabs=el('div',null,'qpDirectoryTabs');for(const [mode,label] of [['active','Ativos'],['closed','Histórico']]){const b=btn(label,()=>{s.mode=mode;s.offset=0;s.detail=null;void loadDirectory(s);});b.setAttribute('aria-pressed',String(s.mode===mode));tabs.append(b);}directory.append(tabs);
if(s.detail){const o=s.detail;directory.append(btn('Voltar à lista',()=>{s.detail=null;drawDirectory(s);}),el('h3','Mesa '+o.table_number+' · '+o.service_date));for(const l of o.lines){const row=el('div',null,'qpDirectoryLine'),item=el('div',l.quantity+' × '+label(l));if(l.notes)item.append(el('small',l.notes));row.append(item,el('strong',money(l.quantity*l.cents)));directory.append(row);}directory.append(el('p','Total: '+money(o.total_cents),'qpDirectoryTotal'));if(o.notes)directory.append(el('p',o.notes));return;}
const filters=el('form',null,'qpDirectoryFilters'),q=el('input');q.type='search';q.placeholder='Pesquisar mesa ou artigo…';q.value=s.search;const d=el('input');d.type='date';d.value=s.date;d.setAttribute('aria-label','Data');const service=el('select');service.setAttribute('aria-label','Serviço');for(const [v,l] of [['all','Todos os serviços'],['lunch','Almoço'],['dinner','Jantar']]){const opt=el('option',l);opt.value=v;service.append(opt);}service.value=s.service;
const submit=el('button','Pesquisar','qpDirectoryPrimary');submit.type='submit';filters.append(q,d,service,submit);filters.onsubmit=e=>{e.preventDefault();s.search=q.value;s.date=d.value;s.service=service.value;s.offset=0;void loadDirectory(s);};directory.append(filters);
if(s.loading){directory.append(el('p','A consultar pedidos…'));return;}if(s.error){directory.append(el('p',s.error));return;}if(!s.rows.length)directory.append(el('p',s.mode==='active'?'Sem pedidos ativos.':'Sem pedidos encerrados.'));
for(const o of s.rows){const b=btn('',()=>{if(s.mode==='active'&&o.can_edit&&!qpReadOnly()){closeDirectory();setTab('tables');void window.qpTablesTarget?.(o.service_date,o.service,o.group_id,'order',o.occupancy_id);}else{s.detail=o;drawDirectory(s);}},'qpDirectoryRow');b.append(el('strong',String(o.table_number),'qpDirectoryNumber'));const info=el('span',null,'qpDirectoryInfo');info.append(el('strong','Mesa '+o.table_number),el('small',o.service_date+' · '+(o.service==='lunch'?'Almoço':'Jantar')+' · '+o.lines.reduce((a,l)=>a+l.quantity,0)+' artigos'));b.append(info,el('strong',money(o.total_cents)));directory.append(b);}
const paging=el('div',null,'qpDirectoryFilters'),prev=btn('Anterior',()=>{s.offset=Math.max(0,s.offset-50);void loadDirectory(s);}),next=btn('Seguinte',()=>{s.offset+=50;void loadDirectory(s);});prev.disabled=s.offset===0;next.disabled=s.rows.length<50;paging.append(prev,next);directory.append(paging);
}
window.qpOrderDirectoryOpen=openDirectory;
const moreOrders=document.getElementById('moreOrders');if(moreOrders){moreOrders.hidden=false;moreOrders.onclick=openDirectory;}
document.dispatchEvent(new Event('qp-orders-ready'));

const previousBack=window.qpBack;window.qpBack=()=>{if(confirmDialog?.open){confirmDialog.close('cancel');return true;}if(dlg.open){if(session?.customOverlay?.isConnected){session.customOverlay.remove();session.customOverlay=null;}else if(session?.cart){session.cart=false;render(session);}else close();return true;}if(directory.open){if(ds?.detail){ds.detail=null;drawDirectory(ds);}else closeDirectory();return true;}return previousBack?.();};
})();

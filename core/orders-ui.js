/* v0.13.0 TEST order editor. Uses existing authenticated WebView/Web session. */
(function(){
'use strict';
if(!qpBeta)return;
const core=window.QPOrderCore;
const money=c=>new Intl.NumberFormat('pt-PT',{style:'currency',currency:'EUR'}).format(c/100);
const el=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt!=null)n.textContent=txt;if(cls)n.className=cls;return n;};
const btn=(txt,fn,cls)=>{const b=el('button',txt,cls);b.type='button';b.onclick=fn;return b;};
const uuid=()=>crypto.randomUUID();
const copy=x=>JSON.parse(JSON.stringify(x));
const css=el('style');css.textContent=`
#qpOrderEditor{box-sizing:border-box;position:fixed;inset:0;width:100%;height:100%;max-width:none;max-height:none;margin:0;padding:0;border:0;background:var(--bg,#fff);color:var(--fg,inherit)}
#qpOrderEditor[open]{display:flex;flex-direction:column}
#qpOrderEditor::backdrop{background:#0008}
#qpOrderEditor button{font:inherit;min-height:40px;padding:8px 12px;border:1px solid currentColor;border-radius:10px;background:transparent;color:inherit;cursor:pointer}
#qpOrderEditor button:disabled{opacity:.5;cursor:default}
#qpOrderEditor button[aria-pressed=true],#qpOrderEditor .qpOrderPrimary{background:var(--accent,#966039);color:#fff;border-color:transparent}
#qpOrderEditor .qpOrderHead,#qpOrderEditor .qpOrderFoot{display:flex;align-items:center;gap:8px;padding:12px;flex-shrink:0;border-bottom:1px solid #8885}
#qpOrderEditor .qpOrderFoot{border-top:1px solid #8885;border-bottom:0;justify-content:space-between}
#qpOrderEditor .qpOrderHead h2{flex:1;margin:0;font-size:1.15rem}
#qpOrderEditor .qpOrderCats{display:flex;gap:6px;overflow-x:auto;padding:8px 12px;flex-shrink:0}
#qpOrderEditor .qpOrderCats button{white-space:nowrap}
#qpOrderEditor .qpOrderBody{display:grid;grid-template-columns:minmax(0,1fr) minmax(270px,36%);flex:1;min-height:0;overflow:hidden}
#qpOrderEditor .qpOrderProducts{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));align-content:start;gap:8px;padding:12px;overflow:auto}
#qpOrderEditor .qpOrderProduct{text-align:left;display:flex;flex-direction:column;justify-content:center;gap:4px;min-height:74px;background:var(--card,transparent)}
#qpOrderEditor .qpOrderLines{overflow:auto;padding:12px;border-left:1px solid #8885}
#qpOrderEditor .qpOrderLine{padding:10px 0;border-bottom:1px solid #8885}
#qpOrderEditor .qpOrderLine small,#qpOrderEditor .qpOrderProduct small{display:block}
#qpOrderEditor .qpOrderQty{display:flex;gap:8px;align-items:center;justify-content:flex-end}
#qpOrderEditor input,#qpOrderEditor textarea,#qpOrderEditor select{font:inherit;color:inherit;background:var(--card,transparent);border:1px solid currentColor;border-radius:8px;padding:8px;box-sizing:border-box;width:100%}
#qpOrderEditor .qpOrderStatus{margin:0;padding:4px 12px;min-height:1.5em}
#qpOrderEditor .qpOrderPanel{padding:12px;overflow:auto}
@media(max-width:767px){#qpOrderEditor .qpOrderBody{display:block}#qpOrderEditor .qpOrderProducts,#qpOrderEditor .qpOrderLines{height:100%;box-sizing:border-box}#qpOrderEditor .qpOrderLines{display:none;border:0}#qpOrderEditor.qpOrderCart .qpOrderProducts{display:none}#qpOrderEditor.qpOrderCart .qpOrderLines{display:block}}
`;document.head.append(css);
let session=null;
const dlg=el('dialog');dlg.id='qpOrderEditor';dlg.setAttribute('aria-label','Pedido de mesa');document.body.append(dlg);
const owner=()=>user?.id&&device?.id?user.id+'/'+device.id:'';
const allowed=s=>!!s&&s.owner===owner()&&!qpReadOnly()&&navigator.onLine;
function draftKey(s){return 'qp-order-draft-v1:'+s.owner+':'+s.group;}
function save(s){try{localStorage.setItem(draftKey(s),JSON.stringify({revision:s.revision,lines:s.lines,notes:s.notes,pending:s.pending}));return true;}catch{return false;}}
function clear(s){try{localStorage.removeItem(draftKey(s));}catch{}}
function loadDraft(s){try{return JSON.parse(localStorage.getItem(draftKey(s))||'null');}catch{return null;}}
function status(s,t){s.message=t;if(session===s&&s.status)s.status.textContent=t;}
function changed(s){return JSON.stringify(s.lines)!==JSON.stringify(s.confirmed)||s.notes!==s.confirmedNotes;}
function edit(s,fn){if(s.busy||s.pending||!allowed(s))return;fn();save(s);render(s);}
function close(){if(session?.busy)return;session=null;if(dlg.open)dlg.close();}
dlg.addEventListener('cancel',e=>{e.preventDefault();close();});
dlg.addEventListener('close',()=>{session=null;});
function label(item){return item.name+(item.variant?' · '+item.variant:'');}
function render(s){
 if(session!==s)return;
 dlg.replaceChildren();dlg.classList.toggle('qpOrderCart',s.cart);
 const head=el('div',null,'qpOrderHead');head.append(el('h2','Mesa '+s.number),btn('Fechar',close));dlg.append(head);
 s.status=el('p',s.message||'','qpOrderStatus');s.status.setAttribute('role','status');dlg.append(s.status);
 const disabled=s.busy||!!s.pending||!allowed(s);
 const cats=el('div',null,'qpOrderCats');
 for(const cat of [...new Set(core.catalog.map(x=>x.category))]){const b=btn(cat,()=>{s.category=cat;s.cart=false;render(s);});b.setAttribute('aria-pressed',String(cat===s.category));cats.append(b);}
 dlg.append(cats);
 const body=el('div',null,'qpOrderBody'), products=el('div',null,'qpOrderProducts'), lines=el('aside',null,'qpOrderLines');
 const items=core.catalog.filter(x=>x.category===s.category);
 const groups=new Map();for(const item of items){const k=item.id.split('-').slice(0,2).join('-');if(!groups.has(k))groups.set(k,[]);groups.get(k).push(item);}
 for(const variants of groups.values()){
  const item=variants[variants.length-1], count=s.lines.filter(x=>variants.some(v=>v.id===x.id)).reduce((n,x)=>n+x.quantity,0);
  const b=btn('',()=>{if(disabled)return;if(variants.length===1&&!item.description){edit(s,()=>{s.lines=core.add(s.lines,item.id);});}else customize(s,variants);},'qpOrderProduct');
  b.disabled=disabled;b.append(el('strong',item.name),el('small',variants.map(v=>money(v.cents)).join(' / ')+(count?' · '+count:'') ));products.append(b);
 }
 lines.append(el('h3','Pedido'));
 if(!s.lines.length)lines.append(el('p','Sem artigos.'));
 s.lines.forEach((item,i)=>{const row=el('div',null,'qpOrderLine');row.append(el('strong',label(item)),el('small',money(item.cents*item.quantity)));if(item.notes)row.append(el('small',item.notes));const actions=el('div',null,'qpOrderQty');const minus=btn('−',()=>edit(s,()=>{if(item.quantity===1)s.lines.splice(i,1);else s.lines[i]={...item,quantity:item.quantity-1};}));const plus=btn('+',()=>edit(s,()=>{if(item.quantity<999)s.lines[i]={...item,quantity:item.quantity+1};}));minus.disabled=plus.disabled=disabled;actions.append(minus,el('span',String(item.quantity)),plus);row.append(actions);lines.append(row);});
 const notes=el('textarea');notes.placeholder='Observações gerais';notes.maxLength=2000;notes.value=s.notes;notes.disabled=disabled;notes.oninput=()=>{s.notes=notes.value;save(s);};lines.append(notes);body.append(products,lines);dlg.append(body);
 const foot=el('div',null,'qpOrderFoot'), count=s.lines.reduce((a,x)=>a+x.quantity,0);
 const cart=btn(s.cart?'Ementa':'Pedido · '+count,()=>{s.cart=!s.cart;render(s);});foot.append(cart,el('strong',money(core.total(s.lines))));
 const send=btn(s.pending?'Repetir envio':'Enviar',()=>void submit(s),'qpOrderPrimary');send.disabled=s.busy||!allowed(s)||!s.lines.length;foot.append(send);dlg.append(foot);
}
function customize(s,variants){
 const panel=el('div',null,'qpOrderPanel');panel.append(el('h3',variants[0].name));
 const variant=el('select');for(const v of variants){const option=el('option',(v.variant||'Unidade')+' · '+money(v.cents));option.value=v.id;variant.append(option);}variant.value=variants[variants.length-1].id;panel.append(variant);
 const item=variants[0], ingredients=item.description?item.description.split(',').map(x=>x.trim()).filter(Boolean):[], checks=[];
 if(ingredients.length){panel.append(el('p','Retirar ingredientes (opcional)'));for(const ingredient of ingredients){const lab=el('label');lab.style.display='flex';lab.style.alignItems='center';lab.style.gap='8px';const check=el('input');check.type='checkbox';check.style.width='auto';lab.append(check,el('span',ingredient));panel.append(lab);checks.push([check,ingredient]);}}
 const note=el('textarea');note.placeholder='Observações adicionais';note.maxLength=700;panel.append(note,btn('Cancelar',()=>render(s)),btn('Adicionar',()=>edit(s,()=>{const removed=checks.filter(x=>x[0].checked).map(x=>x[1]);const text=[removed.length?'Sem '+removed.join(', '):'',note.value.trim()].filter(Boolean).join(' · ');s.lines=core.add(s.lines,variant.value,text);}), 'qpOrderPrimary'));dlg.replaceChildren(panel);
}
async function submit(s){
 if(session!==s||s.busy||!allowed(s))return;
 if(!s.pending){if(!changed(s)&&s.revision>0){status(s,'Pedido já confirmado.');return;}
 const old=s.confirmed;const altered=old.some(x=>{const y=s.lines.find(z=>z.id===x.id&&z.notes===x.notes);return !y||y.quantity<x.quantity;});
 if(altered&&!window.confirm('Confirmar alterações a artigos já enviados?'))return;
 s.pending={id:uuid(),revision:s.revision,lines:copy(s.lines),notes:s.notes};
 if(!save(s)){s.pending=null;status(s,'Não foi possível guardar o rascunho. Envio interrompido.');return;}}
 s.busy=true;render(s);
 try{const p=s.pending;const result=await db.rpc('qp_order_submit',{p_group:s.group,p_device:s.device,p_expected:p.revision,p_request:p.id,p_lines:p.lines.map(x=>({id:x.id,quantity:x.quantity,notes:x.notes})),p_notes:p.notes});if(result.error)throw result.error;if(session!==s||s.owner!==owner())return;const v=result.data;if(!v||!Number.isInteger(Number(v.revision)))throw new Error('Resposta inválida');s.revision=Number(v.revision);s.confirmed=copy(v.lines);s.lines=copy(v.lines);s.notes=s.confirmedNotes=v.notes||'';s.pending=null;clear(s);status(s,'Pedido enviado.');s.refresh?.();}
 catch(e){if(session===s){status(s,e.code==='40001'?'Pedido alterado noutro dispositivo. Fecha e revê antes de repetir.':'Envio não confirmado. Rascunho preservado; podes repetir.');if(e.code==='40001'||e.code==='22023'||e.code==='23514'||e.code==='42501'){s.pending=null;save(s);}}}
 finally{s.busy=false;if(session===s)render(s);}
}
window.qpOrderOpen=async function(group,number,refresh){
 if(!group||!owner()||qpReadOnly()||!navigator.onLine||session)return;
 const s={group,number,owner:owner(),device:device.id,refresh,category:core.catalog[0].category,cart:false,busy:true,revision:0,lines:[],confirmed:[],notes:'',confirmedNotes:'',pending:null,message:'A consultar pedido…'};
 session=s;dlg.showModal();render(s);
 try{const r=await db.from('qp_orders').select('id,revision,lines,notes').eq('group_id',group).eq('state','active').maybeSingle();if(r.error)throw r.error;if(session!==s||s.owner!==owner())return;
 const v=r.data;if(v){s.revision=Number(v.revision);s.lines=copy(v.lines);s.confirmed=copy(v.lines);s.notes=s.confirmedNotes=v.notes||'';}
 const draft=loadDraft(s);if(draft&&(draft.revision===s.revision||draft.pending)){s.lines=draft.lines;s.notes=draft.notes;s.pending=draft.pending||null;}
 else if(draft){s.message='Existe um rascunho antigo. Não foi aplicado.';s.busy=false;render(s);return;}
 s.message='';}catch{status(s,'Não foi possível consultar o pedido. Fecha e tenta novamente.');return;}
 finally{s.busy=false;if(session===s)render(s);}
};
window.qpOrderHasDraft=function(group){const who=owner();if(!who)return false;const d=loadDraft({group,owner:who});return !!d;};
})();

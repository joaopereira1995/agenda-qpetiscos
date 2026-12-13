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
#qpOrderConfirm .qpTransferSelect{display:block;width:100%;margin:12px 0;min-height:44px;background:var(--panel);color:var(--fg);border:1px solid var(--line);border-radius:8px;font:inherit;padding:8px}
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

/* PROT-16 Rev.0.1: responsive directory. Only the directory changes. */
#qpOrderDirectory{box-sizing:border-box;position:fixed;inset:0;width:min(1120px,calc(100% - 32px));height:min(640px,calc(100dvh - 32px));max-width:none;max-height:none;margin:auto;padding:0;border:1px solid var(--line);border-radius:14px;background:var(--bg);color:var(--fg);font:13px/1.45 system-ui,sans-serif;overflow:hidden;--qpDirStatus:#205b39;--qpDirStatusBg:#d6edde;--qpDirDanger:#982f35}
:root[data-theme=night] #qpOrderDirectory,:root[data-theme=lightbrown] #qpOrderDirectory,:root[data-theme=brown] #qpOrderDirectory{--qpDirStatus:#c1f2d0;--qpDirStatusBg:#214e35;--qpDirDanger:#ffd2ce}
#qpOrderDirectory[open]{display:flex;flex-direction:column}
#qpOrderDirectory::backdrop{background:#0006}
#qpOrderDirectory *{box-sizing:border-box;min-width:0}
#qpOrderDirectory [hidden]{display:none!important}
#qpOrderDirectory button,#qpOrderDirectory input,#qpOrderDirectory select{font:inherit;color:var(--fg);background:var(--bg);border:1px solid var(--line);border-radius:8px;padding:9px;min-height:40px;margin:0}
#qpOrderDirectory button{font-weight:650;cursor:pointer}
#qpOrderDirectory button:disabled{opacity:.55;cursor:default}
#qpOrderDirectory button:focus-visible,#qpOrderDirectory input:focus-visible,#qpOrderDirectory select:focus-visible{outline:2px solid var(--accent);outline-offset:-2px}
#qpOrderDirectory input::placeholder{color:var(--sub);opacity:1}
#qpOrderDirectory button[aria-pressed=true],#qpOrderDirectory .qpDirectoryPrimary{background:var(--accent);color:var(--accenttext);border-color:var(--accent)}
#qpOrderDirectory .qpDirectoryHeader{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:15px 16px}
#qpOrderDirectory .qpDirectoryHeader h2{margin:0;font-size:21px}
#qpOrderDirectory .qpDirectoryHeader button{font-size:21px;padding:4px 11px;background:var(--panel)}
#qpOrderDirectory small{display:block;color:var(--sub);font-size:11px}
#qpOrderDirectory .qpDirectoryTabs{display:flex;gap:6px;border-bottom:1px solid var(--line);padding:0 15px 12px;background:var(--bg);margin:0;border-radius:0}
#qpOrderDirectory .qpDirectoryTabs button{flex:1}
#qpOrderDirectory .qpDirectoryBody{display:grid;grid-template-columns:minmax(0,.9fr) minmax(0,1.1fr);flex:1;min-height:0;overflow:hidden}
#qpOrderDirectory .qpDirectoryList{background:var(--panel);padding:12px;border-right:1px solid var(--line);display:flex;flex-direction:column;min-height:0;gap:10px}
#qpOrderDirectory .qpDirectoryFilters{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:6px;margin:0}
#qpOrderDirectory .qpDirectoryFilters input[type=search],#qpOrderDirectory .qpDirectoryReset{grid-column:1/-1}
#qpOrderDirectory .qpDirectoryFilters input,#qpOrderDirectory .qpDirectoryFilters select{width:100%;font-size:12px}
#qpOrderDirectory .qpDirectoryReset{min-height:30px;padding:5px;font-size:11px}
#qpOrderDirectory .qpDirectoryCount{display:flex;justify-content:space-between;gap:8px;color:var(--sub);font-size:11px}
#qpOrderDirectory .qpDirectoryCards{overflow:auto;display:flex;flex-direction:column;gap:7px;min-height:0}
#qpOrderDirectory .qpDirectoryRow{display:grid;grid-template-columns:39px minmax(0,1fr) auto;gap:8px;align-items:center;text-align:left;width:100%;background:var(--bg);padding:10px;border-radius:10px}
#qpOrderDirectory .qpDirectoryRow[aria-current=true]{border:2px solid var(--accent);padding:9px}
#qpOrderDirectory .qpDirectoryNumber{display:grid;place-items:center;height:39px;border:1px solid var(--line);border-radius:8px;background:var(--panel);font-weight:800;font-size:19px}
#qpOrderDirectory .qpDirectoryInfo strong{display:block;font-size:13px}
#qpOrderDirectory .qpDirectoryInfo small{margin-top:4px;font-size:11px}
#qpOrderDirectory .qpDirectoryPrice{font-weight:800;white-space:nowrap;font-variant-numeric:tabular-nums}
#qpOrderDirectory .qpDirectoryPager{margin-top:auto;display:flex;align-items:center;justify-content:space-between;gap:6px}
#qpOrderDirectory .qpDirectoryDetail{display:flex;flex-direction:column;min-height:0;overflow:hidden}
#qpOrderDirectory .qpDirectoryDetailHead{padding:15px;border-bottom:1px solid var(--line)}
#qpOrderDirectory .qpDirectoryDetailHead h3{margin:0;font-size:23px}
#qpOrderDirectory .qpDirectoryHeading{display:flex;align-items:center;justify-content:space-between;gap:8px}
#qpOrderDirectory .qpDirectoryState{background:var(--qpDirStatusBg);color:var(--qpDirStatus);border-radius:6px;font-size:11px;font-weight:750;padding:4px 7px}
#qpOrderDirectory .qpDirectoryState.closed{background:var(--panel);color:var(--sub);border:1px solid var(--line)}
#qpOrderDirectory .qpDirectoryMeta{display:flex;gap:8px;flex-wrap:wrap;color:var(--sub);font-size:11px;margin-top:5px}
#qpOrderDirectory .qpDirectoryScroll{overflow:auto;padding:12px;flex:1;min-height:0}
#qpOrderDirectory .qpDirectoryMetrics{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:7px;margin-bottom:12px}
#qpOrderDirectory .qpDirectoryMetric{border:1px solid var(--line);background:var(--panel);border-radius:8px;padding:9px}
#qpOrderDirectory .qpDirectoryMetric strong{display:block;font-size:18px;margin-top:4px}
#qpOrderDirectory .qpDirectorySection{border:1px solid var(--line);border-radius:10px;overflow:hidden;margin-bottom:10px}
#qpOrderDirectory .qpDirectorySection h4{margin:0;padding:10px;background:var(--panel);border-bottom:1px solid var(--line);font-size:13px}
#qpOrderDirectory .qpDirectoryLine{padding:11px;display:grid;grid-template-columns:25px minmax(0,1fr) auto;gap:8px;align-items:start;border-bottom:1px solid var(--line)}
#qpOrderDirectory .qpDirectoryLine:last-child{border-bottom:0}
#qpOrderDirectory .qpDirectoryLine strong{font-size:13px;overflow-wrap:anywhere}
#qpOrderDirectory .qpDirectoryQty{background:var(--panel);border-radius:5px;text-align:center;padding:4px;font-weight:700}
#qpOrderDirectory .qpDirectoryLine small{margin-top:4px;white-space:pre-wrap;overflow-wrap:anywhere}
#qpOrderDirectory .qpDirectoryRemoved{color:var(--qpDirDanger);font-weight:750}
#qpOrderDirectory .qpDirectoryNote{padding:10px;white-space:pre-wrap;overflow-wrap:anywhere}
#qpOrderDirectory .qpDirectoryFooter{border-top:1px solid var(--line);padding:12px 15px;background:var(--panel);display:flex;align-items:center;justify-content:space-between;gap:8px;flex-shrink:0}
#qpOrderDirectory .qpDirectoryTotal{display:block;font-size:23px;white-space:nowrap}
#qpOrderDirectory .qpDirectoryEmpty{text-align:center;color:var(--sub);padding:25px 10px;margin:auto}
#qpOrderDirectory .qpDirectoryBack{display:none;margin-bottom:12px;background:var(--panel)}
@media(max-width:767px){
#qpOrderDirectory{width:calc(100% - 16px);height:calc(100dvh - 16px);border-radius:12px}
#qpOrderDirectory .qpDirectoryBody{display:flex;flex-direction:column}
#qpOrderDirectory .qpDirectoryList{border:0;background:var(--bg);flex:1}
#qpOrderDirectory .qpDirectoryRow{background:var(--panel)}
#qpOrderDirectory .qpDirectoryDetail{flex:1}
#qpOrderDirectory .qpDirectoryBack{display:inline-block}
#qpOrderDirectory[data-screen=list] .qpDirectoryDetail,#qpOrderDirectory[data-screen=detail] .qpDirectoryList{display:none}
}
#qpOrderDirectory.qpDirectoryNative{width:100%;height:100%;margin:0;border:0;border-radius:0}
#qpOrderDirectory.qpDirectoryNative .qpDirectoryBody{display:flex;flex-direction:column}
#qpOrderDirectory.qpDirectoryNative .qpDirectoryList{border:0;background:var(--bg);flex:1}
#qpOrderDirectory.qpDirectoryNative .qpDirectoryRow{background:var(--panel)}
#qpOrderDirectory.qpDirectoryNative .qpDirectoryDetail{flex:1}
#qpOrderDirectory.qpDirectoryNative .qpDirectoryBack{display:inline-block}
#qpOrderDirectory.qpDirectoryNative[data-screen=list] .qpDirectoryDetail,#qpOrderDirectory.qpDirectoryNative[data-screen=detail] .qpDirectoryList{display:none}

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
/* PROT-17: blocking overlay, official avatar and automatic recovery. */
#qpOrderEditor .qpOrderLockShade{position:absolute;inset:0;z-index:20;background:#0007;display:grid;place-items:center;padding:16px}
#qpOrderEditor .qpOrderLockPanel{width:min(330px,100%);max-height:100%;overflow:auto;background:var(--bg);color:var(--fg);border:1px solid var(--line);border-radius:16px;padding:20px;text-align:center;box-shadow:0 12px 30px #0003}
#qpOrderEditor .qpOrderLockPanel h3{margin:0;font-size:18px}
#qpOrderEditor .qpOrderLockPanel p{margin:8px 0;color:var(--sub);line-height:1.5}
#qpOrderEditor .qpOrderLockIcon{display:grid;place-items:center;width:52px;height:52px;border-radius:50%;background:var(--panel);color:var(--accent);margin:0 auto 12px}
#qpOrderEditor .qpOrderLockPerson{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:12px;margin:15px 0;display:flex;align-items:center;gap:12px;text-align:left}
#qpOrderEditor .qpOrderLockPerson img{width:38px;height:38px;border-radius:50%;object-fit:cover}
#qpOrderEditor .qpOrderLockPerson strong{display:block;font-size:16px}
#qpOrderEditor .qpOrderLockWait{display:flex;align-items:center;justify-content:center;gap:7px;margin:14px 0;color:var(--sub);font-size:12px}
#qpOrderEditor .qpOrderLockSpin{width:14px;height:14px;border:2px solid var(--line);border-top-color:var(--accent);border-radius:50%;animation:qpOrderSpin 1s linear infinite}
@keyframes qpOrderSpin{to{transform:rotate(360deg)}}
@media(prefers-reduced-motion:reduce){#qpOrderEditor .qpOrderLockSpin{animation:none}}
#qpOrderEditor .qpOrderLockPanel button{width:100%}
#qpOrderDirectory .qpDirectoryActor{display:inline-flex;align-items:center;gap:5px}
#qpOrderDirectory .qpDirectoryActor img{width:22px;height:22px;border-radius:50%;object-fit:cover}
`;document.head.append(css);
let session=null;
const dlg=el('dialog');dlg.id='qpOrderEditor';dlg.setAttribute('aria-label','Pedido de mesa');document.body.append(dlg);
const owner=()=>user?.id&&device?.id?user.id+'/'+device.id:'';
const sameSession=s=>!!s&&s.owner===owner()&&s.profile===window.qpActiveProfile?.()?.id&&!qpReadOnly()&&navigator.onLine;
const allowed=s=>sameSession(s)&&s.ready&&s.leaseUntil>Date.now();
async function lease(s,release=false){if(!sameSession(s)&&!release)return false;const started=Date.now();const r=await db.rpc('qp_order_edit_lock_v3',{p_group:s.group,p_device:s.device,p_token:s.token,p_profile:s.profile,p_release:release,p_clean:release&&cleanDraft(s)});if(r.error)throw r.error;const acquired=r.data?.acquired===true;if(!release){if(acquired){s.lastRenew=started;s.leaseUntil=started+110000;s.holder=null;}else{s.leaseUntil=0;s.holder=r.data?.profile||null;s.waiting=true;s.ready=false;}}return acquired;}
function touch(s){/* Heartbeat is independent of interaction. */}
function lockLost(s,message){s.ready=false;s.leaseUntil=0;s.waiting=true;s.holder=null;status(s,message);if(session===s)render(s);}
async function recover(s){if(session!==s||s.busy||s.renewing||!sameSession(s))return;s.renewing=true;const wasWaiting=s.waiting;
try{if(!await lease(s)){if(session===s)render(s);return;}if(session!==s||!sameSession(s)){void lease(s,true).catch(()=>{});return;}
const r=await db.from('qp_orders').select('id,revision,lines,notes').eq('group_id',s.group).eq('state','active').maybeSingle();if(r.error)throw r.error;if(session!==s||!sameSession(s)){void lease(s,true).catch(()=>{});return;}
const v=r.data;s.revision=Number(v?.revision||0);s.lines=copy(v?.lines||[]);s.confirmed=copy(s.lines);s.notes=s.confirmedNotes=v?.notes||'';s.pending=null;s.staleDraft=false;
const draft=loadDraft(s);if(draft&&draft.revision===s.revision){s.lines=draft.lines;s.notes=draft.notes;s.pending=draft.pending||null;}else if(draft?.pending&&s.revision===draft.revision+1&&JSON.stringify(draft.pending.lines.map(l=>[l.id,l.quantity,l.notes||'']))===JSON.stringify(s.confirmed.map(l=>[l.id,l.quantity,l.notes||'']))&&draft.pending.notes===s.confirmedNotes){clear(s);}else if(draft){s.staleDraft=true;s.cart=true;}
s.waiting=false;s.ready=!s.staleDraft;s.message=s.staleDraft?'Existe um rascunho antigo. Não foi aplicado.':'';render(s);if(wasWaiting&&!s.staleDraft)feedback('Pedido disponível. Já podes editar.');}
catch(e){if(session===s){s.holder=null;s.ready=false;s.leaseUntil=0;s.waiting=true;status(s,e?.message==='QP_ORDER_REQUIRES_OCCUPIED'?'A mesa já não está ocupada. Volta às mesas.':'A aguardar ligação segura…');render(s);}}
finally{s.renewing=false;}}
function draftKey(s){return 'qp-order-draft-v1:'+s.owner+':'+s.group;}
function save(s){try{localStorage.setItem(draftKey(s),JSON.stringify({revision:s.revision,lines:s.lines,notes:s.notes,pending:s.pending}));return true;}catch{return false;}}
function clear(s){try{localStorage.removeItem(draftKey(s));}catch{}}
function cleanDraft(s){try{return !s.pending&&!s.staleDraft&&localStorage.getItem(draftKey(s))===null&&!changed(s);}catch{return false;}}
function loadDraft(s){try{return JSON.parse(localStorage.getItem(draftKey(s))||'null');}catch{return null;}}
function status(s,t){s.message=t;if(session===s&&s.status)s.status.textContent=t;}
function changed(s){return JSON.stringify(s.lines)!==JSON.stringify(s.confirmed)||s.notes!==s.confirmedNotes;}
function edit(s,fn){if(s.busy||s.pending||!allowed(s))return;touch(s);fn();if(changed(s))save(s);else clear(s);render(s);}
function close(){if(session?.busy)return;const s=session;session=null;if(s&&s.owner===owner())void lease(s,true).catch(()=>{});if(dlg.open)dlg.close();}
dlg.addEventListener('cancel',e=>{e.preventDefault();if(session?.customOverlay?.isConnected){session.customOverlay.remove();session.customOverlay=null;}else if(session?.cart){session.cart=false;render(session);}else close();});
dlg.addEventListener('close',()=>{if(!dlg.open&&session){const s=session;session=null;if(s.owner===owner())void lease(s,true).catch(()=>{});}});
setInterval(()=>{const s=session;if(!s)return;if(s.owner!==owner()||s.profile!==window.qpActiveProfile?.()?.id||qpReadOnly()){if(!s.busy)close();return;}if(!navigator.onLine){if(!s.waiting)lockLost(s,'Sem ligação. A aguardar reconexão…');return;}if(s.busy||s.renewing)return;if(s.ready&&s.leaseUntil<=Date.now()){lockLost(s,'A recuperar o bloqueio…');}if(s.waiting){void recover(s);return;}if(Date.now()-s.lastRenew>=25000){s.renewing=true;lease(s).then(ok=>{if(ok&&session!==s){void lease(s,true).catch(()=>{});return;}if(!ok&&session===s){s.waiting=true;s.ready=false;render(s);}}).catch(()=>{if(session===s)lockLost(s,'A recuperar ligação…');}).finally(()=>{s.renewing=false;});}},2000);
window.addEventListener('offline',()=>{if(session&&!session.busy)lockLost(session,'Sem ligação. A aguardar reconexão…');});
window.addEventListener('online',()=>{if(session?.waiting)void recover(session);});
window.addEventListener('pagehide',()=>{if(session&&!session.busy)close();});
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
 if(s.waiting){for(const node of dlg.children)node.inert=true;const shade=el('div',null,'qpOrderLockShade'),panel=el('section',null,'qpOrderLockPanel');panel.setAttribute('role','alertdialog');panel.setAttribute('aria-label','Pedido em edição');panel.setAttribute('aria-modal','true');const icon=el('div',null,'qpOrderLockIcon');icon.innerHTML='<svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><rect x="4" y="10" width="16" height="11" rx="3"/><path d="M8 10V7a4 4 0 0 1 8 0v3M12 14v3"/></svg>';panel.append(icon,el('h3',s.holder?'Pedido em edição':'Pedido indisponível'),el('p',s.holder?'Este pedido está a ser editado por outro funcionário.':s.message||'A verificar a disponibilidade do pedido.'));
 const person=el('div',null,'qpOrderLockPerson'),profile=window.qpProfiles?.lookup(s.holder);if(profile){const avatar=el('img');avatar.src=profile.avatar;avatar.alt='';person.append(avatar);}const identity=el('div');identity.append(el('strong',profile?.name||'Funcionário não identificado'),el('small','Mesa '+s.number,'qpOrderMuted'));person.append(identity);if(s.holder||!s.message)panel.append(person);const wait=el('div',null,'qpOrderLockWait');wait.append(el('span',null,'qpOrderLockSpin'),el('span','A aguardar disponibilidade…'));panel.append(wait,el('p','Poderás editar automaticamente assim que o pedido ficar disponível.'),btn('Voltar às mesas',close));shade.append(panel);dlg.append(shade);}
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
 try{if(!await lease(s))throw Object.assign(new Error('locked'),{code:'55P03'});const p=s.pending;const result=await db.rpc('qp_order_submit_v2',{p_group:s.group,p_device:s.device,p_expected:p.revision,p_request:p.id,p_lines:p.lines.map(x=>({id:x.id,quantity:x.quantity,notes:x.notes})),p_notes:p.notes,p_token:s.token,p_profile:s.profile});if(result.error)throw result.error;if(session!==s||s.owner!==owner())return;const v=result.data;if(!v||!Number.isInteger(Number(v.revision)))throw new Error('Resposta inválida');s.revision=Number(v.revision);s.confirmed=copy(v.lines);s.lines=copy(v.lines);s.notes=s.confirmedNotes=v.notes||'';s.pending=null;clear(s);status(s,'Pedido enviado.');void window.qpOrderRefreshBadges(true);s.refresh?.();}
 catch(e){if(session===s){status(s,e.code==='40001'?'Pedido alterado noutro dispositivo. Fecha e revê antes de repetir.':'Envio não confirmado. Rascunho preservado; podes repetir.');if(e.code==='40001'||e.code==='22023'||e.code==='23514'||e.code==='42501'){s.pending=null;save(s);if(e.code==='40001'||e.code==='42501')s.ready=false;}if(e.code==='55P03'||e.code==='40001'){s.ready=false;s.waiting=true;s.leaseUntil=0;}}}
 finally{s.busy=false;if(session===s)render(s);}
}
window.qpOrderOpen=async function(group,number,refresh,service){
 if(!group||!owner()||!window.qpActiveProfile?.()?.id||qpReadOnly()||!navigator.onLine)return;if(session){if(session.group===group&&session.owner===owner())return;if(session.busy){feedback('Termina o envio em curso antes de mudar de mesa.','warning');return;}close();}
 const s={group,number,service,owner:owner(),device:device.id,profile:window.qpActiveProfile().id,refresh,category:'QFrancesinhas',search:'',cart:false,busy:false,ready:false,waiting:false,token:uuid(),leaseUntil:0,lastRenew:0,revision:0,lines:[],confirmed:[],notes:'',confirmedNotes:'',pending:null,message:'A consultar pedido…'};
 session=s;dlg.showModal();render(s);await recover(s);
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
// Candidate: choose a free destination, then confirm the complete order using the existing dialog.
function chooseTransfer(targets,split=false){if(confirmDialog?.open)return Promise.resolve(null);const d=el('dialog');d.id='qpOrderConfirm';d.setAttribute('aria-label',split?'Escolher mesa do pedido':'Transferir pedido');confirmDialog=d;const select=el('select',null,'qpTransferSelect');select.setAttribute('aria-label','Mesa de destino');const empty=el('option',split?'Seleciona a mesa que fica com o pedido':'Seleciona uma mesa livre');empty.value='';select.append(empty);for(const t of targets){const opt=el('option','Mesa '+t.number);opt.value=t.id;select.append(opt);}const accept=btn('Continuar',()=>d.close('confirm'),'qpConfirmPrimary');accept.disabled=true;select.onchange=()=>accept.disabled=!select.value;const actions=el('div',null,'qpConfirmActions');actions.append(btn('Cancelar',()=>d.close('cancel')),accept);d.append(el('h2',split?'Separar mesas':'Transferir pedido'),el('p','Escolhe a mesa que irá receber o pedido completo.'),select,actions);document.body.append(d);return new Promise(resolve=>{d.addEventListener('cancel',e=>{e.preventDefault();d.close('cancel');});d.addEventListener('close',()=>{const result=d.returnValue==='confirm'?targets.find(t=>t.id===select.value)||null:null;d.remove();if(confirmDialog===d)confirmDialog=null;resolve(result);},{once:true});try{d.showModal();}catch{d.remove();confirmDialog=null;resolve(null);}});}
window.qpOrderTransfer=async function(c,base,occ,targets,guard){
 const who=owner(),dev=device?.id,profile=window.qpActiveProfile?.()?.id,group=occ.group_id;if(!who||!dev||!profile||qpReadOnly()||!navigator.onLine||!guard())return null;
 const eligible=targets.filter(t=>t.id&&t.id!==group&&!window.qpOrderHasDraft(t.id));if(window.qpOrderHasDraft(group))throw Object.assign(new Error('Resolve primeiro o rascunho do pedido.'),{qpB5Message:'Resolve primeiro o rascunho do pedido.'});if(!eligible.length)throw Object.assign(new Error('Não existem mesas livres elegíveis.'),{qpB5Message:'Não existem mesas livres elegíveis.'});
 const r=await db.from('qp_orders').select('id,revision,total_cents,lines').eq('group_id',group).eq('state','active').maybeSingle();if(r.error)throw r.error;if(!r.data)throw Object.assign(new Error('Pedido indisponível.'),{qpB5Message:'Pedido indisponível.'});
 const dest=await chooseTransfer(eligible);if(!dest)return null;if(!await orderConfirm('Transferir pedido para a Mesa '+dest.number+'?','Transferir pedido',r.data))return null;
 if(owner()!==who||device?.id!==dev||window.qpActiveProfile?.()?.id!==profile||qpReadOnly()||!navigator.onLine||!guard()||window.qpOrderHasDraft(group)||window.qpOrderHasDraft(dest.id))return null;
 const args={p_action:'transfer',p_order:r.data.id,p_target:dest.id,p_layout_revision:base.revision,p_order_revision:r.data.revision,p_occupancy:occ.id,p_device:dev,p_profile:profile,p_request:uuid()};
 const result=await db.rpc('qp_order_advanced_move',args);if(result.error)throw result.error;void window.qpOrderRefreshBadges(true);return result.data;
};
window.qpOrderGeometry=async function(c,base,members,action,sources,targets,guard){
 const who=owner(),dev=device?.id,profile=window.qpActiveProfile?.()?.id;if(!who||!dev||!profile||qpReadOnly()||!navigator.onLine||!guard())return null;
 const blocked=()=>sources.some(g=>window.qpOrderHasDraft(g))||targets.some(t=>window.qpOrderHasDraft(t.id));
 if(blocked())throw Object.assign(new Error('Resolve primeiro os rascunhos pendentes.'),{qpB5Message:'Resolve primeiro os rascunhos pendentes.'});
 const r=await db.from('qp_orders').select('id,group_id,revision,total_cents,lines,notes').in('group_id',sources).eq('state','active');if(r.error)throw r.error;if(!r.data?.length)throw Object.assign(new Error('Pedido alterado.'),{qpB5Message:'Pedido alterado. Atualiza a planta.'});
 const dest=action==='split'?await chooseTransfer(targets,true):targets[0];if(!dest)return null;
 const summary={lines:r.data.flatMap(x=>x.lines),total_cents:r.data.reduce((a,x)=>a+Number(x.total_cents),0)};
 const title=action==='split'?'Conservar o pedido completo na Mesa '+dest.number+'?':'Unir mesas e pedidos na Mesa '+dest.number+'?';
 if(!await orderConfirm(title,action==='split'?'Separar mesas':'Unir mesas',summary))return null;
 if(owner()!==who||device?.id!==dev||window.qpActiveProfile?.()?.id!==profile||qpReadOnly()||!navigator.onLine||!guard()||blocked())return null;
 const args={p_date:c.date,p_service:c.service,p_device:dev,p_profile:profile,p_expected:base.revision,p_members:members,p_action:action,p_sources:sources,p_destination:dest.id,p_orders:Object.fromEntries(r.data.map(o=>[o.id,Number(o.revision)])),p_request:uuid()};
 const result=await db.rpc('qp_order_advanced_geometry',args);if(result.error)throw result.error;void window.qpOrderRefreshBadges(true);return result.data;
};
let badgeOwner='',badgeTime=0,badgeBusy=false,activeGroups=new Set(),summaries=new Map();window.qpOrderSummary=id=>badgeOwner===user?.id?summaries.get(id):null;
window.qpOrderActive=group=>badgeOwner===user?.id&&activeGroups.has(group);
window.qpOrderRefreshBadges=async function(force=false){const who=user?.id;if(who!==badgeOwner){activeGroups=new Set();summaries=new Map();badgeOwner=who;badgeTime=0;}if(!who||!navigator.onLine||badgeBusy||(!force&&Date.now()-badgeTime<10000))return;badgeBusy=true;try{const r=await db.from('qp_orders').select('group_id,total_cents,lines').eq('state','active');if(r.error||who!==user?.id)return;badgeTime=Date.now();const next=new Set(r.data.map(x=>x.group_id));const ns=new Map(r.data.map(x=>[x.group_id,{count:(x.lines||[]).reduce((a,l)=>a+l.quantity,0),cents:x.total_cents}]));const changed=JSON.stringify([...ns])!==JSON.stringify([...summaries]);summaries=ns;activeGroups=next;if(changed)window.qpTablesRefresh?.();}finally{badgeBusy=false;}};

const directory=el('dialog');directory.id='qpOrderDirectory';directory.setAttribute('aria-label','Pedidos');directory.classList.toggle('qpDirectoryNative',!!window.QPetiscosNative);document.body.append(directory);
let ds=null,backdropDown=false;
const dirQty=o=>(o.lines||[]).reduce((a,l)=>a+Number(l.quantity||0),0);
const dirDate=d=>String(d||'').split('-').reverse().join('/');
const dirTime=t=>{const d=new Date(t);return t&&!Number.isNaN(d.getTime())?d.toLocaleTimeString('pt-PT',{timeZone:'Europe/Lisbon',hour:'2-digit',minute:'2-digit'}):'';};
const dirService=o=>o.service==='lunch'?'Almoço':'Jantar';
function closeDirectory(){if(ds)clearTimeout(ds.timer);ds=null;backdropDown=false;if(directory.open)directory.close();}
directory.addEventListener('cancel',e=>{e.preventDefault();closeDirectory();});
directory.addEventListener('close',()=>{if(!directory.open){if(ds)clearTimeout(ds.timer);ds=null;}});
const outside=e=>{const r=directory.getBoundingClientRect();return e.target===directory&&(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom);};
directory.addEventListener('pointerdown',e=>{backdropDown=!window.QPetiscosNative&&outside(e);});
directory.addEventListener('pointercancel',()=>backdropDown=false);
directory.addEventListener('click',e=>{if(backdropDown&&!window.QPetiscosNative&&outside(e))closeDirectory();backdropDown=false;});
function openDirectory(){if(!owner()){feedback('Aguarda pela ligação à agenda para consultar pedidos.','warning');return;}if(directory.open||dlg.open)return;ds={owner:owner(),mode:'active',search:'',date:'',service:'all',offset:0,rows:[],loading:false,seq:0,screen:'list',detail:null,hasNext:false};buildDirectory(ds);directory.showModal();void loadDirectory(ds);}
function changeDirectory(s,immediate=false){if(ds!==s)return;clearTimeout(s.timer);s.seq++;s.offset=0;s.detail=null;s.screen='list';s.rows=[];s.hasNext=false;s.error='';s.loading=true;drawDirectory(s);if(immediate)void loadDirectory(s);else s.timer=setTimeout(()=>void loadDirectory(s),220);}
async function loadDirectory(s){if(ds!==s||s.owner!==owner())return;clearTimeout(s.timer);const seq=++s.seq;s.loading=true;drawDirectory(s);const args={p_state:s.mode==='active'?'active':'closed',p_date:s.date||null,p_service:s.service==='all'?null:s.service,p_query:s.search.trim(),p_offset:s.offset};try{const r=await db.rpc('qp_order_directory',args);if(r.error)throw r.error;if(ds!==s||s.owner!==owner()||seq!==s.seq)return;s.rows=Array.isArray(r.data)?r.data:[];s.hasNext=false;s.error='';if(s.rows.length===50){const more=await db.rpc('qp_order_directory',{...args,p_offset:s.offset+50});if(ds!==s||s.owner!==owner()||seq!==s.seq)return;s.hasNext=more.error?true:Array.isArray(more.data)&&more.data.length>0;}if(s.offset&&!s.rows.length){s.offset=Math.max(0,s.offset-50);return void loadDirectory(s);}s.detail=s.rows.find(o=>o.id===s.detail?.id)||s.rows[0]||null;}catch{if(ds===s&&seq===s.seq){s.rows=[];s.detail=null;s.hasNext=false;s.error='Não foi possível consultar os pedidos.';}}finally{if(ds===s&&seq===s.seq){s.loading=false;drawDirectory(s);}}}
function buildDirectory(s){directory.replaceChildren();const h=el('div',null,'qpDirectoryHeader'),title=el('div');title.append(el('h2','Pedidos'),el('small','Gestão e consulta de pedidos de mesa'));const closeBtn=btn('×',closeDirectory);closeBtn.setAttribute('aria-label','Fechar');h.append(title,closeBtn);directory.append(h);
const tabs=el('div',null,'qpDirectoryTabs');s.tabs={};for(const [mode,label] of [['active','Ativos'],['closed','Histórico']]){const b=btn(label,()=>{if(s.mode===mode)return;s.mode=mode;changeDirectory(s,true);});s.tabs[mode]=b;tabs.append(b);}directory.append(tabs);
const body=el('div',null,'qpDirectoryBody'),list=el('aside',null,'qpDirectoryList'),filters=el('form',null,'qpDirectoryFilters');const q=el('input');q.type='search';q.placeholder='Pesquisar mesa ou artigo…';q.setAttribute('aria-label','Pesquisar mesa ou artigo');const d=el('input');d.type='date';d.setAttribute('aria-label','Data');const service=el('select');service.setAttribute('aria-label','Serviço');for(const [v,l] of [['all','Todos os serviços'],['lunch','Almoço'],['dinner','Jantar']]){const opt=el('option',l);opt.value=v;service.append(opt);}service.value=s.service;
const reset=btn('Limpar filtros',()=>{q.value=d.value='';service.value='all';s.search=s.date='';s.service='all';changeDirectory(s,true);},'qpDirectoryReset');q.oninput=()=>{s.search=q.value;changeDirectory(s);};d.onchange=()=>{s.date=d.value;changeDirectory(s,true);};service.onchange=()=>{s.service=service.value;changeDirectory(s,true);};filters.onsubmit=e=>{e.preventDefault();s.search=q.value;s.date=d.value;s.service=service.value;changeDirectory(s,true);};filters.append(q,d,service,reset);
s.reset=reset;s.count=el('div',null,'qpDirectoryCount');s.count.setAttribute('aria-live','polite');s.cards=el('div',null,'qpDirectoryCards');s.pager=el('div',null,'qpDirectoryPager');list.append(filters,s.count,s.cards,s.pager);s.detailPane=el('section',null,'qpDirectoryDetail');body.append(list,s.detailPane);directory.append(body);}
function drawDirectory(s){if(ds!==s)return;directory.dataset.screen=s.screen;for(const [mode,b] of Object.entries(s.tabs))b.setAttribute('aria-pressed',String(s.mode===mode));s.tabs.active.textContent=s.mode==='active'&&!s.loading&&!s.error&&!s.search&&!s.date&&s.service==='all'&&!s.offset&&!s.hasNext?'Ativos · '+s.rows.length:'Ativos';s.reset.hidden=!(s.search||s.date||s.service!=='all');s.cards.replaceChildren();s.count.replaceChildren();s.pager.replaceChildren();s.pager.hidden=true;
if(s.loading){s.count.append(el('span','A consultar pedidos…'));}else if(s.error){s.cards.append(el('p',s.error,'qpDirectoryEmpty'),btn('Tentar novamente',()=>void loadDirectory(s)));}else{
s.count.append(el('span',s.rows.length+' '+(s.rows.length===1?'pedido':'pedidos')+(s.offset||s.hasNext?' nesta página':'')),el('span',money(s.rows.reduce((a,o)=>a+(o.state==='merged'?0:Number(o.total_cents||0)),0))));
for(const o of s.rows){const b=btn('',()=>{s.detail=o;s.screen='detail';drawDirectory(s);},'qpDirectoryRow');b.setAttribute('aria-current',String(s.detail===o));b.append(el('span',String(o.table_number??'—'),'qpDirectoryNumber'));const info=el('span',null,'qpDirectoryInfo');info.append(el('strong','Mesa '+(o.table_number??'—')),el('small',dirDate(o.service_date)+' · '+dirService(o)+(o.state==='merged'?' · Unificado':'')),el('small',[dirTime(o.updated_at)?'Atual. '+dirTime(o.updated_at):'',dirQty(o)+' artigos'].filter(Boolean).join(' · ')));b.append(info,el('span',money(o.total_cents)+' ›','qpDirectoryPrice'));s.cards.append(b);}
if(!s.rows.length)s.cards.append(el('p','Sem pedidos para estes filtros.','qpDirectoryEmpty'));
if(s.offset||s.hasNext){s.pager.hidden=false;const prev=btn('‹',()=>{s.offset=Math.max(0,s.offset-50);s.detail=null;s.screen='list';void loadDirectory(s);}),next=btn('›',()=>{s.offset+=50;s.detail=null;s.screen='list';void loadDirectory(s);});prev.setAttribute('aria-label','Anterior');next.setAttribute('aria-label','Seguinte');prev.disabled=!s.offset;next.disabled=!s.hasNext;s.pager.append(prev,el('span','Página '+(s.offset/50+1)),next);}}
drawDirectoryDetail(s);}
function drawDirectoryDetail(s){const host=s.detailPane,o=s.detail;host.replaceChildren();if(!o||s.loading){host.append(el('div',s.loading?'A consultar pedidos…':'Seleciona um pedido para consultar os artigos.','qpDirectoryEmpty'));return;}
const h=el('div',null,'qpDirectoryDetailHead'),back=btn('‹ Voltar aos pedidos',()=>{s.screen='list';directory.dataset.screen='list';},'qpDirectoryBack'),heading=el('div',null,'qpDirectoryHeading');heading.append(el('h3','Mesa '+(o.table_number??'—')),el('span',o.state==='merged'?'Unificado':o.state==='closed'?'Encerrado':'Ativo','qpDirectoryState'+(o.state!=='active'?' closed':'')));const meta=el('div',null,'qpDirectoryMeta');meta.append(el('span',dirDate(o.service_date)),el('span',dirService(o)));if(o.service_closed&&o.state==='active')meta.append(el('span','Serviço encerrado · pedido ativo'));if(dirTime(o.updated_at))meta.append(el('span','Atualizado às '+dirTime(o.updated_at)));const actor=window.qpProfiles?.lookup(o.author_profile),author=el('span',null,'qpDirectoryActor');if(actor){const image=el('img');image.src=actor.avatar;image.alt='';author.append(image);}author.append(el('span',actor?'Última edição: '+actor.name:'Funcionário não registado'));meta.append(author);h.append(back,heading,meta);host.append(h);
const scroll=el('div',null,'qpDirectoryScroll'),metrics=el('div',null,'qpDirectoryMetrics');for(const [name,value] of [['Quantidade de artigos',dirQty(o)],['Linhas do pedido',(o.lines||[]).length]]){const card=el('div',null,'qpDirectoryMetric');card.append(el('small',name),el('strong',String(value)));metrics.append(card);}scroll.append(metrics);if(o.state==='merged')scroll.append(el('p','Pedido de origem unificado. O total já está incluído no pedido resultante.','qpDirectoryMuted'));if(o.operation_history?.length){const history=el('div',null,'qpDirectorySection');history.append(el('h4','Histórico de operações'));for(const h of o.operation_history){const name=({transfer:'Transferência',reopen:'Reabertura',join:'Junção',split:'Separação',merged:'Pedido unificado',renumber:'Renumeração',close:'Encerramento'})[h.action]||h.action;const row=el('p',name+(h.from?.number!=null?' · Mesa '+h.from.number:'')+(h.to?.number!=null?' → Mesa '+h.to.number:'')+' · '+dirDate(String(h.at).slice(0,10))+' '+dirTime(h.at));history.append(row);}scroll.append(history);}const lines=el('div',null,'qpDirectorySection');lines.append(el('h4','Artigos do pedido'));for(const l of o.lines||[]){const row=el('div',null,'qpDirectoryLine'),item=el('div');item.append(el('strong',label(l)));if(l.notes)item.append(el('small',l.notes,/\bSEM\b/i.test(l.notes)?'qpDirectoryRemoved':''));row.append(el('span',l.quantity+'×','qpDirectoryQty'),item,el('span',money(l.quantity*l.cents),'qpDirectoryPrice'));lines.append(row);}scroll.append(lines);if(o.notes){const notes=el('div',null,'qpDirectorySection');notes.append(el('h4','Observações gerais'),el('div',o.notes,'qpDirectoryNote'));scroll.append(notes);}host.append(scroll);
const foot=el('div',null,'qpDirectoryFooter'),total=el('div');total.append(el('small','Total do pedido'),el('strong',money(o.total_cents),'qpDirectoryTotal'));foot.append(total);if(o.state==='active'&&o.can_edit&&!qpReadOnly()&&o.occupancy_id){foot.append(btn('Editar pedido',()=>{if(s.owner!==owner()||qpReadOnly()||!navigator.onLine){feedback('Edição indisponível.','warning');return;}closeDirectory();if(o.service_closed){void window.qpOrderOpen(o.group_id,o.table_number,()=>void window.qpOrderRefreshBadges(true),o.service);}else{setTab('tables');void window.qpTablesTarget?.(o.service_date,o.service,o.group_id,'order',o.occupancy_id);}},'qpDirectoryPrimary'));if(o.service_closed&&o.layout_revision!=null)foot.append(btn('Libertar mesa',async()=>{if(ds!==s||s.actionBusy||s.owner!==owner()||qpReadOnly()||!navigator.onLine)return;s.actionBusy=true;try{const ok=await window.qpOrderClose({date:o.service_date,service:o.service},{revision:o.layout_revision},{id:o.occupancy_id,group_id:o.group_id});if(ok&&ds===s){feedback('Mesa libertada.');await loadDirectory(s);}}catch(e){feedback(e.qpB5Message||'Não foi possível libertar. Atualiza o pedido.','warning');if(ds===s)await loadDirectory(s);}finally{s.actionBusy=false;}}));}else if(o.state==='active'){foot.append(el('small','Apenas consulta'));}else if(o.can_reopen&&!qpReadOnly()){foot.append(btn('Reabrir pedido',async()=>{if(ds!==s||s.actionBusy||s.owner!==owner()||!navigator.onLine||qpReadOnly())return;const who=owner(),dev=device.id,profile=window.qpActiveProfile?.()?.id;if(!profile)return;if(window.qpOrderHasDraft(o.group_id)){feedback('Resolve primeiro o rascunho do pedido.','warning');return;}s.actionBusy=true;try{if(!await orderConfirm('Reabrir pedido da Mesa '+o.table_number+'?','Reabrir pedido',o))return;if(ds!==s||owner()!==who||device?.id!==dev||window.qpActiveProfile?.()?.id!==profile||qpReadOnly()||!navigator.onLine)return;const r=await db.rpc('qp_order_advanced_move',{p_action:'reopen',p_order:o.id,p_target:o.group_id,p_layout_revision:o.layout_revision,p_order_revision:o.order_revision,p_occupancy:null,p_device:dev,p_profile:profile,p_request:uuid()});if(r.error)throw r.error;feedback('Pedido reaberto.');void window.qpOrderRefreshBadges(true);s.mode='active';await loadDirectory(s);}catch{feedback('Não foi possível reabrir. A mesa pode já não estar livre.','warning');if(ds===s)await loadDirectory(s);}finally{s.actionBusy=false;}},'qpDirectoryPrimary'));}else foot.append(btn('Fechar',closeDirectory));host.append(foot);}
window.qpOpenOrderDirectory=openDirectory;
const moreOrders=document.getElementById('moreOrders');if(moreOrders){moreOrders.hidden=false;moreOrders.onclick=openDirectory;}

const previousBack=window.qpBack;window.qpBack=()=>{if(confirmDialog?.open){confirmDialog.close('cancel');return true;}if(dlg.open){if(session?.customOverlay?.isConnected){session.customOverlay.remove();session.customOverlay=null;}else if(session?.cart){session.cart=false;render(session);}else close();return true;}if(directory.open){if(ds?.screen==='detail'&&(window.QPetiscosNative||matchMedia('(max-width:767px)').matches)){ds.screen='list';directory.dataset.screen='list';}else closeDirectory();return true;}return previousBack?.();};
})();

/* Beta 1: original floor, read-only. No database writes. */
(function(){
const geometry = {"viewBox": "0 0 340 560", "room": {"x": 10, "y": 40, "width": 320, "height": 510}, "restrictedPath": "M240 94H330V550H10V480H240Z", "entrance": {"x1": 257, "x2": 301, "y": 40}, "parts": [{"id": "a", "x": 156, "y": 40, "w": 46, "h": 46}, {"id": "b", "x": 156, "y": 86, "w": 46, "h": 46}, {"id": "2", "x": 10, "y": 58, "w": 92, "h": 46}, {"id": "3", "x": 10, "y": 145, "w": 92, "h": 46}, {"id": "4", "x": 44, "y": 210, "w": 46, "h": 108}, {"id": "5", "x": 10, "y": 334, "w": 92, "h": 46}, {"id": "6", "x": 30, "y": 402, "w": 46, "h": 46}, {"id": "7", "x": 145, "y": 378, "w": 46, "h": 92}, {"id": "8", "x": 194, "y": 207, "w": 46, "h": 46}], "groups": [["a", "b"], ["2"], ["3"], ["4"], ["5"], ["6"], ["7"], ["8"]]};
window.qpMountTables = function(host){
const ns='http://www.w3.org/2000/svg';
host.innerHTML=`<section class="qpTables"><p class="qpTablesIntro">Planta original · Modo de consulta</p><div class="qpFloor"><svg viewBox="0 0 340 560" role="group" aria-label="Planta original com oito mesas"><defs><pattern id="qpRestricted" width="12" height="12" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="12" height="12" class="qpRestrictedBg"/><path d="M0 0V12" class="qpHatch" stroke-width="2"/></pattern></defs><rect x="10" y="40" width="320" height="510" class="qpRoom"/><path d="${geometry.restrictedPath}" fill="url(#qpRestricted)" class="qpBoundary"/><path d="M257 40H301" class="qpEntrance" stroke-width="5"/><path d="M279 7V31M271 23L279 31L287 23" class="qpArrow" fill="none" stroke-width="2"/><text x="279" y="59" text-anchor="middle" font-size="10">ENTRADA</text><text x="285" y="285" transform="rotate(90 285 285)" font-size="10" text-anchor="middle">ZONA NÃO UTILIZÁVEL</text><text x="170" y="520" font-size="10" text-anchor="middle">BALCÃO / WC / DESPENSA</text><g class="qpTableLayer"/></svg></div><p class="qpTableStatus" aria-live="polite">Seleciona uma mesa para consultar.</p><p class="qpTablesNote">Nesta fase, a planta não apresenta estados de reserva ou ocupação.</p></section>`;
const layer=host.querySelector('.qpTableLayer');
function el(tag,attrs,parent){const n=document.createElementNS(ns,tag);for(const [k,v] of Object.entries(attrs))n.setAttribute(k,v);parent.append(n);return n;}
geometry.groups.forEach((ids,i)=>{const parts=ids.map(id=>geometry.parts.find(p=>p.id===id));const group=el('g',{role:'button',tabindex:0,'aria-label':'Mesa '+(i+1),'aria-pressed':'false',class:'qpTable'},layer);parts.forEach(p=>el('rect',{x:p.x,y:p.y,width:p.w,height:p.h,rx:3},group));const x=Math.min(...parts.map(p=>p.x)),y=Math.min(...parts.map(p=>p.y)),r=Math.max(...parts.map(p=>p.x+p.w)),b=Math.max(...parts.map(p=>p.y+p.h));el('text',{x:(x+r)/2,y:(y+b)/2+(parts.length>1?15:6),'text-anchor':'middle','font-size':17,'font-weight':'bold'},group).textContent=i+1;function select(){layer.querySelectorAll('g').forEach(g=>g.setAttribute('aria-pressed',String(g===group)));host.querySelector('.qpTableStatus').textContent='Mesa '+(i+1)+' · '+parts.length+(parts.length===1?' componente físico':' componentes físicos');}group.onclick=select;group.onkeydown=e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();select();}};});
};})();

// Integration: existing app navigation, no DB writes.
(function(){
 const host=document.getElementById('tablesHost');
 if(!host)return;
 window.qpMountTables(host);
 document.getElementById('moreTables').onclick=()=>{closePopups();setTab('tables')};
 document.getElementById('tablesBack').onclick=()=>setTab('more');
 const previousBack=window.qpBack;
 window.qpBack=()=>{if(tab==='tables'&&!searching&&!document.querySelector('dialog[open]')){setTab('more');return true;}return previousBack();};
})();

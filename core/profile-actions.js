/* ARC-PERF-01 | PASSO 196 | operational attribution; no automatic retry or legacy write fallback. */
(function(root,factory){const api=factory();if(typeof module==='object'&&module.exports)module.exports=api;else root.qpProfileActions=api;})(typeof globalThis!=='undefined'?globalThis:this,function(){
 'use strict';
 const eventKeys=new Set('type name event_date event_time notes people_count table_number table_group_id reminder_minutes reminder_recipient reminder_device_id completed deleted_at service_status'.split(' '));
 const guardKeys=new Set('completed deleted_at service_status updated_at table_group_id table_number'.split(' '));
 const noteKeys=new Set('kind title content important pinned assigned_device_id due_at completed deleted_at reminder_minutes reminder_recipient reminder_device_id'.split(' '));
 function create({profiles,session,rpc}){
  function capture(){const s=session();if(!s?.userId||!s.deviceId||!profiles.lookup(s.profile)||s.readOnly)throw Error('Seleciona um perfil e confirma a sessão de edição.');return Object.freeze({userId:s.userId,deviceId:s.deviceId,profile:s.profile});}
  function validate(a){const s=session();if(!a||!profiles.lookup(a.profile)||!s||s.userId!==a.userId||s.deviceId!==a.deviceId||s.readOnly)throw Error('Sessão alterada.');}
  function copy(p,keys,allowEmpty=false){if(!p||typeof p!=='object'||Array.isArray(p))throw Error('Alteração inválida.');const out={};for(const [k,v] of Object.entries(p)){if(!keys.has(k)||v===undefined)throw Error('Campo de alteração inválido: '+k);out[k]=v;}if(!allowEmpty&&!Object.keys(out).length)throw Error('Alteração vazia.');return out;}
  async function call(a,name,args){validate(a);const r=await rpc(name,{p_device:a.deviceId,p_profile:a.profile,...args});if(!r||r.error)return r||{data:null,error:{message:'Resposta RPC inválida.'}};const row=Array.isArray(r.data)?(r.data.length===1?r.data[0]:null):r.data;if(!row||typeof row.id!=='string')return {data:null,error:{message:'Resposta RPC inválida. Confirma o estado antes de tentar novamente.'}};return {...r,data:row};}
  function event(a,id,patch,guards={}){return call(a,'qp_perf_event',{p_id:id??null,p_patch:copy(patch,eventKeys),p_guards:copy(guards,guardKeys,true)});}
  function note(a,id,patch,revision=null){if(id&&!revision)throw Error('Revisão da nota indisponível. Atualiza antes de editar.');return call(a,'qp_perf_note',{p_id:id??null,p_patch:copy(patch,noteKeys),p_expected_updated_at:revision});}
  function comment(a,id,content){if(!id||typeof content!=='string'||!content.trim())throw Error('Comentário inválido.');return call(a,'qp_perf_comment',{p_note:id,p_content:content});}
  const name=(id,fallback)=>profiles.lookup(id)?.name||fallback||'Dispositivo desconhecido';
  // Read confirmations are device-based; never infer a human actor from a current profile.
  const historyName=(h,fallback)=>name(h?.action==='read'?null:h?.action==='commented'?h?.new_data?.author_profile:h?.new_data?.updated_by_profile,fallback);
  return Object.freeze({capture,event,note,comment,name,historyName});
 }
 return Object.freeze({create});
});

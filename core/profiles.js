/* ARC-PERF-01 | PASSO 194 | fixed operational profiles, not authentication. */
(function(root,factory){
  const api=factory();
  if(typeof module==='object'&&module.exports)module.exports=api;
  else root.qpProfiles=api;
})(typeof globalThis!=='undefined'?globalThis:this,function(){
  'use strict';
  const catalogue=Object.freeze([
    ['pc','PC'],['joao','JOÃO'],['miguel','MIGUEL'],['dores','DORES'],['carlos','CARLOS']
  ].map(([id,name])=>Object.freeze({id,name,avatar:`assets/profiles/${id}.webp`})));
  const lookup=id=>typeof id==='string'?catalogue.find(p=>p.id===id)||null:null;
  const legacy=name=>{
    if(typeof name!=='string')return null;
    const n=name.trim().toLowerCase();
    return lookup(n==='joão'?'joao':n);
  };
  function create(storage,accountId){
    if(!storage||typeof storage.getItem!=='function'||typeof storage.setItem!=='function'||typeof accountId!=='string'||!accountId)throw new TypeError('Perfil: sessão ou armazenamento inválido');
    const key='qp-profile-v1-'+accountId;
    let active=null;
    const read=()=>{const v=storage.getItem(key);active=lookup(v);return active;};
    const select=id=>{
      const p=lookup(id);if(!p)throw new RangeError('Perfil inválido');
      const previous=active;
      storage.setItem(key,p.id);
      if(storage.getItem(key)!==p.id)throw new Error('Não foi possível guardar o perfil neste dispositivo.');
      active=p;
      return Object.freeze({profile:p,changed:!!previous&&previous.id!==p.id});
    };
    const resolve=verifiedLegacyName=>{
      const raw=storage.getItem(key);active=lookup(raw);
      // A corrupted explicit selection requires a new choice, not a silent fallback.
      if(active||raw!==null&&raw!==undefined)return active;
      const p=legacy(verifiedLegacyName);return p?select(p.id).profile:null;
    };
    const capture=()=>{if(!active)throw new Error('Seleciona um perfil.');return active.id;};
    return Object.freeze({key,read,resolve,select,capture,get active(){return active;}});
  }
  // Keep the existing registered device UUID. A pending UUID survives ambiguous
  // network failures; a retry checks that UUID before attempting another insert.
  function createDeviceResolver({storage,accountId,find,insert,newId,online}){
    const deviceKey='qp-device-'+accountId,pendingKey='qp-profile-pending-device-v1-'+accountId;
    const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
    async function inspect(){
      const saved=storage.getItem(deviceKey);
      if(!saved)return null;
      if(!uuid(saved))throw new Error('Identificador de dispositivo inválido.');
      if(!online())throw new Error('Sem ligação. O perfil pode ser escolhido localmente.');
      const row=await find(saved);
      if(row&&row.id!==saved)throw new Error('Identidade do dispositivo inesperada.');
      return row;
    }
    async function ensure(profile,platform){
      if(!lookup(profile?.id))throw new Error('Seleciona um perfil.');
      if(!online())throw new Error('Sem ligação. Perfil guardado; liga-te para continuar.');
      const existing=await inspect();if(existing)return existing;
      let id=storage.getItem(pendingKey);
      if(!uuid(id)){id=newId();if(!uuid(id))throw new Error('UUID inválido');storage.setItem(pendingKey,id);if(storage.getItem(pendingKey)!==id)throw new Error('Não foi possível guardar o dispositivo pendente.');}
      let row=await find(id);
      if(!row)row=await insert({id,user_id:accountId,name:lookup(profile.id).name,platform});
      if(!row||row.id!==id)throw new Error('Identidade do novo dispositivo inesperada.');
      storage.setItem(deviceKey,row.id);
      if(storage.getItem(deviceKey)!==row.id)throw new Error('Não foi possível guardar o dispositivo.');
      storage.setItem(pendingKey,'');
      return row;
    }
    return Object.freeze({inspect,ensure});
  }
  return Object.freeze({catalogue,lookup,legacy,create,createDeviceResolver});
});

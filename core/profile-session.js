/* RC4 core adapter: loaded before core/app.js; DOM and session dependencies injected. */
(function(root){
  'use strict';
  function create(options){
    const {profiles,storage,find,insert,online,newId,platform,ui,start}=options;
    let account=null,store=null,resolver=null,running=null,started=false,booted=false;
    const show=(message='')=>ui.initial(store.active,message);
    const active=()=>store?.active||null;
    const publish=()=>{try{options.profileChanged?.(account,storage.getItem('qp-device-'+account)||'',active()?.id||'');}catch(e){console.warn('Perfil dos widgets não sincronizado');}};
    const choose=async(id)=>{
      if(!store)throw new Error('Sessão não disponível.');
      if(running) return;
      try{
        const result=store.select(id);publish();
        if(started){ui.header(result.profile);ui.closeSwitch();if(result.changed)ui.feedback('Perfil alterado para '+result.profile.name);return;}
        show();await resume();
      }catch(e){if(started)ui.switchError(e);else show(options.error(e));}
    };
    async function resume(){
      if(!store||started)return;
      if(running)return running;
      // A microtask ensures the running token is set before any synchronous failure.
      running=Promise.resolve().then(async()=>{
        ui.busy(true);
        try{
          let existing=null;
          if(online())existing=await resolver.inspect();
          const profile=store.resolve(existing?.name);publish();
          if(!profile){show(online()?'':'Sem ligação. Podes escolher o perfil localmente.');return;}
          if(!online()){show('Sem ligação. Perfil guardado; liga-te para continuar.');return;}
          const device=existing||await resolver.ensure(profile,platform());publish();
          // start is the original authenticated application bootstrap, exactly once on success.
          ui.header(profile);await start(device);started=true;ui.finish();options.onStarted?.();
        }catch(e){show(options.error(e));}
        finally{ui.busy(false);}
      }).finally(()=>{running=null;});
      return running;
    }
    async function setup(user){
      if(!user?.id)throw new Error('Sessão inválida.');
      if(booted&&account===user.id)return resume();
      if(booted)throw new Error('A conta mudou. Reabre a aplicação.');
      account=user.id;store=profiles.create(storage,account);resolver=profiles.createDeviceResolver({storage,accountId:account,find,insert,newId,online});booted=true;
      try{store.read();publish();show();await resume();}catch(e){show(options.error(e));}
    }
    function openSwitch(){if(started&&active())ui.switcher(active());}
    function capture(){if(!started||!store)throw new Error('Seleciona um perfil.');return store.capture();}
    return Object.freeze({setup,resume,choose,openSwitch,capture,get active(){return active();},get started(){return started;}});
  }
  if(typeof module==='object'&&module.exports)module.exports={create};else root.qpProfileSession={create};
})(typeof globalThis!=='undefined'?globalThis:this);

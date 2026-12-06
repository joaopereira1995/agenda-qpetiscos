/* ARC-PERF-01 | PASSO 195 | PROT-PERF-01 v0.2, adapted to the four official app themes. */
(function(root){
  'use strict';
  function create({doc,profiles,choose,resume,feedback,error}){
    const $=id=>doc.getElementById(id);
    const form=$('deviceForm'),grid=$('qpProfileInitialGrid'),dialog=$('qpProfileDialog'),switchGrid=$('qpProfileSwitchGrid');
    let pending=false,opener=null,backdropDown=false;
    function draw(target,active){
      target.replaceChildren(...profiles.catalogue.map(p=>{
        const b=doc.createElement('button');b.type='button';b.className='qpProfileChoice';b.dataset.profileId=p.id;b.disabled=pending;
        const selected=p.id===active?.id;
        b.setAttribute('aria-pressed',String(selected));b.setAttribute('aria-label','Selecionar '+p.name+(selected?', perfil ativo':''));
        const img=doc.createElement('img');img.src=p.avatar;img.alt='';img.width=76;img.height=76;img.draggable=false;
        const name=doc.createElement('strong');name.textContent=p.name;b.append(img,name);
        const state=doc.createElement('small');state.className='qpProfileState';state.textContent=selected?'Ativo ✓':'\u00a0';state.setAttribute('aria-hidden','true');b.append(state);
        b.onclick=()=>choose(p.id);return b;
      }));
    }
    function initial(active,message){
      $('loginForm').hidden=true;form.hidden=false;$('login').classList.add('qpProfileSelecting');$('login').hidden=false;doc.querySelector('main').hidden=true;
      draw(grid,active);$('qpProfileRetry').hidden=!active;$('error').textContent=message||'';
    }
    function busy(value){pending=value;for(const b of [...grid.querySelectorAll('button'),...switchGrid.querySelectorAll('button'),$('qpProfileRetry')])b.disabled=value;form.setAttribute('aria-busy',String(value));}
    function header(profile){
      $('headerDevice').textContent=profile.name;const img=$('qpProfileAvatar');img.src=profile.avatar;img.hidden=false;
      $('profileButton').setAttribute('aria-label','Alterar perfil, atual '+profile.name);$('moreProfileName').textContent='Perfil ativo: '+profile.name;
    }
    function switcher(active){
      if(dialog.open)return;
      opener=doc.activeElement;draw(switchGrid,active);$('qpProfileSwitchError').textContent='';dialog.showModal();
      (switchGrid.querySelector('[aria-pressed="true"]')||$('qpProfileClose')).focus({preventScroll:true});
    }
    function closeSwitch(){if(dialog.open)dialog.close();}
    function finish(){form.hidden=true;$('login').classList.remove('qpProfileSelecting');$('error').textContent='';$('login').hidden=true;}
    function switchError(e){$('qpProfileSwitchError').textContent=error(e);}
    function outside(e){const r=dialog.getBoundingClientRect();return e.target===dialog&&(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom);}
    form.onsubmit=e=>e.preventDefault();$('qpProfileRetry').onclick=()=>resume();$('qpProfileClose').onclick=closeSwitch;
    dialog.addEventListener('pointerdown',e=>{backdropDown=outside(e);});
    dialog.addEventListener('click',e=>{if(backdropDown&&outside(e))closeSwitch();backdropDown=false;});
    dialog.addEventListener('close',()=>{if(opener?.isConnected)opener.focus({preventScroll:true});opener=null;});
    return Object.freeze({initial,busy,header,switcher,closeSwitch,finish,switchError,feedback});
  }
  root.qpProfileUI=Object.freeze({create});
})(globalThis);

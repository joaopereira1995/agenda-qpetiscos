// Isolated clients, simulated RPC and storage. No network or restaurant data.
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const src=fs.readFileSync(__dirname+'/../core/orders-ui.js','utf8');
const code=src.match(/const copy=.*?;/)[0]+src.slice(src.indexOf('const sameSession='),src.indexOf('function close(){if(session?.busy'));
let lock=null,row={revision:1,lines:[],notes:''},reads=0;
const releases=[];
const db={
 async rpc(name,p){
  assert.equal(name,'qp_order_edit_lock_v3');
  if(p.p_release){releases.push(p);if(lock===p.p_token)lock=null}
  else if(!lock)lock=p.p_token;
  return {data:{acquired:lock===p.p_token}};
 },
 from(){return this},select(){return this},eq(){return this},
 async maybeSingle(){reads++;return {data:structuredClone(row)}}
};
function client(device){
 const owner=()=> 'demo/'+device, store=new Map();
 const s={device,owner:owner(),token:device+'-session',profile:'a',group:'test',waiting:false};
 const ctx={session:s,db,owner,navigator:{onLine:true},window:{qpActiveProfile:()=>({id:'a'})},
  qpReadOnly:()=>false,render(){},feedback(){},localStorage:{
   getItem:k=>store.get(k)??null,setItem:(k,v)=>store.set(k,v),removeItem:k=>store.delete(k)}};
 vm.runInNewContext(code,ctx);
 return {s,ctx,store,recover:()=>ctx.recover(s),release:()=>ctx.lease(s,true)};
}
(async()=>{
 // Closing the editor while acquisition is in flight must release that token.
 const closing=client('closing');
 Object.assign(closing.s,{lines:[],confirmed:[],notes:'',confirmedNotes:''});
 const request=closing.recover();
 closing.ctx.session=null;
 await request;
 assert.equal(lock,null);
 assert.equal(reads,0);
 assert.equal(releases.at(-1).p_token,closing.s.token);
 assert.equal(releases.at(-1).p_clean,true);
 console.log('PASS | late acquisition after close releases the original token');
 if(process.argv.includes('--late-close-only'))return;
 const a=client('A'),b=client('B');
 await Promise.all([a.recover(),b.recover()]);
 assert(a.s.ready&&b.s.waiting&&!b.s.ready);assert.equal(reads,1);
 a.ctx.edit(a.s,()=>a.s.notes='draft A');
 a.ctx.navigator.onLine=false;a.ctx.lockLost(a.s,'offline');
 lock=null; // simulate expiry on server
 await b.recover();assert(b.s.ready);assert.equal(b.s.notes,'');
 await b.release();assert.equal(releases.at(-1).p_clean,true);
 a.ctx.navigator.onLine=true;await a.recover();
 assert.equal(a.s.notes,'draft A');assert(a.s.ready);
 console.log('PASS | exclusive acquisition, offline draft isolated and recovered');
 await a.release();assert.equal(releases.at(-1).p_clean,false);
 await b.recover();row={...row,revision:2,notes:'remote B'};await b.release();
 await a.recover();assert(a.s.staleDraft&&!a.s.ready);assert.equal(a.s.notes,'remote B');
 assert.equal(JSON.parse([...a.store.values()][0]).notes,'draft A');
 await a.release();assert.equal(releases.at(-1).p_clean,false);
 console.log('PASS | stale draft preserved separately, no clean release');
 const c=client('C');await c.recover();
 c.s.pending={revision:2,id:'request',lines:[],notes:'accepted'};c.ctx.save(c.s);
 row={revision:3,lines:[],notes:'accepted'};await c.recover();
 assert(c.s.ready&&!c.s.pending&&!c.store.size);assert.equal(c.s.notes,'accepted');
 console.log('PASS | lost response reconciled without resubmission');
 c.ctx.localStorage.getItem=()=>{throw Error('storage offline')};
 await c.release();assert.equal(releases.at(-1).p_clean,false);
 console.log('PASS | unavailable storage prevents clean release');
})().catch(e=>{console.error(e);process.exitCode=1});

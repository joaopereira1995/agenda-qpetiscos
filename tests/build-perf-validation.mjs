import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
const target='perf-validation/beta';
await fs.mkdir(target,{recursive:true});
for(const p of ['index.html','assets','core','shared','mobile','desktop']){
 await fs.cp(p,path.join(target,p),{recursive:true});
}
const p=path.join(target,'core/app.js');
let s=await fs.readFile(p,'utf8');
const old=s.match(/const db=window\.supabase\?\.createClient\(qpBeta\?'https:\/\/ooctwbyhlpifmldcbvzi\.supabase\.co':'https:\/\/kyzwmaydwokbfmiskhcg\.supabase\.co',qpBeta\?'([^']+)':'[^']+'/);
assert(old,'Expected TEST/PROD client selector missing');
s=s.replace(old[0],()=> "const db=window.supabase?.createClient('https://ooctwbyhlpifmldcbvzi.supabase.co','"+old[1]+"'");
s=s.replace("const qpWebBeta=!window.QPetiscosNative && /\\/beta(?:\\/|$)/.test(location.pathname);","const qpWebBeta=true;");
assert(s.includes('const qpWebBeta=true;'));
assert(!s.includes('kyzwmaydwokbfmiskhcg'));
await fs.writeFile(p,s);
let html=await fs.readFile(path.join(target,'index.html'),'utf8');
const csp='<meta http-equiv="Content-Security-Policy" content="connect-src \'self\' https://ooctwbyhlpifmldcbvzi.supabase.co wss://ooctwbyhlpifmldcbvzi.supabase.co">';
html=html.replace(/<meta charset="utf-8">/,m=>m+csp);
assert(html.includes(csp));
html=html.replace('<title>Agenda QPetiscos</title>','<title>Agenda QPetiscos | FASE B TEST isolado</title>');
await fs.writeFile(path.join(target,'index.html'),html);
await fs.writeFile(path.join(target,'core/build-info.js'),'window.qpBuildInfo={};\n');
await fs.writeFile('perf-validation/LEIA-ME.txt','Agenda QPetiscos | FASE B TEST isolado\n\nExtrair ZIP para uma pasta exclusiva. Abrir terminal nessa pasta e executar: py -m http.server 8765 --bind 127.0.0.1\nAbrir http://127.0.0.1:8765/beta/ numa janela privada do Chrome.\nNão usar credenciais PROD. O candidato está fixado em TEST e bloqueia ligações a PROD através de CSP.\nSem instalação nem substituição da Beta 3. Ativar edição apenas para registos TEST identificados.\nCommit candidato: '+(process.env.GITHUB_SHA||'local')+'\n');
console.log('TEST-only artifact guard PASS');

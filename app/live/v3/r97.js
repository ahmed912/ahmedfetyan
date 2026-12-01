// Round 97: slow open offline (cache first shell, expired token, weak network, server sign-out)
const {chromium}=require('playwright');const fs=require('fs');const {start}=require('./mocksb.js');
const P='/tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad';
const R='/home/user/ahmedfetyan/app/site',SITE=process.env.BASE?P+'/site_base':R,S=P+'/site',APP=P+'/pickerfix/app',WWW=P+'/sitetest/www';
const ok=(n,c,x)=>{console.log((c?'PASS ':'FAIL ')+n+(x!==undefined&&!c?' '+x:''));if(!c)process.exitCode=1;};
const ERR=/ERR_INTERNET_DISCONNECTED|Failed to fetch|ERR_FAILED|websocket|realtime|net::/i;
const b64=s=>Buffer.from(s).toString('base64url');
const SEED=`(()=>{if(localStorage['sb-auth'])return;const exp=Math.floor(Date.now()/1000)+31536000;const b=s=>btoa(s).replace(/=+$/,'').replace(/\\+/g,'-').replace(/\\//g,'_');
const jwt=b('{"alg":"HS256","typ":"JWT"}')+'.'+b(JSON.stringify({sub:'u1',exp,role:'authenticated'}))+'.x';
localStorage['sb-auth']=JSON.stringify({access_token:jwt,token_type:'bearer',expires_in:3600,expires_at:exp,refresh_token:'r',user:{id:'u1',aud:'authenticated',email:'t@t.t'}});})();`;
const QUOTA="const _s=Storage.prototype.setItem;Storage.prototype.setItem=function(k,v){if(String(v).length>200000)throw new DOMException('quota','QuotaExceededError');return _s.call(this,k,v);};Object.defineProperty(window,'indexedDB',{get(){throw new Error('no idb');}});";
const MOUNT="!!document.getElementById('mNav')||!!document.getElementById('botNav')&&!document.getElementById('login')";
const idbGet=(pg,k)=>pg.evaluate(k=>new Promise(res=>{const r=indexedDB.open('sb-store',1);r.onerror=()=>res(false);r.onupgradeneeded=()=>{};r.onsuccess=()=>{try{const g=r.result.transaction('kv').objectStore('kv').get(k);g.onsuccess=()=>res(!!g.result);g.onerror=()=>res(false);}catch(e){res(false);}};}),k);
const sleep=ms=>new Promise(r=>setTimeout(r,ms));

const BASE=!!process.env.BASE;
(async()=>{
  if(BASE){fs.rmSync(SITE,{recursive:true,force:true});fs.mkdirSync(SITE,{recursive:true});fs.cpSync(S,SITE,{recursive:true});fs.copyFileSync(R+'/boot.prev.js',SITE+'/boot.js');fs.copyFileSync(R+'/sw.prev.js',SITE+'/sw.js');}
  fs.rmSync(P+'/sitetest',{recursive:true,force:true});fs.mkdirSync(WWW,{recursive:true});fs.cpSync(SITE,WWW,{recursive:true});
  fs.copyFileSync(S+'/supabase.js',WWW+'/supabase.js');
  fs.writeFileSync(WWW+'/config.js','window.SB_CONFIG={url:"http://127.0.0.1:8766",key:"test"};');
  for(const f of ['_headers','boot.prev.js','sw.prev.js','boot.js.orig','sw.js.orig'])fs.rmSync(WWW+'/'+f,{force:true});
  const html=fs.readFileSync(APP+'/new.html','utf8');
  const docs=JSON.parse(fs.readFileSync(process.env.MOCKDATA||APP+'/cut/real.json','utf8'));
  const mock=start({site:WWW,html,docs});
  const b=await chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--no-sandbox']});
  const ctx=await b.newContext({viewport:{width:390,height:900}});let pg=await ctx.newPage();pg.errs=[];pg.on('pageerror',e=>pg.errs.push(String(e)));
  await ctx.addInitScript(SEED.replace("if(localStorage['sb-auth'])return;","if(localStorage['sb-auth']||localStorage['noseed'])return;"));
  const noErr=pg=>pg.errs.filter(x=>!ERR.test(x)).length===0;
  const mountedT=async(pg,t)=>{await pg.waitForFunction(MOUNT,null,{timeout:t||30000,polling:100});for(let i=0;i<300;i++){if(await pg.evaluate('!!window.__r2'))return;await sleep(100);}throw new Error('__r2 never defined');};
  const timed=async(t,fresh)=>{const t0=Date.now();if(fresh){await pg.close();pg=await ctx.newPage();pg.errs=[];pg.on('pageerror',e=>pg.errs.push(String(e)));await pg.goto('http://127.0.0.1:8765/');}else await pg.reload();try{await mountedT(pg,t);}catch(e){return 99999;}return Date.now()-t0;};
  const expire=()=>pg.evaluate("(()=>{const a=JSON.parse(localStorage['sb-auth']);a.expires_at=Math.floor(Date.now()/1000)-60;localStorage['sb-auth']=JSON.stringify(a);})()");
  let msA=0,msB=0,msC=0;
  try{
    const V=BASE?'sb-shell-v2':'sb-shell-v3';
    await pg.goto('http://127.0.0.1:8765/');await mountedT(pg);
    await pg.evaluate("navigator.serviceWorker.ready");
    for(let i=0;i<20;i++){if(await pg.evaluate("caches.open('"+V+"').then(c=>c.match('boot.js')).then(Boolean)"))break;await sleep(500);}
    for(let i=0;i<20;i++){if((await idbGet(pg,'app'))&&(await idbGet(pg,'cache')))break;await sleep(500);}
    await pg.waitForTimeout(2000);
    await ctx.setOffline(true);await pg.reload();await mountedT(pg,70000); // first offline navigation in this Chrome build stalls about 26 s for any shell, so prime it; A then measures a fresh open
    msA=await timed(40000,true);
    await expire();msB=await timed(40000);
    await ctx.setOffline(false);mock.hang=true;msC=await timed(40000);mock.hang=false;
    console.log('MS A='+msA+' B='+msB+' C='+msC);
    if(!BASE){
      ok('A offline valid token <1500',msA<1500,msA);ok('B offline expired token <1500',msB<1500,msB);ok('C weak network <2000',msC<2000,msC);
      ok('__sbBootMs number',await pg.evaluate("typeof window.__sbBootMs==='number'"));
      ok('sb-boot-ms stored',await pg.evaluate("JSON.parse(localStorage['sb-boot-ms']||'[]').length>=1"));
      // D server sign-out
      await pg.goto('http://127.0.0.1:8765/');await mountedT(pg);
      await pg.evaluate("localStorage['sb-auth']=JSON.stringify({access_token:'x.y.z',token_type:'bearer',expires_in:3600,expires_at:Math.floor(Date.now()/1000)-60,refresh_token:'r',user:{id:'u1',aud:'authenticated',email:'t@t.t'}});localStorage.noseed='1'");mock.badRefresh=true;await pg.reload();
      let seen=false;try{await pg.waitForSelector('#sbReauth',{state:'visible',timeout:5000});seen=true;}catch(e){}
      ok('D reauth bar visible',seen);
      if(seen)await pg.evaluate("localStorage.setItem('sb-outbox',JSON.stringify([{op:'set',path:'gym/r97',body:{a:1}}]));document.getElementById('sbReauth').click()");
      let lg=false;try{await pg.waitForFunction("(()=>{const l=document.getElementById('login');return !!l&&!l.hidden&&l.offsetParent!==null;})()",null,{timeout:8000});lg=true;}catch(e){}
      if(!lg)console.log('DBG',await pg.evaluate("location.href+' | '+(document.getElementById('login')?document.getElementById('login').outerHTML.slice(0,120):'nologin')+' | '+document.body.innerHTML.length"));
      ok('D login visible',lg);
      ok('D outbox kept',await pg.evaluate("(localStorage.getItem('sb-outbox')||'').includes('gym/r97')"));
      mock.badRefresh=false;
      ok('no errors',noErr(pg),JSON.stringify(pg.errs.slice(0,3)));
    }
  }catch(e){console.log('FAIL exception '+e.message);process.exitCode=1;}
  await b.close();mock.close();
})();

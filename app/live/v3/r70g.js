// Round 70g smoke: built html, stubbed window.supabase, no network. 19 Dec routine in Gym (idx 12 to 15).
const {chromium}=require('playwright');
const HTML=process.env.BUILT||'/home/user/ahmedfetyan/app/built-new.html';
const fs=require('fs');const src=fs.readFileSync(HTML,'utf8');
const ok=(n,c,x)=>{console.log((c?'PASS ':'FAIL ')+n+(x!==undefined&&!c?' '+x:''));if(!c)process.exitCode=1;};
const L1=['بنش بريس مستوي','سحب علوي لاتس واسع','شيست علوي ماشين','سحب أرضي هامر','كتف جانبي كابل'],A1=['بنش دمبل','عقلة','دمبل مايل لفوق','سحب أرضي كابل','كتف جانبي دمبل'];
const L3=['دمبل مايل لفوق','سحب أرضي كابل','تفتيح فراشة','سحب علوي ضيق','كتف جانبي دمبل'],A3=['شيست علوي ماشين','سحب أرضي هامر','تفتيح كابل','سحب علوي واسع','كتف جانبي كابل'];
// Day 2 and 4: his current leg slots (GYM[8] / GYM[10], first ex of each) then the routine arms
const L2=['جهاز تبعيد الفخذ','ليج برس','رومانيان ديدلفت بالدامبل','سبليت سكوات ثابت بالدامبل','هيب ثرست','برتشر كيرل بالدامبل','تراي بالحبل ووشك للجهاز'];
const L4=['جهاز تبعيد الفخذ','سكوات بالدامبل لحد البنش','ليج كيرل ماشين','جهاز تقريب الفخذ','هيب ثرست','باي بالبار ومسكة معكوسة','تراي متوازي'];
const ARMA2=['باي كابل','تراي بالبار كابل'],ARMA4=['باي شاكوش دمبل','تراي ماشين'];
(async()=>{const b=await chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--no-sandbox']});
for(const w of [390,1300]){console.log('== width',w);
 const ctx=await b.newContext({viewport:{width:w,height:900}});const pg=await ctx.newPage();const errs=[];
 pg.on('pageerror',e=>errs.push(String(e)));
 await pg.addInitScript("window.supabase={createClient:()=>({from:()=>({select:()=>({eq:()=>({eq:()=>({maybeSingle:async()=>({data:null,error:null})})})})}),rpc:async()=>({data:null,error:null}),auth:{getSession:async()=>({data:{session:null}})}})};");
 await pg.route('**/*',r=>/^https?:/.test(r.request().url())?r.abort():r.continue());
 await pg.setContent('<meta charset="utf-8">'+src,{waitUntil:'domcontentloaded'});await pg.waitForTimeout(2500);
 const ev=s=>pg.evaluate(s);
 const nav=await ev("[...document.querySelectorAll('#botNav button,#botNav a')].map(x=>x.textContent.trim()).join(',')");
 ok('nav Timer/Projects/Gym/Finance',['Timer','Projects','Gym','Finance'].every(t=>nav.includes(t)),nav);
 const go=async t=>{await ev(`[...document.querySelectorAll('${w<800?'#botNav':'.topnav'} button,${w<800?'#botNav':'.topnav'} a')].find(x=>x.textContent.trim().startsWith('${t}')).click()`);await pg.waitForTimeout(700);};
 await go('Timer');ok('Timer page renders',await ev("[...document.querySelectorAll('.page')].some(p=>p.offsetParent!==null&&p.innerText.trim().length>0)"));
 await go('Finance');ok('Finance page renders',await ev("(()=>{const f=document.getElementById('finBody');return !!f&&f.offsetParent!==null&&f.innerText.trim().length>0;})()"));
 await go('Gym');ok('gymView visible',await pg.isVisible('#gymView'));
 await ev("__g5.open()");await pg.waitForTimeout(800);
 ok('4 day tabs',await ev("[...document.querySelectorAll('#gymBody .g5-week button')].map(x=>x.textContent).join('|')")==='اليوم ١|اليوم ٢|اليوم ٣|اليوم ٤');
 ok('idx 12..15, history days 7..10 intact',await ev("JSON.stringify(__g5.idx)")==='[12,13,14,15]'&&await ev("__g5.gym().length===16&&__g5.gym()[7].t==='السبت'&&__g5.gym()[10].t==='الجمعة'"));
 const W=[[L1,A1],[L2,[null,null,null,null,null,...ARMA2]],[L3,A3],[L4,[null,null,null,null,null,...ARMA4]]];
 for(let k=0;k<4;k++){await ev(`document.querySelector('#gymBody .g5-week button[data-pos="${k}"]').click()`);await pg.waitForTimeout(400);
  const rows=await ev("[...document.querySelectorAll('#gymBody .g5-list .g5-row .g5-name b')].map(x=>x.textContent)");
  ok('day '+(k+1)+' rows '+W[k][0].length,JSON.stringify(rows)===JSON.stringify(W[k][0]),JSON.stringify(rows));
  const alts=await ev(`__g5.gym()[${12+k}].sl.map(s=>s.ex[1]&&s.ex[1].ar)`);
  W[k][1].forEach((a,i)=>{if(a)ok('day '+(k+1)+' alt '+i,alts[i]===a,alts[i]);else ok('day '+(k+1)+' alt '+i+' exists',!!alts[i]);});
  if(k===0||k===2)ok('day '+(k+1)+' 3 sets, rest, form link',await ev(`__g5.gym()[${12+k}].sl.every(s=>s.s===3&&/ · راحة /.test(s.r)&&/youtube\\.com\\/results/.test(s.ex[0].url))`));
  if(k===1||k===3)ok('day '+(k+1)+' legs reuse his ex objects',await ev(`__g5.gym()[${12+k}].sl.slice(0,5).every((s,i)=>s===__g5.gym()[${k===1?8:10}].sl[i])`));}
 ok('no page errors',errs.length===0,JSON.stringify(errs.slice(0,3)));await ctx.close();}
await b.close();})();

// Round 69b: four pages (Timer, Projects, Gym, Finance) + Settings, timer sessions, tl_add sync, projects list
const {openp,run,shot}=require('./h.js');const {load}=require('./dmlib.js');
const ok=(n,c,x)=>{console.log((c?'PASS ':'FAIL ')+n+(x!==undefined&&!c?' '+x:''));if(!c)process.exitCode=1;};
const seed=()=>{const d=load();Object.assign(d.tasks,{bk_t1:{title:'Test bucket',bucket:true,bStart:'2026-12-01',bEnd:'2026-12-20',bState:'active',bColor:'#2563EB',order:1},bk_k1:{title:'k one',parent:'bk_t1',done:true,order:1},bk_k2:{title:'k two',parent:'bk_t1',done:false,order:2}});return JSON.stringify(d);};
const real=seed();
run(async b=>{for(const [w,o] of [[390,{m33:true}],[390,{}],[1300,{}]]){console.log('== width',w,JSON.stringify(o));
  const pg=await openp(b,w,{when:'2026-12-10T10:00:00',sb:true,real,...o});
  await pg.evaluate("window.__tl=[];window.__sb.rpc=async(n,a)=>{if(window.__tlFail)return {data:null,error:{message:'x'}};window.__tl.push([n,a]);return {data:null,error:null};}");
  const R=ms=>pg.clock.runFor(ms);
  const go=p=>pg.evaluate(`__p4.setPage('${p}')`).then(()=>R(400));
  const ev=s=>pg.evaluate(s);
  const txt=s=>pg.evaluate(`(document.querySelector(${JSON.stringify(s)})||{}).textContent||''`).then(t=>t.trim());
  const cnt=s=>pg.evaluate(`document.querySelectorAll(${JSON.stringify(s)}).length`);
  const J=JSON.stringify;
  // 1
  ok('1 default page timer',await ev("__p4.page()")==='timer'&&await pg.isVisible('.page[data-page="timer"]'));
  // 2
  if(w===1300){const t=await ev("[...document.querySelectorAll('#pageTabs .ptab .tname')].map(e=>e.textContent.trim())");
    ok('2 tabs',J(t)===J(["Timer","Projects","Gym","Finance","Settings"]),J(t));}
  else{ok('2 mNav 4 tabs',await cnt('#mNav .m-tab')===4);
    const t=await ev("[...document.querySelectorAll('#mNav .m-tab')].map(e=>e.innerText.trim())");
    ok('2 mNav names',J(t)===J(["Timer","Projects","Gym","Finance"]),J(t));}
  // 3
  for(const p of ['today','progress','health','time','sounds','brain','wins','linkedin','roadmap']){await go(p);ok('3 alias '+p,await ev("__p4.page()")==='timer');}
  // 4
  const bt=await ev("[...document.querySelectorAll('#t67 button')].map(e=>e.textContent)");
  ok('4 no Delete/Remove/Edit',!bt.some(t=>/Delete|Remove|Edit/.test(t)),J(bt));
  // 5
  await pg.fill('#t67What','Write case study');
  await pg.click('#t67Areas .t67-chip:has-text("Brand")');
  await pg.click('#t67Mins .t67-chip >> nth=0');
  await pg.click('#t67Go');await R(200);
  ok('5 run visible',await pg.isVisible('#t67Run'));
  ok('5 clock 25:00',await txt('#t67Clock')==='25:00',await txt('#t67Clock'));
  ok('5 setup hidden',!await pg.isVisible('#t67Setup'));
  // 6
  await R(60000);{const c=await txt('#t67Clock');ok('6 clock 24:00',c==='24:00'||c==='24:01',c);}
  // 7
  await go('gym');await R(5000);await go('timer');
  ok('7 session survives',await pg.isVisible('#t67Run'));
  // 8
  await R(25*60000);
  ok('8 fin visible',await pg.isVisible('#t67Fin'));
  ok("8 Time's up",(await txt('#t67FinT')).startsWith("Time's up."),await txt('#t67FinT'));
  // 9
  await pg.fill('#t67Done','Draft done');await pg.click('#t67Save');await R(500);
  const tl=await ev("window.__tl");
  const row=tl[0]&&tl[0][1]&&tl[0][1].p_rows&&tl[0][1].p_rows[0]||{};
  ok('9 one tl_add',tl.length===1&&tl[0][0]==='tl_add',J(tl).slice(0,200));
  ok('9 row fields',row.minutes===25&&row.area==='Brand'&&row.what==='Write case study'&&row.done==='Draft done'&&typeof row.start_ms==='number'&&typeof row.id==='string',J(row));
  // 10
  ok('10 list 1',await cnt('#t67List li.t67-li')===1);
  const lt=await txt('#t67List li.t67-li');
  ok('10 list text',lt.includes('Write case study')&&lt.includes('25 min'),lt);
  ok('10 today 0.4',await txt('#t67Today')==='0.4',await txt('#t67Today'));
  ok('10 week 0.4',await txt('#t67Week')==='0.4',await txt('#t67Week'));
  ok('10 synced',await ev("__t67.entries()[0].synced===true"));
  // 11
  await ev("window.__tlFail=true");
  await pg.fill('#t67What','Second');
  await pg.click('#t67Mins .t67-chip >> nth=1');
  await pg.click('#t67Go');await R(10*60000);
  await pg.click('#t67Stop');await R(200);
  ok('11 Ended.',(await txt('#t67FinT')).startsWith('Ended.'),await txt('#t67FinT'));
  await pg.click('#t67Save');await R(500);
  ok('11 entry 10 min unsynced',await ev("__t67.entries()[1].minutes===10&&__t67.entries()[1].synced===false"));
  ok('11 unsync li 1',await cnt('#t67List li.unsync')===1);
  ok('11 today 0.6',await txt('#t67Today')==='0.6',await txt('#t67Today'));
  // 12
  await ev("window.__tlFail=false");
  await ev("document.getElementById('t67SyncBox').open=true");
  await pg.click('#t67SyncNow');await R(500);
  ok('12 all synced',await ev("__t67.entries().every(e=>e.synced)"));
  ok('12 sync text',await txt('#t67Sync')==='All saved. The sheet updates by itself.',await txt('#t67Sync'));
  // 13
  const before=await ev("JSON.stringify(window.__data.tasks)");
  await go('projects');
  const nb=await ev("Object.values(__data.tasks).filter(t=>t&&t.bucket&&!t.archived).length");
  ok('13 row count',await cnt('#p67Proj .p67-row')===nb,nb+' vs '+await cnt('#p67Proj .p67-row'));
  ok('13 prog 1 of 2',await txt('[data-bk="bk_t1"] .p67-prog')==='1 of 2',await txt('[data-bk="bk_t1"] .p67-prog'));
  ok('13 bar 50%',await ev("document.querySelector('[data-bk=\"bk_t1\"] .p67-bar i').style.width")==='50%');
  const dt=await txt('[data-bk="bk_t1"] .p67-dates');
  ok('13 dates',dt.includes('Dec')&&dt.includes(' to '),dt);
  ok('13 bucketSec hidden',!await pg.isVisible('#bucketSec'));
  ok('13 no sprint text',!await ev("/Sprint|Waterfall|Capacity|Outside sprints/.test(document.querySelector('.page[data-page=\"projects\"]').innerText)"));
  // 14
  await pg.click('[data-bk="bk_t1"]');await R(400);
  ok('14 Edit bucket',await txt('.ps-sheet h2')==='Edit bucket',await txt('.ps-sheet h2'));
  await pg.click('.ps-sh-x');await R(400);
  ok('14 tasks unchanged',await ev("JSON.stringify(__data.tasks)")===before);
  // 15
  await go('gym');ok('15 gymView',await pg.isVisible('#gymView'));
  await go('finance');ok('15 finBody',await pg.isVisible('#finBody'));
  // 16
  if(w===390){
    ok('16 m33Bar hidden',!await pg.isVisible('#m33Bar'));
    ok('16 pomoFab hidden',!await pg.isVisible('#pomoFab'));
    ok('16 focus ib hidden',!await pg.isVisible('.m-ib[aria-label="Focus timer"]'));
    await pg.click('.m-acts .m-ib:last-child');await R(400);
    ok('16 settings page',await ev("__p4.page()")==='settings');
    ok('16 m33Row hidden',!await pg.isVisible('#m33Row'));
  }
  // 17
  if(w===1300){await go('timer');ok('17 workView .top hidden',!await pg.isVisible('#workView .top'));}
  // 18
  const suf=(w===390&&o.m33)?'m33':String(w);
  await go('timer');await shot(pg,'four_timer_'+suf,true);
  await go('projects');await shot(pg,'four_proj_'+suf,true);
  // 19
  ok('19 no errors',pg.errs.filter(x=>!x.includes('ERR_FAILED')).length===0,J(pg.errs.slice(0,3)));
  await pg.context().close();}
});

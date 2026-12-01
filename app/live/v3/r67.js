// Round 67: 4-day order (Sat, Wed, Thu, Fri) by weekday, rest-day pick, optional day 11 stays off the strip
const {openp,run}=require('./h.js');const {load}=require('./dmlib.js');
const ok=(n,c,x)=>{console.log((c?'PASS ':'FAIL ')+n+(x!==undefined&&!c?' '+x:''));if(!c)process.exitCode=1;};
const ts=s=>Date.parse(s);
const x21={v:1,date:'2026-11-21',day:7,title:'t',ex:{0:{ar:'a',en:'a'},1:{ar:'b',en:'b'},2:{ar:'c',en:'c'},3:{ar:'d',en:'d'},4:{ar:'e',en:'e'},5:{ar:'f',en:'f'},6:{ar:'g',en:'g'}},at:ts('2026-11-21T18:00:00')};
const seed=g=>{const d=load();d.gym=g;return JSON.stringify(d);};
const J=(pg,e)=>pg.evaluate(`JSON.stringify(${e})`);
run(async b=>{for(const w of [390,1300]){console.log('== width',w);
  const open=async(when,g)=>{const pg=await openp(b,w,{when,sb:true,real:seed(g)});await pg.evaluate("__g5.open()");await pg.clock.runFor(800);await pg.waitForTimeout(200);return pg;};
  let pg=await open('2026-11-25T10:00:00',{});
  ok('map is 7..10',await J(pg,"__g5.map('2026-11-25')")==='[7,8,9,10]');
  ok('posOf',await pg.evaluate("__g5.posOf(7)===0&&__g5.posOf(10)===3&&__g5.posOf(0)===-1&&__g5.posOf(11)===-1"));
  ok('Wednesday is pos 1',await pg.evaluate("__g5.def()===8"));
  ok('week strip names',await pg.evaluate("JSON.stringify([...document.querySelectorAll('.g5-week button')].map(b=>b.textContent))")==='["السبت","الأربع","الخميس","الجمعة"]');
  ok('day 11 exists, not on strip',await pg.evaluate("window.__g4&&JSON.parse(__g4.export()).GYM.length===12&&document.querySelectorAll('.g5-week button').length===4"));
  ok('no errors p1',pg.errs.filter(x=>!x.includes('ERR_FAILED')).length===0);await pg.context().close();
  pg=await open('2026-11-24T10:00:00',{'x_2026-11-21':x21});
  ok('Tuesday rest: first not done is pos 1',await pg.evaluate("__g5.next('2026-11-24')===1"));
  ok('no errors p2',pg.errs.filter(x=>!x.includes('ERR_FAILED')).length===0);await pg.context().close();
  pg=await open('2026-11-28T10:00:00',{'x_2026-11-21':x21});
  ok('new week resets to pos 0',await pg.evaluate("__g5.next('2026-11-28')===0"));
  ok('Today mini says Upper A',await pg.evaluate("__g5.mini().includes('جزء علوي أ')"));
  ok('no errors p3',pg.errs.filter(x=>!x.includes('ERR_FAILED')).length===0);await pg.context().close();}
});

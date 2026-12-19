// Round 67: Day 1 to 4 cycle (not weekday): names, next-after-last across weeks, done ticked, cycle completes then Day 1, reset
const {openp,run}=require('./h.js');const {load}=require('./dmlib.js');
const ok=(n,c,x)=>{console.log((c?'PASS ':'FAIL ')+n+(x!==undefined&&!c?' '+x:''));if(!c)process.exitCode=1;};
const ts=s=>Date.parse(s);
const ex7={};for(let i=0;i<7;i++)ex7[i]={ar:'a',en:'a'};
const X=(date,day,n)=>{const ex={};for(let i=0;i<n;i++)ex[i]={ar:'a',en:'a'};return {v:1,date,day,title:'t',ex,at:ts(date+'T18:00:00')};};
const full=(date,day)=>X(date,day,[5,5,5,5][day-12]);
const seed=g=>{const d=load();d.gym=g;return JSON.stringify(d);};
const J=(pg,e)=>pg.evaluate(`JSON.stringify(${e})`);
run(async b=>{for(const w of [390,1300]){console.log('== width',w);
  const open=async(when,g)=>{const pg=await openp(b,w,{when,sb:true,real:seed(g)});await pg.evaluate("__g5.open()");await pg.clock.runFor(800);await pg.waitForTimeout(200);return pg;};
  const clean=pg=>pg.errs.filter(x=>!x.includes('ERR_FAILED')).length===0;
  let pg=await open('2026-11-25T10:00:00',{});
  ok('map is 12..15',await J(pg,"__g5.map('2026-11-25')")==='[12,13,14,15]');
  ok('no history: Day 1',await pg.evaluate("__g5.next('2026-11-25')===0&&__g5.def()===12"));
  ok('strip names',await J(pg,"[...document.querySelectorAll('.g5-week button')].map(b=>b.textContent)")==='["اليوم 1","اليوم 2","اليوم 3","اليوم 4"]');
  ok('no rest chip',await pg.evaluate("!document.querySelector('.g4-rest')"));
  ok('reset button present',await pg.evaluate("!!document.querySelector('.g6-reset')&&document.querySelector('.g6-reset').textContent==='ابدأ من اليوم 1'"));
  ok('no errors p1',clean(pg));await pg.context().close();
  // last done Day 2 on Sat 21 Nov, open Tue 24: Day 3
  pg=await open('2026-11-24T10:00:00',{'x_2026-11-21':full('2026-11-21',13)});
  ok('Day 2 last, Tue shows Day 3',await pg.evaluate("__g5.next('2026-11-24')===2&&__g5.def()===14"));
  ok('Day 2 ticked',await J(pg,"__g5.week('2026-11-24').map(o=>o.state)")==='["none","done","none","none"]');
  ok('Today mini says Day 3',await pg.evaluate("__g5.mini().includes('اليوم 3')"));
  ok('no errors p2',clean(pg));await pg.context().close();
  // next across weeks, wrap: last Day 4
  pg=await open('2026-12-05T10:00:00',{'x_2026-11-21':full('2026-11-21',14),'x_2026-11-28':full('2026-11-28',15)});
  ok('Day 4 last, next wraps to Day 1',await pg.evaluate("__g5.next('2026-12-05')===0"));
  ok('done ticked, rest not',await J(pg,"__g5.week('2026-12-05').map(o=>o.state)")==='["none","none","done","done"]');
  await pg.context().close();
  // cycle completes then Day 1
  pg=await open('2026-12-05T10:00:00',{'x_2026-11-14':full('2026-11-14',12),'x_2026-11-17':full('2026-11-17',13),'x_2026-11-21':full('2026-11-21',14),'x_2026-11-28':full('2026-11-28',15)});
  ok('complete cycle: Day 1, all done',await pg.evaluate("__g5.next('2026-12-05')===0")&&await J(pg,"__g5.week('2026-12-05').map(o=>o.state)")==='["done","done","done","done"]');
  await pg.context().close();
  // after complete, next session starts a new cycle
  pg=await open('2026-12-08T10:00:00',{'x_2026-11-14':full('2026-11-14',12),'x_2026-11-17':full('2026-11-17',13),'x_2026-11-21':full('2026-11-21',14),'x_2026-11-28':full('2026-11-28',15),'x_2026-12-05':full('2026-12-05',12)});
  ok('new cycle: only Day 1 done, next Day 2',await J(pg,"__g5.week('2026-12-08').map(o=>o.state)")==='["done","none","none","none"]'&&await pg.evaluate("__g5.next('2026-12-08')===1"));
  await pg.context().close();
  // reset
  pg=await open('2026-11-24T10:00:00',{'x_2026-11-21':full('2026-11-21',13)});
  await pg.evaluate("document.querySelector('.g6-reset').click()");await pg.clock.runFor(500);
  ok('reset makes Day 1 next',await pg.evaluate("__g5.next('2026-11-24')===0&&document.querySelector('.g5-week button.cur').dataset.pos==='0'"));
  ok('reset clears ticks',await J(pg,"__g5.week('2026-11-24').map(o=>o.state)")==='["none","none","none","none"]');
  ok('no errors p6',clean(pg));await pg.context().close();}
});

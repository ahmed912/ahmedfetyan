// r66 gym: Day 1 to 4 cycle (not weekday). Names, cycle state, next-after-last, reset.
[7,8,9,10].forEach((i,n)=>{if(GYM[i])GYM[i].t="اليوم "+(n+1);});
function g6Cycle(d){
  const from=Number((gDocs().cycle||{}).from)||0,ss=gSessions().filter(s=>s.date<=d&&s.start>=from&&G4_IDX.indexOf(s.day)>=0).sort((a,b)=>a.start-b.start);
  let recs=[null,null,null,null],done=[false,false,false,false],last=-1;
  for(const s of ss){const p=g5PosOf(s.day);if(done.every(Boolean)){recs=[null,null,null,null];done=[false,false,false,false];}
    recs[p]=s;done[p]=!s.ticks||s.sets>=s.planned;last=p;}
  return {recs,done,last};}
g5Week=function(d){const c=g6Cycle(d);return [0,1,2,3].map(pos=>{const rec=c.recs[pos];return {pos,idx:G4_IDX[pos],rec,state:!rec?"none":c.done[pos]?"done":"part"};});};
g5Next=function(d){const x=g5Doc(d);if(g5N(x)&&g5PosOf(x.day)>=0)return g5PosOf(x.day);
  const c=g6Cycle(d);if(c.last<0||c.done.every(Boolean))return 0;
  for(let k=1;k<=4;k++){const p=(c.last+k)%4;if(!c.done[p])return p;}return 0;};
{const _gq=gQuests;gQuests=function(d){const q=_gq(d);const t=q.find(x=>x.k==="train");if(t){t.t="خلّص تمرين اليوم";t.done=gSessions().some(s=>s.date===d);}return q;};}
function g6Reset(){const old=gDocs().cycle||null;gSet("cycle",{from:Date.now()});g5Pos=0;
  v3undoToast("ابدأ من اليوم 1",()=>{gSet("cycle",old||{from:0});g5Pos=null;renderGym();});renderGym();}
{const _gt=gToday;gToday=function(){const out=_gt();try{
  out.forEach(n=>{if(n&&n.querySelector){const c=n.querySelector(".g4-rest");if(c)c.remove();}});
  const i=out.findIndex(n=>n&&n.classList&&n.classList.contains("g5-week"));
  if(i>=0)out.splice(i+1,0,el("button",{type:"button",class:"mini g6-reset",text:"ابدأ من اليوم 1",onclick:g6Reset}));
  }catch(e){console.warn(e);}return out;};}
if(window.__g5)Object.assign(window.__g5,{map:g5Map,posOf:g5PosOf,next:g5Next,week:d=>g5Week(d).map(o=>({pos:o.pos,idx:o.idx,state:o.state})),reset:g6Reset});
if(window.__g4)window.__g4.next=d=>g5Next(d);

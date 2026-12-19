// r68 gym rhythm: Day 1, Day 2, Rest, Day 3, Day 4, Rest. Same exercises, cardio goal on rest days. No data writes.
GYM[7].sl[2]=GYM[0].sl[2];
[7,8,9,10].forEach(i=>{if(GYM[i]&&GYM[i].g.indexOf("مشي في أيام الراحة")<0)GYM[i].g+=" · مشي في أيام الراحة";});
{const _gt=gToday;gToday=function(){const out=_gt();try{
  const c=g6Cycle(iso(new Date()));
  const wk=out.findIndex(n=>n&&n.classList&&n.classList.contains("g5-week"));
  if(wk>=0)out.splice(wk+1,0,el("div",{class:"g68-rhythm",text:"اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · راحة"}));
  if((c.last===1||c.last===3)&&c.done[c.last]){
    const li=out.findIndex(n=>n&&n.classList&&n.classList.contains("g5-list"));
    if(li>=0)out.splice(li,0,el("div",{class:"g68-rest",text:"راحة: مشي ٣٠ لـ ٤٥ دقيقة"}));}
  }catch(e){console.warn(e);}return out;};}
if(window.__g5)Object.assign(window.__g5,{idx:G4_IDX.slice(),gym:()=>GYM,stubSess:f=>{gSessions=f;renderGym();}});

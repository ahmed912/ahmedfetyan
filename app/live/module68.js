// r68 gym rhythm: Day 1, Day 2, Rest, Day 3, Day 4, Rest. Same exercises, cardio goal on rest days. No data writes.
GYM[7].sl[2]=GYM[0].sl[2];
[7,8,9,10].forEach(i=>{if(GYM[i]&&GYM[i].g.indexOf("مشي في أيام الراحة")<0)GYM[i].g+=" · مشي في أيام الراحة";});
G4_KCAL[0]=2200;G4_KCAL[1]=2250;
const G68_MEALS=[["٥:١٥ ص","بعد الفجر","٣ بيضات كاملة"],["٨:٠٠ ص","استراحة الشغل","٥٠ جم شوفان + تفاحة"],["١٢:٠٠ م","الغدا","٢٠٠ جم فراخ (وزن نيء) أو سمك + ٢٠٠ جم رز أو بطاطس + سلطة كبيرة + معلقة زيت زيتون"],["٥:٤٥ م","بعد الجيم","١٥٠ جم بطاطس مسلوقة + ٣ بيضات"],["٨:٣٠ م","العشا","١٥٠ جم قريش + خضار + ١٥٠ جم سمك"],["١٠:٣٠ م","قبل النوم","١٠٠ جم قريش + موزة أو تفاحة + ٢٥ جم لوز أو عين جمل"]];
const G68_RULES=["البيض كامل دايمًا، اسلق لـ ٣ أو ٤ أيام","الفراخ أقصى حاجة ٢٠٠ جم في اليوم","القريش حوالي ٢٥٠ جم في اليوم","أيام الراحة: من غير بطاطس بعد الجيم، والبيض زي ما هو","لو اتأخرت من الجيم: ادمج بعد الجيم والعشا في ٣ بيضات + ١٠٠ جم بطاطس + ١٠٠ جم قريش"];
function g68Diet(){return el("details",{class:"g-rules g68-diet"},el("summary",{text:"خطة الأكل"}),el("ul",{class:"g68-meals"},...G68_MEALS.slice(0,3).map(m=>el("li",{},el("b",{text:m[0]}),el("span",{text:m[1]+": "+m[2]}))),el("li",{},el("b",{text:"٤:١٥ م"}),el("span",{text:"الجيم"})),...G68_MEALS.slice(3).map(m=>el("li",{},el("b",{text:m[0]}),el("span",{text:m[1]+": "+m[2]})))),el("ul",{class:"g68-dr"},...G68_RULES.map(r=>el("li",{text:r}))));}
{const _gt=gToday;gToday=function(){const out=_gt();try{
  const c=g6Cycle(iso(new Date()));
  const tg=out.findIndex(n=>n&&n.querySelector&&n.querySelector(".g4-target"));
  if(tg>=0)out.splice(tg+1,0,g68Diet());
  const wk=out.findIndex(n=>n&&n.classList&&n.classList.contains("g5-week"));
  if(wk>=0)out.splice(wk+1,0,el("div",{class:"g68-rhythm",text:"اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · راحة"}));
  if((c.last===1||c.last===3)&&c.done[c.last]){
    const li=out.findIndex(n=>n&&n.classList&&n.classList.contains("g5-list"));
    if(li>=0)out.splice(li,0,el("div",{class:"g68-rest"},el("div",{text:"راحة: مشي ٣٠ لـ ٤٥ دقيقة"}),el("div",{class:"g68-potato",text:"النهارده: من غير بطاطس بعد الجيم، والبيض زي ما هو"})));}
  }catch(e){console.warn(e);}return out;};}
if(window.__g5)Object.assign(window.__g5,{idx:G4_IDX.slice(),gym:()=>GYM,stubSess:f=>{gSessions=f;renderGym();}});

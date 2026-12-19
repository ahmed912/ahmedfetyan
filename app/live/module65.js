// r65 gym: 4 day upper/lower split (Sat, Wed, Thu, Fri), food target line. Old days 0-6 kept for history.
const G4_IDX=[12,13,14,15], G4_DOW=[6,3,4,5], G4_PROT=190, G4_KCAL=[2400,2500];
if(GYM.length===7)GYM.push(
  {t:"السبت",f:"جزء علوي أ",g:"صدر وضهر وكتف، وباي وتراي",sl:[GYM[0].sl[0],GYM[1].sl[0],GYM[0].sl[1],GYM[1].sl[1],GYM[0].sl[3],GYM[1].sl[3],GYM[0].sl[4]]},
  {t:"الأربع",f:"جزء سفلي أ",g:"تأهيل الركبة والورك، وبناء المؤخرة والفخذ",sl:[GYM[2].sl[0],GYM[2].sl[1],GYM[2].sl[2],GYM[2].sl[3],GYM[2].sl[4],GYM[1].sl[4]]},
  {t:"الخميس",f:"جزء علوي ب",g:"صدر علوي، سمك الضهر، كتف خلفي، باي وتراي",sl:[GYM[3].sl[0],GYM[4].sl[0],GYM[3].sl[2],GYM[4].sl[1],GYM[1].sl[2],GYM[4].sl[3],GYM[3].sl[4]]},
  {t:"الجمعة",f:"جزء سفلي ب",g:"الورك والفخذ من برا ومن جوه، وثبات الجذع",sl:[GYM[5].sl[0],GYM[5].sl[1],GYM[5].sl[2],GYM[5].sl[3],GYM[2].sl[4],GYM[5].sl[4]]});
// optional 5th day (index 11): never on the week strip, never auto-selected, for a rest day
if(GYM.length===11)GYM.push({t:"إضافي",f:"يوم إضافي (اختياري)",g:"كتف وذراع وبطن، في يوم راحة لو عندك طاقة",sl:[GYM[3].sl[3],GYM[1].sl[2],GYM[1].sl[3],GYM[0].sl[4],GYM[4].sl[4],GYM[5].sl[4]]});
const g4OldPos=g5PosOf;
g5Map=function(d){return G4_IDX.slice();};
g5PosOf=function(idx){return G4_IDX.indexOf(idx);};
g5Week=function(d){const ws=weekStart(d),we=addDays(ws,6),ss=gSessions().filter(s=>s.date>=ws&&s.date<=we);return [0,1,2,3].map(pos=>{const rec=ss.find(s=>g5PosOf(s.day)===pos)||null;return {pos,idx:G4_IDX[pos],rec,state:!rec?"none":!rec.ticks?"done":(rec.sets>=rec.planned?"done":"part")};});};
g5Next=function(d){const x=g5Doc(d);if(g5N(x)&&g5PosOf(x.day)>=0)return g5PosOf(x.day);const p=G4_DOW.indexOf(parse(d).getDay());if(p>=0)return p;const w=g5Week(d);const i=w.findIndex(o=>o.state!=="done");return i<0?0:i;};
function g5Tick(pos,slot){const d=iso(new Date()),k="x_"+d,idx=g5Map(d)[pos],cur=g5Doc(d);
  if(g5N(cur)&&cur.day!==idx){toast("النهارده متسجل "+(GYM[cur.day]?GYM[cur.day].f:""));return null;}
  const ex={...((cur&&cur.ex)||{})},key=String(slot),alt=gAltIdx(idx,slot),e=GYM[idx].sl[slot].ex[alt];
  if(ex[key])delete ex[key];else ex[key]={at:Date.now(),ar:e.ar,en:e.en,alt};
  const doc={...(cur||{}),v:1,date:d,day:idx,title:GYM[idx].f,ex,at:(cur&&cur.at)||Date.now(),upd:Date.now()};
  state.gym={...state.gym,[k]:doc};g5Pend={k,doc};window.__g5quiet=Date.now()+1500;clearTimeout(g5T);g5T=setTimeout(g5Flush,400);
  const L=log(d),has=Object.keys(ex).length>0,hasS=gSessions().some(s=>s.date===d&&!s.ticks);
  if(has&&!L.gym){state.logs[d]={...L,date:d,gym:true};queueSave(d,300);}else if(!has&&L.gym&&!hasS){state.logs[d]={...L,date:d,gym:false};queueSave(d,300);}
  try{navigator.vibrate&&navigator.vibrate(20);}catch(_){} return doc;}
gProteinT=function(){return gGoal().proteinT||G4_PROT;};
gToday=function(){
  const today=iso(new Date()),w=g5Week(today),pos=g5Pos==null?g5Next(today):g5Pos,idx=g5Map(today)[pos],day=GYM[idx],x=g5Doc(today),
    lockOther=!!(g5N(x)&&x.day!==idx),rec=w[pos].rec,past=!!(rec&&rec.date!==today),a=gActive();
  gDay=idx;
  const out=[gLevelBar(true)];
  if(a)out.push(el("div",{class:"g5-legacy"},el("span",{class:"hint",text:"فيه تمرين قديم شغال بالسيتات."}),el("button",{type:"button",class:"btn",text:"احفظه",onclick:gFinish}),el("button",{type:"button",class:"mini",text:"إلغاء",onclick:e=>gCancel(e.currentTarget)})));
  out.push(el("div",{class:"g5-week",role:"tablist","aria-label":"أيام الأسبوع"},...[0,1,2,3].map(p=>
    el("button",{type:"button",role:"tab","data-pos":String(p),class:(p===pos?"cur ":"")+(w[p].state==="done"||w[p].state==="part"?w[p].state:""),
      "aria-label":GYM[w[p].idx].t+": "+GYM[w[p].idx].f,"aria-selected":String(p===pos),text:GYM[w[p].idx].t,
      onclick:()=>{window.__g5quiet=0;g5Pos=p;renderGym();}}))));
  const head=el("div",{class:"g5-head"},el("h2",{text:day.f}));
  head.append(el("p",{class:"g5-goal",text:day.g}));
  if(g5Pos==null&&G4_DOW.indexOf(parse(today).getDay())<0)head.insertBefore(el("span",{class:"chip g4-rest",text:"راحة النهارده"}),head.children[1]||null);
  head.append(g4Target());out.push(head);
  let n=0;
  const rows=day.sl.map((sl,i)=>{
    const ticked=past?!!rec.items.find(it=>it.slot===i&&(rec.ticks||(it.sets&&it.sets.length))):!!(x&&x.day===idx&&x.ex&&x.ex[i]);
    if(ticked)n++;
    const e=gEx(idx,i);
    const li=el("li",{class:"g5-row"+(ticked?" on":"")+(lockOther?" lock":"")+(past?" past":""),"data-slot":String(i),role:"checkbox","aria-checked":String(ticked),tabindex:"0","aria-label":e.ar},
      el("span",{class:"g5-tick","aria-hidden":"true"}),
      el("div",{class:"g5-name"},el("b",{text:e.ar}),el("span",{class:"en",lang:"en",dir:"ltr",text:e.en})),
      el("span",{class:"g5-meta num",text:sl.s+" × "+sl.r}));
    g5Wire(li,i);return li;});
  function g5Wire(li,i){let t=null,held=false,x0=0,y0=0;
    const clr=()=>{clearTimeout(t);t=null;};
    const act=()=>{
      if(past||lockOther){toast(lockOther?"النهارده متسجل "+(GYM[x.day]?GYM[x.day].f:"")+". شيل العلامات منه الأول.":"اليوم ده اتعمل قبل كده الأسبوع ده.");return;}
      const doc=g5Tick(pos,i);if(doc){const on=!!doc.ex[i];li.classList.toggle("on",on);li.setAttribute("aria-checked",String(on));g5Paint(doc);}};
    li.addEventListener("pointerdown",e=>{x0=e.clientX;y0=e.clientY;held=false;clr();t=setTimeout(()=>{held=true;g5Sheet(idx,i);},500);});
    li.addEventListener("pointermove",e=>{if(t&&(Math.abs(e.clientX-x0)>10||Math.abs(e.clientY-y0)>10))clr();});
    li.addEventListener("pointercancel",clr);li.addEventListener("pointerup",clr);
    li.addEventListener("click",()=>{if(held){held=false;return;}act();});
    li.addEventListener("keydown",e=>{if(e.key==="Enter"||e.key===" "){e.preventDefault();act();}});
    li.addEventListener("contextmenu",e=>e.preventDefault());}
  out.push(el("ul",{class:"g5-list"},...rows));
  out.push(el("div",{class:"g5-foot"},el("span",{class:"g5-count num",text:n+" من "+day.sl.length}),
    el("span",{class:"g5-note",text:lockOther?"النهارده متسجل "+(GYM[x.day]?GYM[x.day].f:""):past?"اتعمل "+new Date(rec.start).toLocaleDateString("ar-EG",{weekday:"long"}):(n===day.sl.length?"اليوم خلص":"")})));
  out.push(el("details",{class:"g-rules"},el("summary",{text:"قواعد التوقيت والسلامة"}),el("dl",{},...GYM_RULES.flatMap(([k,v])=>[el("dt",{text:k}),el("dd",{text:v})]))));
  return out;
};
function g4Target(){const g=gGoal(),P=gProteinT(),K=g.kcalT?g.kcalT+" سعرة":G4_KCAL[0]+" لـ "+G4_KCAL[1]+" سعرة";return el("button",{type:"button",class:"g4-target","aria-label":"هدف الأكل اليومي، اضغط للتعديل",text:"اليوم: بروتين "+P+" جرام · "+K,onclick:g4Edit});}
function g4Edit(){const g=gGoal();const pi=el("input",{type:"number",inputmode:"numeric",min:"0",step:"5",class:"g4-in","data-k":"proteinT",value:String(g.proteinT||gProteinT())});const ki=el("input",{type:"number",inputmode:"numeric",min:"0",step:"50",class:"g4-in","data-k":"kcalT",value:String(g.kcalT||"")});psOpen("هدف الأكل اليومي",re=>[el("label",{class:"field"},el("span",{class:"label",text:"بروتين (جرام)"}),pi),el("label",{class:"field"},el("span",{class:"label",text:"سعرات"}),ki),el("button",{type:"button",class:"btn g4-save",text:"احفظ",onclick:()=>{gSet("goal",{...(gDocs().goal||{}),proteinT:Number(pi.value)||null,kcalT:Number(ki.value)||null});psClose();toast("اتحفظ");}})]);}
{const _gq=gQuests;gQuests=function(d){const q=_gq(d);const rest=[0,1,2].indexOf(parse(d).getDay())>=0;const t=q.find(x=>x.k==="train");if(t){t.t=rest?"راحة النهارده":"خلّص تمرين اليوم";t.done=rest||gSessions().some(s=>s.date===d);}return q;};}
{const r=GYM_RULES.find(x=>x[0]==="تأهيل الركبة");if(r)r[1]=r[1].replace("في يوم الرجلين (اليوم 3)","في يومين الرجلين (الأربع والجمعة)");}
{const _gh=gHistory;gHistory=function(){const r=_gh();try{const ss=gSessions(),ul=r[0];if(ul&&ul.children)[...ul.children].forEach((li,i)=>{const s=ss[i];if(!s||!s.ticks)return;const t=li.querySelector(".g-h-t");if(!t)return;t.textContent=s.day>=7?GYM[s.day].t+": "+s.title:"اليوم "+(g4OldPos(s.day)+1)+": "+s.title;});}catch(e){console.warn(e);}return r;};}
{const _st=gStats;gStats=function(){const r=_st();try{const t=r[0]&&r[0].querySelector?r[0].querySelector(".slp-tile b.num"):null;if(t&&/\/ 5/.test(t.textContent))t.textContent=t.textContent.replace("/ 5","/ 4");}catch(e){console.warn(e);}return r;};}
{const _rg=renderGym;renderGym=function(){_rg();try{document.querySelectorAll(".g-header .hint").forEach(h=>{h.textContent=h.textContent.replace(/[56] أيام/,"4 أيام");});}catch(e){}};}
{const _gm=gymMini;gymMini=function(){const n=_gm();try{const a=gActive(),d=a?a.day:gDefaultDay(),b=n.querySelector(".db-gym-t b");if(b&&GYM[d])b.textContent="\u{1F3CB} "+GYM[d].t+": "+GYM[d].f;}catch(e){}return n;};}
window.__g4={quests:d=>gQuests(d),next:d=>g5Next(d),edit:g4Edit,export:()=>JSON.stringify({GYM,MUSC,GYM_RULES})};
if(window.__g5)Object.assign(window.__g5,{map:g5Map,posOf:g5PosOf,next:g5Next,week:d=>g5Week(d).map(o=>({pos:o.pos,idx:o.idx,state:o.state})),tick:g5Tick});

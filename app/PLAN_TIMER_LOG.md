# PLAN: Timer + Log only (user decision 9 Dec)

Paths used below:
- R = /home/user/ahmedfetyan
- L = R/app/live (live build source; build.py reads modules 1-50 from git 933bc86, new files from the working tree)
- A = /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app (test kit: h.js, dmlib.js, test.py, cut/real.json; tests load A/test.html)

serves pillar: procrastination (one screen, typed minutes, one Start) and fear of overwhelm (four pages only); flexibility (every entry editable, Undo, soft delete).

## Decisions already made (do not re-decide)
1. New files only: L/module67.js, L/style67.css, L/v3/r98.js to r101.js, R/app/sheet/TimeLog.gs, R/app/sheet/SETUP.md. Nothing in modules 1-66 is edited.
2. Rollback flag: localStorage `sb-tl`. Absent = Timer + Log mode ON. `"off"` = the old app exactly as live now. Settings row "Timer and Log only" flips it and reloads. Full rollback = delete the new app_code version rows.
3. Kept pages: timer, log, gym, finance (Money), settings. Every other page (today, roadmap/Board, projects, matrix/Plan, progress/Review, time, sounds, War via Today) redirects to timer. No data is touched.
4. Phone (m33, up to 600 px) and desktop show the same 4 tabs: Timer, Log, Gym, Money (desktop adds Settings). Icons reused: desktop svgIco "time" and "log"; phone xico "mfocus" and "mreview". No new icons.
5. Capture bar input, the Focus fab and the phone header Focus button are hidden in this mode (CSS only). The phone War/Focus running pill (#m33Run) stays so an old running session is still visible.
6. Entry data: a session is one item in the existing `entries/<date>` doc (same as War and task time), so `workedMin` counts it everywhere and soft delete, tombstones and Recently deleted work unchanged. Shape:
   `{id:"tl"+startedAt.toString(36), kind:"tl", area, ref:area, text, label:text||AreaName, done:"", ask:1, plan, minutes, learning:area==="learning", sessions:[{start,end,minutes,paused:0}], upd}`. Sheet fields added later: `sheet` (time sent), `sheetDel` (deletion sent).
7. Running timer: synced doc `plans/tl-run` `{active,startedAt,endsAt,plan,area,text,dev}`. Survives reload and shows on every device. Only the starting device auto-finishes at the end; any other device finishes it 2 minutes later (prevents double writes). Finishing is idempotent (same id).
8. Settings doc `plans/tl-cfg` `{weekH:90,lastMin:50,lastArea:"project",url:""}`. Defaults: 50 min, Project, 90 h.
9. Timer ends: time stops at the planned minutes (no overtime). One soft bell (existing `bell()`). No pop-up: the Timer page itself turns into "What got done" (Save or Skip). The entry is saved BEFORE the question, so billable time is never waiting on typing.
10. Stop early logs elapsed time. Under 1 minute logs nothing (existing wording). Undo after Stop removes that just-created item and resumes the same timer (same startedAt, so the full time is logged at the final stop). This is the only hard removal and it never loses time.
11. Review (top of Log): Today total, This week (Sat to today, `weekStart`) vs weekly target (tap to edit, default 90 h), per area for this week. Totals use `workedMin` (all billable entries, overlaps once). Area of non-Timer entries from before the switch: `learning` flag = Learning, everything else = Project.
12. Log list shows only Timer entries (kind "tl"), newest day first, last 7 days, "Show earlier" adds 14 days. Tap or hold a row opens Edit (Working on, What got done, Area, Minutes, Save, Delete). Delete is soft with Undo.
13. Sheet route: Google Apps Script web app (free), deployed once by Ahmed. App POSTs `{rows:[...]}` as text/plain (no preflight). The queue is the entries themselves: an entry is due when it has no `sheet` stamp, or was edited/deleted/restored after it. Retry every 60 s, on `online`, and 3 s after load. Rows are upserted by entry id kept in a hidden column G ("Id"), so retries and two devices never duplicate and sorting the sheet is safe. Columns A:F stay exactly Date, Start, Minutes, Area, Working on, Done. A deleted entry is sent as Minutes 0 and Done "Deleted: ...". A session still waiting for "What got done" is held 15 minutes, then sent.

## Round 1: flag, navigation, hidden pages (builder)
Journey: he opens the app, it lands on Timer; tabs are Timer, Log, Gym, Money; anything else he used to open goes to Timer; Settings has one switch to bring the old app back.
Cognitive load: 4 tabs, 0 decisions, 0 taps to land.

1. Create L/module67.js with exactly this header and parts (later rounds replace the three stubs):
```js
// ===== module67 (9 Dec): Timer + Log only. Board, Today, War, Time, Plan, Review hidden, data kept. Rollback: localStorage sb-tl = "off" (Settings row). =====
const TL_AREAS=[["project","Project"],["brand","Brand"],["learning","Learning"],["other","Other"]];
const TL_KEEP=["timer","log","gym","finance","settings"];
function tlOn(){try{return localStorage.getItem("sb-tl")!=="off";}catch(e){return true;}}
function tlDev(){try{let v=localStorage.getItem("sb-tl-dev");if(!v){v=Math.random().toString(36).slice(2,10);localStorage.setItem("sb-tl-dev",v);}return v;}catch(e){return "x";}}
const tlR1=n=>Math.round(n*10)/10;
function tlCfg(){const c=(state.plans||{})["tl-cfg"]||{};return {weekH:Number(c.weekH)||90,lastMin:Number(c.lastMin)||50,lastArea:TL_AREAS.some(a=>a[0]===c.lastArea)?c.lastArea:"project",url:String(c.url||"")};}
function tlCfgSet(p){const v={...tlCfg(),...p,upd:Date.now()};state.plans={...(state.plans||{}),"tl-cfg":v};store.set("plans/tl-cfg",v).catch(fail);}
function tlRun(){const r=(state.plans||{})["tl-run"];return r&&r.active?r:null;}
function tlRunSet(v){state.plans={...(state.plans||{}),"tl-run":v};store.set("plans/tl-run",v).catch(fail);}
function tlAreaName(k){return (TL_AREAS.find(a=>a[0]===k)||TL_AREAS[3])[1];}
function tlArea(x){if(x.kind==="tl")return TL_AREAS.some(a=>a[0]===x.area)?x.area:"other";return x.learning?"learning":"project";}
function tlItems(d){return entriesOn(d).filter(x=>x.kind==="tl");}
function tlEnd(x){const s=(x.sessions||[])[0];return s?s.end:0;}
let tlMode=null,tlPick=null,tlDays=7;
// ---- stubs (replaced in rounds 2, 3, 4) ----
function tlTimerPage(){}
function tlLogPage(){}
function tlFlush(){}
// ---- settings rows ----
function tlToggle(){try{if(tlOn())localStorage.setItem("sb-tl","off");else localStorage.removeItem("sb-tl");}catch(e){}location.reload();}
function tlSetRows(){const rd=document.getElementById("rdBtn"),anchor=rd&&rd.closest(".set-row");if(!anchor)return;
  if(!document.getElementById("tlRow"))anchor.before(el("div",{class:"set-row",id:"tlRow"},el("div",{},el("b",{text:"Timer and Log only"}),el("span",{class:"hint",text:"Hides Today, Board, Plan, Review, Time and War. Data is kept."})),el("button",{type:"button",class:"btn ghost",id:"tlTog",onclick:tlToggle},tlOn()?"On":"Off")));}
// ---- wiring ----
if(tlOn()){
  document.body.classList.add("tl");
  PAGES.push(["timer","Timer"],["log","Log"]);
  {const tp=document.querySelector('#workView .page[data-page="today"]');if(tp){
    if(!document.querySelector('.page[data-page="timer"]'))tp.parentNode.append(el("div",{class:"page","data-page":"timer","aria-label":"Timer",hidden:""},el("h2",{class:"tl-h",text:"Timer"}),el("div",{id:"tlTimerBody",class:"tl-body"})));
    if(!document.querySelector('.page[data-page="log"]'))tp.parentNode.append(el("div",{class:"page","data-page":"log","aria-label":"Log",hidden:""},el("h2",{class:"tl-h",text:"Log"}),el("div",{id:"tlLogBody",class:"tl-body"})));}}
  HUBS.splice(0,HUBS.length,{id:"timer",name:"Timer",ico:"time",pages:[["timer","Timer"]]},{id:"log",name:"Log",ico:"log",pages:[["log","Log"]]},{id:"gym",name:"Gym",ico:"gym",pages:[["gym","Gym"]]},{id:"money",name:"Money",ico:"money",pages:[["finance","Money"]]},{id:"set",name:"Settings",ico:"cset",pages:[["settings","Settings"]]});
  const TLT=[["timer","Timer","mfocus",["timer"]],["log","Log","mreview",["log"]],["gym","Gym","mgym",["gym"]],["finance","Money","mmoney",["finance"]]];
  MTABS.splice(0,MTABS.length,...TLT);M33_TABS.splice(0,M33_TABS.length,...TLT);M33_FULL.splice(0,M33_FULL.length,...TLT);M33_PAGES.push("timer","log");
  {const _s=setPage;setPage=function(p,...a){if(!TL_KEEP.includes(p))p="timer";if(p!=="timer"&&p!=="log")return _s(p,...a);
    const r=_s("finance",...a);page=p;try{history.replaceState(null,"","#"+p);}catch(e){}
    document.querySelectorAll("#workView .page").forEach(pg=>{pg.hidden=pg.dataset.page!==p;});document.body.dataset.page=p;
    try{buildNav();}catch(e){}tlMode=null;render();return r;};}
  {const _r=render;render=function(){_r();try{if(page==="timer")tlTimerPage();else if(page==="log")tlLogPage();tlSetRows();}catch(e){console.warn(e);}};}
  setTimeout(()=>{const h=location.hash.slice(1);setPage(TL_KEEP.includes(h)?h:"timer");},0);
}else{const _r=render;render=function(){_r();try{tlSetRows();}catch(e){console.warn(e);}};}
window.__tl={on:tlOn,run:()=>tlRun(),cfg:()=>tlCfg()};
```
   Why `_s("finance")`: cut1 (built from git, cannot be edited) sends unknown pages to Today; the roadmap module uses the same trick with "progress".
2. Create L/style67.css with exactly:
```css
.tl-h{max-width:560px;margin:0 auto;padding:24px 16px 0;font-weight:400}
body.m1 .tl-h{display:none}
.tl-body{max-width:560px;margin:0 auto;padding:24px 16px 96px;display:flex;flex-direction:column;gap:16px}
.tl-small{font-size:13px;color:var(--muted);margin:0}
.tl-field{display:flex;flex-direction:column;gap:8px}
.tl-in{height:48px;padding:0 16px;border-radius:16px;border:0;background:var(--surface);color:var(--ink);font:inherit;box-shadow:inset 0 0 0 .5px color-mix(in oklab,var(--ink) 18%,transparent)}
textarea.tl-in{height:auto;padding:12px 16px;resize:vertical}
.tl-min{max-width:160px;font-size:24px;font-variant-numeric:tabular-nums}
.tl-areas{display:flex;gap:8px;flex-wrap:wrap}
.tl-chip{all:unset;box-sizing:border-box;min-height:40px;padding:0 16px;display:flex;align-items:center;border-radius:20px;cursor:pointer;color:var(--ink);box-shadow:inset 0 0 0 .5px color-mix(in oklab,var(--ink) 24%,transparent)}
.tl-chip[aria-pressed="true"]{background:color-mix(in oklab,var(--md-primary,var(--accent)) 16%,transparent);box-shadow:none}
.tl-main{min-height:48px;width:100%}
.tl-link{all:unset;cursor:pointer;align-self:center;padding:8px 16px;font-size:13px;color:var(--muted)}
.tl-clock{padding:16px 0;text-align:center;font-size:64px;font-weight:300;font-variant-numeric:tabular-nums}
.tl-what{margin:0;color:var(--ink)}
.tl-tag{font-size:11px;color:var(--muted)}
.tl-sum{text-align:center}
.tl-rev{display:flex;flex-direction:column;gap:8px;padding-bottom:16px}
.tl-line{all:unset;box-sizing:border-box;display:flex;justify-content:space-between;align-items:baseline;gap:16px;min-height:32px}
.tl-wk{cursor:pointer}
.tl-num{font-variant-numeric:tabular-nums}
.tl-bar{height:4px;border-radius:2px;overflow:hidden;background:color-mix(in oklab,var(--ink) 10%,transparent)}
.tl-bar i{display:block;height:100%;background:var(--md-primary,var(--accent))}
.tl-dayg{display:flex;flex-direction:column;gap:8px;padding-top:16px;border-top:.5px solid var(--line)}
.tl-day{margin:0;font-size:13px;font-weight:400;color:var(--muted)}
.tl-list{list-style:none;margin:0;padding:0}
.tl-row{display:grid;grid-template-columns:72px 1fr auto;gap:16px;align-items:baseline;padding:12px 0;border-bottom:.5px solid var(--line);cursor:pointer;user-select:none;-webkit-user-select:none;touch-action:pan-y}
.tl-row:last-child{border-bottom:0}
.tl-mid{display:flex;flex-direction:column;gap:4px;min-width:0}
.tl-done{white-space:pre-wrap}
.tl-empty{padding:32px 0;text-align:center}
body.tl .m-nav{grid-template-columns:repeat(4,1fr)!important}
body.tl #pomoFab,body.tl .m-ib[aria-label="Focus timer"],body.tl .m33-in,body.tl .m33-add,body.tl .m33-more{display:none!important}
body.tl #m33Bar{padding:0}
body.tl[data-page="timer"] #workView .top,body.tl[data-page="log"] #workView .top{display:none!important}
#tlSheetRow{flex-wrap:wrap}
#tlUrl{flex:1 1 100%;min-width:0}
```
3. L/build.py:
   - line 6: `NEW=('module65.js','module66.js','style65.css')` becomes `NEW=('module65.js','module66.js','module67.js','style65.css','style67.css')`
   - line 99: `+'\n'+rd('module66.js'))` becomes `+'\n'+rd('module66.js')+'\n'+rd('module67.js'))`
   - line 101: `+'\n'+rd('style65.css'))` becomes `+'\n'+rd('style65.css')+'\n'+rd('style67.css'))`
4. Test harness, both A/v3/h.js and L/v3/h.js, line 18: after `if(!o.rm44)await pg.addInitScript("try{localStorage.setItem('rm-today','off')}catch(e){}");` insert `if(!o.tl)await pg.addInitScript("try{localStorage.setItem('sb-tl','off')}catch(e){}");` (old tests keep the old app; new tests pass `tl:true`).
5. Write L/v3/r98.js (style of r63.js; `ok`, `noerr` filter ERR_FAILED; seed = `load()` plus `d.plans=d.plans||{}; delete d.plans['tl-run']; delete d.plans['tl-cfg']; d.timers=d.timers||{}; d.timers.war={active:false,w:null}; delete d.timers.pomo;`; when '2026-12-09T09:00:00'; keep `const n0=Object.keys(seedObj.tasks).length` and `const rm0=JSON.stringify(seedObj.plans['rm-board']||null)`).
   Width 390, `openp(b,390,{when,real,m33:true,tl:true,sb:true})`:
   1. `document.body.classList.contains('tl')` and `contains('m33')` true.
   2. `document.body.dataset.page==='timer'` and `#tlTimerBody` count 1.
   3. `#mNav .m-tab` trimmed texts deep-equal `['Timer','Log','Gym','Money']`.
   4. for p of ['today','roadmap','progress','time','projects','sounds']: `__u33.setPage(p)`, R(300), page === 'timer'.
   5. click `#mNav .m-tab >> nth=1`, R(300): page 'log', `#tlLogBody` count 1. nth=2: page 'gym' and `#gymView` visible. nth=3: page 'finance'.
   6. `#m33In` not visible; `#pomoFab` not visible (count 0 or isVisible false).
   7. `Object.keys(__data.tasks).length===n0` and `JSON.stringify(__data.plans['rm-board']||null)===rm0`.
   8. click `#mHead .m-ib[aria-label="Settings"]`, R(300): page 'settings', `#tlTog` text 'On'.
   9. save data to sessionStorage (`reloadKeep` style: evaluate `sessionStorage.setItem('__mockdata',JSON.stringify(window.__data))`), then `await Promise.all([pg.waitForEvent('load'),pg.click('#tlTog')])`, `pg.clock.runFor(3000)`: body has no class 'tl'; `#mNav .m-tab` texts `['Gym','Money']`; `localStorage.getItem('sb-tl')==='off'`.
   10. `__u33.setPage('settings')`, R(300), same reload pattern clicking `#tlTog` (text 'Off' before click): class 'tl' back, page 'timer'.
   11. no errors.
   Width 1300, `openp(b,1300,{when,real,tl:true})`:
   1. `.topnav #pageTabs .ptab .tname` texts deep-equal `['Timer','Log','Gym','Money','Settings']`; every `.topnav #pageTabs .ptab svg` exists (count 5).
   2. page 'timer'; `#workView .top` not visible; `#hubSub` not visible.
   3. `__u33.setPage('today')`, R(300): page 'timer' and `location.hash==='#timer'`.
   4. click `.ptab >> text=Log`, R(300): page 'log'.
   5. `__u33.setPage('settings')`: `#tlRow` count 1.
   6. evaluate `location.hash='#log'`, then `reloadKeep(pg)`: page 'log'.
   7. no errors. `shot(pg,'tl_nav_'+W)`.
6. Commands: see "Commands" at the end, run r98 plus r63 (phone layout, must still pass with tl off).

Acceptance: r98 all PASS at 390 and 1300; r63 all PASS.

## Round 2: Timer page (builder)
Journey: he opens Timer, the last minutes and area are filled in, he types what he works on and presses Enter; a calm countdown runs; at zero a soft bell, the page asks "What got done", he types one line and Enter; the form is back.
Cognitive load: 3 inputs (2 prefilled), 1 action; at the end 1 input, 1 action.

1. In L/module67.js add above `// ---- stubs`:
```js
function tlFmt(ms){const s=Math.ceil(ms/1000),h=Math.floor(s/3600),m=Math.floor(s%3600/60),x=s%60;return (h?h+":"+String(m).padStart(2,"0"):String(m))+":"+String(x).padStart(2,"0");}
function tlPatch(d,id,p){saveEntries(d,entriesOn(d).map(y=>y.id===id?{...y,...p,upd:Date.now()}:y));}
function tlWeek(){const t=iso(new Date()),out={total:0,area:{project:0,brand:0,learning:0,other:0}};for(let d=weekStart(t);d<=t;d=addDays(d,1)){out.total+=workedMin(d);TL_AREAS.forEach(([k])=>{out.area[k]+=workedMin(d,x=>tlArea(x)===k);});}return out;}
function tlSumLine(){const s=document.getElementById("tlSum");if(!s)return;const W=tlWeek();s.textContent="Today "+dur(workedMin(iso(new Date())))+" · Week "+dur(W.total)+" of "+tlCfg().weekH+"h";}
function tlStart(){const mi=document.getElementById("tlMin"),wi=document.getElementById("tlWhat");const plan=Math.round(Number(mi&&mi.value));
  if(!(plan>=1&&plan<=600)){toast("Type minutes from 1 to 600");return;}
  const area=tlPick||tlCfg().lastArea,text=String(wi&&wi.value||"").trim().slice(0,200),now=Date.now();
  tlRunSet({active:true,startedAt:now,endsAt:now+plan*60000,plan,area,text,dev:tlDev()});tlCfgSet({lastMin:plan,lastArea:area});tlPick=null;tlMode=null;render();}
function tlFinish(how){const r=tlRun();if(!r)return null;const now=Date.now(),end=how==="end"?r.endsAt:Math.min(now,r.endsAt),min=tlR1((end-r.startedAt)/60000);
  tlRunSet({active:false,last:r.startedAt});tlMode=null;
  if(min<1){toast("Under a minute, so nothing was logged");render();return null;}
  const d=iso(new Date(r.startedAt)),id="tl"+r.startedAt.toString(36);if(v20all(d).some(x=>x&&x.id===id)){render();return null;}
  const x={id,kind:"tl",area:r.area,ref:r.area,text:r.text,label:r.text||tlAreaName(r.area),done:"",ask:1,plan:r.plan,minutes:min,learning:r.area==="learning",sessions:[{start:r.startedAt,end,minutes:min,paused:0}],upd:now};
  saveEntries(d,[...entriesOn(d),x]);if(how==="end"){try{bell();}catch(e){}}return {d,id,run:r,minutes:min};}
function tlStop(){const res=tlFinish("stop");if(!res)return;
  v3undoToast("Stopped. "+dur(res.minutes)+" logged",()=>{const items=v20all(res.d).filter(y=>y.id!==res.id);state.entries={...state.entries,[res.d]:{date:res.d,items}};store.set("entries/"+res.d,{date:res.d,items}).catch(fail);tlRunSet({...res.run,active:true});tlMode=null;render();});}
function tlAsk(){const t=iso(new Date());let best=null;[t,addDays(t,-1)].forEach(d=>tlItems(d).forEach(x=>{if(x.ask&&(!best||tlEnd(x)>tlEnd(best.x)))best={d,x};}));return best&&Date.now()-tlEnd(best.x)<12*3600e3?best:null;}
function tlDoneSave(skip){const a=tlAsk();if(!a)return;const v=skip?"":String((document.getElementById("tlDoneIn")||{}).value||"").trim().slice(0,500);tlPatch(a.d,a.x.id,{done:v,ask:0});tlMode=null;render();setTimeout(()=>tlFlush(),500);}
function tlTick(){const r=tlRun();if(!r)return;const now=Date.now();if(now>=r.endsAt&&(r.dev===tlDev()||now>=r.endsAt+120000)){tlFinish("end");return;}
  const c=document.getElementById("tlClock");if(c)c.textContent=tlFmt(Math.max(0,r.endsAt-now));}
```
2. Replace the stub `function tlTimerPage(){}` with:
```js
function tlTimerPage(){const box=document.getElementById("tlTimerBody");if(!box)return;const r=tlRun(),a=r?null:tlAsk(),mode=r?"run:"+r.startedAt:a?"done:"+a.x.id:"idle";
  if(mode===tlMode&&box.childElementCount){tlSumLine();return;}tlMode=mode;
  if(r){rc(box,el("p",{class:"tl-tag",text:tlAreaName(r.area)}),el("p",{class:"tl-what",text:r.text||tlAreaName(r.area)}),
    el("div",{id:"tlClock",class:"tl-clock",text:tlFmt(Math.max(0,r.endsAt-Date.now()))}),el("p",{class:"tl-small tl-sum",text:r.plan+" min · ends "+hhmm(r.endsAt)}),
    el("button",{type:"button",id:"tlStop",class:"btn ghost tl-main",onclick:tlStop},"Stop"));return;}
  if(a){const ta=el("textarea",{id:"tlDoneIn",class:"tl-in",rows:"3",dir:"auto",onkeydown:e=>{if(e.key==="Enter"&&!e.shiftKey){e.preventDefault();tlDoneSave(false);}}});
    rc(box,el("p",{class:"tl-small",text:"Logged · "+dur(a.x.minutes)}),el("p",{class:"tl-what",text:a.x.text||tlAreaName(a.x.area)}),
      el("label",{class:"tl-field"},el("span",{class:"tl-small",text:"What got done"}),ta),
      el("button",{type:"button",id:"tlDoneSave",class:"btn tl-main",onclick:()=>tlDoneSave(false)},"Save"),
      el("button",{type:"button",id:"tlDoneSkip",class:"tl-link",onclick:()=>tlDoneSave(true)},"Skip"));return;}
  const c=tlCfg(),ar=tlPick||c.lastArea;
  rc(box,el("label",{class:"tl-field"},el("span",{class:"tl-small",text:"Minutes"}),el("input",{id:"tlMin",class:"tl-in tl-min",type:"number",inputmode:"numeric",min:"1",max:"600",step:"1",value:String(c.lastMin)})),
    el("div",{class:"tl-areas",role:"group","aria-label":"Area"},...TL_AREAS.map(([k,n])=>el("button",{type:"button",class:"tl-chip","data-a":k,"aria-pressed":String(k===ar),onclick:()=>{tlPick=k;box.querySelectorAll(".tl-chip").forEach(b=>b.setAttribute("aria-pressed",String(b.dataset.a===k)));}},n))),
    el("label",{class:"tl-field"},el("span",{class:"tl-small",text:"Working on"}),el("input",{id:"tlWhat",class:"tl-in",type:"text",dir:"auto",maxlength:"200",onkeydown:e=>{if(e.key==="Enter"){e.preventDefault();tlStart();}}})),
    el("button",{type:"button",id:"tlStart",class:"btn tl-main",onclick:tlStart},"Start"),
    el("p",{id:"tlSum",class:"tl-small tl-sum"}));tlSumLine();}
```
3. In the wiring block, after the render wrapper line add: `setInterval(()=>{try{tlTick();}catch(e){console.warn(e);}},1000);`
4. Extend the hook line to: `window.__tl={on:tlOn,run:()=>tlRun(),cfg:()=>tlCfg(),week:()=>tlWeek(),today:()=>workedMin(iso(new Date()))};`
5. Write L/v3/r99.js. Seed as r98 plus `delete d.entries['2026-12-09'];`. D='2026-12-09'. Helpers: `const items=()=>pg.evaluate("((__data.entries['2026-12-09']||{}).items||[])")`, `const tl=async()=>(await items()).filter(x=>x.kind==='tl')`.
   Width 390 (`m33:true,tl:true,sb:true`), when D+'T09:00:00':
   1. `#tlMin` value '50'; `.tl-chip[aria-pressed="true"]` data-a 'project'; `#tlSum` text contains 'Today' and 'of 90h'.
   2. fill `#tlMin` '25', click `.tl-chip[data-a="brand"]`, fill `#tlWhat` 'R99 post', click `#tlStart`, R(500): `__data.plans['tl-run']` has active true, plan 25, area 'brand', text 'R99 post'; `#tlClock` text matches `/^2[45]:\d\d$/`; `__data.plans['tl-cfg'].lastMin===25` and `.lastArea==='brand'`.
   3. `__u33.setPage('gym')`, R(300), `__u33.setPage('timer')`, R(300): `#tlClock` visible.
   4. `pg.clock.runFor(25*60000+2000)`, R(500): `tl-run.active===false`; one tl item with area 'brand', minutes 25, plan 25, ask 1, `sessions[0].end-sessions[0].start===1500000`.
   5. `#tlDoneIn` visible; fill 'Draft done'; press Enter in it; R(500): item.done==='Draft done', item.ask falsy; `#tlStart` visible.
   6. fill `#tlMin` '50', `#tlWhat` 'R99 stop', click `#tlStart`; runFor 10*60000; click `#tlStop`; R(500): a second tl item, `Math.abs(minutes-10)<0.2`; `#v3ut` visible and text contains 'Stopped. 10m logged'; keep its id as `sid`.
   7. click `#v3ut .ub-b`, R(500): `tl-run.active===true`; no raw item with id `sid` (`__data.entries[D].items.some(x=>x.id===sid)===false`); `#tlClock` visible.
   8. runFor 5*60000, click `#tlStop`, R(500): item `sid` minutes within 0.2 of 15; click `#tlDoneSkip`, R(500): ask falsy, done ''.
   9. fill `#tlMin` '10', click `#tlStart`, runFor 30000, click `#tlStop`, R(300): tl item count still 2; `#toast` text 'Under a minute, so nothing was logged'.
   10. fill `#tlMin` '30', `#tlWhat` 'R99 reload', click `#tlStart`, runFor 60000, `reloadKeep(pg)`: page 'timer', `#tlClock` text matches `/^2[89]:\d\d$/`.
   11. runFor 31*60000, R(500): tl item count 3, newest minutes 30, `tl-run.active===false`.
   12. `__tl.today()>=69.5`.
   13. no errors. Shots `tl_timer_idle_390` (after step 1), `tl_timer_run_390` (after step 2), `tl_timer_done_390` (step 5 before typing).
   Width 1300 (`tl:true`): repeat steps 1, 2, 4, 5 and no errors; shots with suffix 1300.
6. Commands: r98, r99.

Acceptance: r98 and r99 all PASS at both widths; screenshots show one column, hairlines only, no boxes beyond inputs.

## Round 3: Log page, review, edit and delete (builder)
Journey: he opens Log and sees today's hours, the week against 90 h and the four areas, then the sessions by day; tap or hold a row to fix text, area or minutes; delete has Undo and Recently deleted.
Cognitive load: 3 numbers plus 4 small area lines; rows are text plus one tiny tag; 1 tap to edit.

1. In L/module67.js add above `// ---- stubs`:
```js
function tlRow(d,x){const s=(x.sessions||[])[0]||{};const li=el("li",{class:"tl-row","data-id":x.id,tabindex:"0"},
    el("span",{class:"tl-time tl-small",text:s.start?hhmm(s.start):""}),
    el("span",{class:"tl-mid"},el("span",{class:"tl-what",text:x.text||tlAreaName(x.area)}),x.done?el("span",{class:"tl-done tl-small",text:x.done}):null,el("span",{class:"tl-tag",text:tlAreaName(x.area)+(x.ask?" · add what got done":"")})),
    el("span",{class:"tl-num",text:dur(x.minutes)}));
  let ht=null,held=false;const cancel=()=>{clearTimeout(ht);ht=null;};
  li.addEventListener("pointerdown",()=>{held=false;cancel();ht=setTimeout(()=>{held=true;tlEdit(d,x.id);},500);});
  ["pointerup","pointercancel","pointerleave"].forEach(ev=>li.addEventListener(ev,cancel));
  li.addEventListener("click",()=>{if(held){held=false;return;}tlEdit(d,x.id);});
  li.addEventListener("keydown",e=>{if(e.key==="Enter")tlEdit(d,x.id);});return li;}
function tlChips(cls,cur,on){return el("div",{class:"tl-areas",role:"group","aria-label":"Area"},...TL_AREAS.map(([k,n])=>el("button",{type:"button",class:"tl-chip "+cls,"data-a":k,"aria-pressed":String(k===cur),onclick:e=>{on(k);e.currentTarget.parentNode.querySelectorAll(".tl-chip").forEach(b=>b.setAttribute("aria-pressed",String(b.dataset.a===k)));}},n)));}
function tlEdit(d,id){const x0=v20all(d).find(y=>y&&y.id===id);if(!x0||x0.deleted)return;let area=x0.area;
  psOpen("Edit session",()=>{const what=el("input",{class:"tl-in tl-e-what",type:"text",dir:"auto",maxlength:"200",value:x0.text||""}),done=el("textarea",{class:"tl-in tl-e-done",rows:"3",dir:"auto"}),mins=el("input",{class:"tl-in tl-e-min",type:"number",inputmode:"numeric",min:"1",max:"600",value:String(Math.round(x0.minutes))});done.value=x0.done||"";
    return [el("label",{class:"tl-field"},el("span",{class:"tl-small",text:"Working on"}),what),
      el("label",{class:"tl-field"},el("span",{class:"tl-small",text:"What got done"}),done),
      tlChips("tl-e-area",area,k=>{area=k;}),
      el("label",{class:"tl-field"},el("span",{class:"tl-small",text:"Minutes"}),mins),
      el("button",{type:"button",class:"btn tl-main tl-e-save",onclick:()=>{const m=Math.round(Number(mins.value));if(!(m>=1&&m<=600)){toast("Type minutes from 1 to 600");return;}
        const s=(x0.sessions||[])[0]||{},before=JSON.parse(JSON.stringify(x0)),t=what.value.trim().slice(0,200);
        tlPatch(d,id,{text:t,label:t||tlAreaName(area),done:done.value.trim().slice(0,500),area,ref:area,learning:area==="learning",minutes:m,ask:0,sessions:[{...s,end:s.start+m*60000,minutes:m}]});
        psClose();setTimeout(()=>tlFlush(),500);v3undoToast("Saved",()=>{saveEntries(d,entriesOn(d).map(y=>y.id===id?{...before,upd:Date.now()}:y));setTimeout(()=>tlFlush(),500);});}},"Save"),
      el("button",{type:"button",class:"btn ghost danger tl-e-del",onclick:()=>{psClose();saveEntries(d,entriesOn(d).filter(y=>y.id!==id));setTimeout(()=>tlFlush(),500);
        v3undoToast("Deleted. Kept in Recently deleted",()=>{v20restoreEntry(d,id);tlPatch(d,id,{});setTimeout(()=>tlFlush(),500);});}},"Delete")];});}
function tlWeekEdit(){psOpen("Weekly target",()=>{const i=el("input",{class:"tl-in tl-wk-in",type:"number",inputmode:"numeric",min:"1",max:"168",value:String(tlCfg().weekH)});
  return [el("label",{class:"tl-field"},el("span",{class:"tl-small",text:"Hours per week"}),i),
    el("button",{type:"button",class:"btn tl-main tl-wk-save",onclick:()=>{const h=Math.round(Number(i.value));if(!(h>=1&&h<=168)){toast("Type hours from 1 to 168");return;}const old=tlCfg().weekH;tlCfgSet({weekH:h});psClose();render();v3undoToast("Weekly target "+h+"h",()=>{tlCfgSet({weekH:old});render();});}},"Save")];});}
```
2. Replace the stub `function tlLogPage(){}` with:
```js
function tlLogPage(){const box=document.getElementById("tlLogBody");if(!box)return;const t=iso(new Date()),W=tlWeek(),c=tlCfg(),pct=Math.min(100,Math.round(W.total/60/c.weekH*100));
  const fill=el("i");fill.style.width=pct+"%";const days=[];for(let i=0;i<tlDays;i++){const d=addDays(t,-i),L=tlItems(d);if(L.length)days.push([d,L]);}
  rc(box,el("section",{class:"tl-rev","aria-label":"Review"},
      el("div",{class:"tl-line",id:"tlToday"},el("span",{text:"Today"}),el("span",{class:"tl-num",text:dur(workedMin(t))})),
      el("button",{type:"button",class:"tl-line tl-wk",id:"tlWeek",onclick:tlWeekEdit},el("span",{text:"This week"}),el("span",{class:"tl-num",text:dur(W.total)+" of "+c.weekH+"h"})),
      el("div",{class:"tl-bar","aria-hidden":"true"},fill),
      ...TL_AREAS.map(([k,n])=>el("div",{class:"tl-line tl-arow","data-a":k},el("span",{class:"tl-small",text:n}),el("span",{class:"tl-num tl-small",text:dur(W.area[k])})))),
    days.length?null:el("p",{class:"tl-small tl-empty",text:"No sessions yet. Start one on Timer."}),
    ...days.map(([d,L])=>el("section",{class:"tl-dayg"},el("h3",{class:"tl-day",text:fmt(d,{weekday:"short",day:"numeric",month:"short"})+" · "+dur(workedMin(d))}),el("ul",{class:"tl-list"},...L.slice().reverse().map(x=>tlRow(d,x))))),
    el("button",{type:"button",id:"tlMore",class:"tl-link",onclick:()=>{tlDays+=14;tlLogPage();}},"Show earlier"));}
```
3. Hook line: add `edit:(d,id)=>tlEdit(d,id)`.
4. Write L/v3/r100.js. When '2026-12-09T20:00:00' (Wednesday; week starts Sat 5 Dec). Seed = r98 seed plus, using `item` and `addE` from dmlib, and a local `tlx(day,id,area,text,h,min,extra)` that returns `{id,kind:'tl',area,ref:area,text,label:text,done:'',ask:0,plan:min,minutes:min,learning:area==='learning',sessions:[{start:t0,end:t0+min*60000,minutes:min,paused:0}],upd:1,sheet:2,...extra}` with `t0=Date.parse(day+'T'+String(h).padStart(2,'0')+':00:00')`:
   - first `['2026-12-03','2026-12-04','2026-12-05','2026-12-06','2026-12-07','2026-12-08','2026-12-09'].forEach(k=>delete d.entries[k])`
   - '2026-12-05': tlx('2026-12-05','tla','project','A',9,120,{done:'a done'})
   - '2026-12-08': tlx('2026-12-08','tlb','learning','B',10,60) and item('2026-12-08','old1','other','Other work',14,0,30)
   - '2026-12-09': tlx('2026-12-09','tlc','brand','C',8,45)
   - '2026-12-04': tlx('2026-12-04','tld','other','D',9,50)
   Run at 390 (`m33:true,tl:true,sb:true`) and 1300 (`tl:true,sb:true`); `__u33.setPage('log')`, R(500), then:
   1. `#tlToday .tl-num` text '45m'.
   2. `#tlWeek .tl-num` text '4h 15m of 90h'.
   3. `.tl-arow[data-a="project"] .tl-num` '2h 30m'; brand '45m'; learning '1h'; other '0m'.
   4. `.tl-bar i` style.width '5%'.
   5. `.tl-dayg` count 4; first `.tl-day` text starts with 'Wed 9 Dec'.
   6. `.tl-row` count 4 (old1 not listed); `__data.entries['2026-12-08'].items.some(x=>x.id==='old1')` true.
   7. click `.tl-row[data-id="tlc"]`, R(400): `.ps-sheet .tl-e-what` value 'C'. Fill `.tl-e-done` 'C done', click `.tl-e-area[data-a="other"]`, fill `.tl-e-min` '50', click `.tl-e-save`, R(500): tlc done 'C done', area 'other', minutes 50, `sessions[0].end-sessions[0].start===3000000`, upd>2; `#tlToday .tl-num` '50m'.
   8. click `#v3ut .ub-b`, R(500): tlc minutes 45 and area 'brand'.
   9. click `.tl-row[data-id="tlc"]`, click `.tl-e-del`, R(500): raw tlc has numeric `deleted`; `.tl-row[data-id="tlc"]` count 0; `#tlToday .tl-num` '0m'.
   10. click `#v3ut .ub-b`, R(500): raw tlc has no `deleted`; `.tl-row[data-id="tlc"]` count 1.
   11. `pg.locator('.tl-row[data-id="tlb"]').dispatchEvent('pointerdown')`, `pg.clock.runFor(600)`, R(200): `.ps-sheet .tl-e-what` value 'B'; then `__u.psClose()`, R(400).
   12. click `#tlWeek`, fill `.ps-sheet .tl-wk-in` '80', click `.tl-wk-save`, R(500): `__data.plans['tl-cfg'].weekH===80`; `#tlWeek .tl-num` '4h 15m of 80h'.
   13. click `#tlMore`, R(300): `.tl-dayg` count >= 4.
   14. no errors. Shot `tl_log_<w>` full page.
5. Commands: r98, r99, r100.

Acceptance: r98 to r100 all PASS at both widths; numbers line up in one right column at 390 and 1300 (check the shots).

## Round 4: Google Sheet sync (builder)
Journey: once, he pastes the web app link in Settings and sees "Connected"; after that every finished session appears as a row in Time Log without him doing anything, also after being offline.
Cognitive load: 1 field, 1 Save, once.

1. In L/module67.js add above `// ---- stubs`:
```js
let tlBusy=false;
function tlQueue(){const out=[],now=Date.now();Object.keys(state.entries||{}).forEach(d=>v20all(d).forEach(x=>{if(!x||x.kind!=="tl")return;
  const st=Math.max(x.upd||0,x.deleted||0),need=!x.sheet||st>x.sheet||(!!x.sheetDel&&!x.deleted);if(!need)return;
  if(x.ask&&!x.deleted&&now-tlEnd(x)<15*60000)return;out.push({d,x});}));return out.slice(0,20);}
function tlRowOf(d,x){const s=(x.sessions||[])[0]||{};return {id:x.id,date:d,start:s.start?hhmm24(s.start):"",minutes:x.deleted?0:Math.round(Number(x.minutes)||0),area:tlAreaName(x.area),working:x.text||"",done:x.deleted?"Deleted: "+(x.done||""):(x.done||"")};}
function tlSheetSt(t){const s=document.getElementById("tlUrlSt");if(s)s.textContent=t;}
function tlUrlSave(){const i=document.getElementById("tlUrl"),v=String(i&&i.value||"").trim();
  if(v&&!/^https:\/\/script\.google\.com\/.+\/exec$/.test(v)){tlSheetSt("Use the web app link that ends in /exec");return;}
  tlCfgSet({url:v});if(!v){tlSheetSt("Not set");return;}tlSheetSt("Checking");
  fetch(v,{method:"POST",body:JSON.stringify({ping:1})}).then(r=>r.json()).then(j=>{tlSheetSt(j&&j.ok?"Connected":"Not reached");if(j&&j.ok)tlFlush();}).catch(()=>tlSheetSt("Not reached"));}
```
2. Replace the stub `function tlFlush(){}` with:
```js
async function tlFlush(){const url=tlCfg().url;if(!url||tlBusy||!navigator.onLine)return;const Q=tlQueue();if(!Q.length)return;tlBusy=true;const sent=Date.now();
  try{const r=await fetch(url,{method:"POST",body:JSON.stringify({rows:Q.map(({d,x})=>tlRowOf(d,x))})});const j=await r.json();if(!j||!j.ok)throw new Error("sheet");
    const byD={};Q.forEach(({d,x})=>{(byD[d]=byD[d]||[]).push(x.id);});
    Object.entries(byD).forEach(([d,ids])=>{const items=v20all(d).map(y=>y&&ids.includes(y.id)?{...y,sheet:sent,sheetDel:!!y.deleted}:y);state.entries={...state.entries,[d]:{date:d,items}};store.set("entries/"+d,{date:d,items}).catch(fail);});
    tlSheetSt("Connected");render();}
  catch(e){tlSheetSt("Waiting to send: "+tlQueue().length);}finally{tlBusy=false;}}
```
3. In `tlSetRows`, after the `tlRow` line add:
```js
  if(tlOn()&&!document.getElementById("tlSheetRow")){const c=tlCfg();document.getElementById("tlRow").after(el("div",{class:"set-row",id:"tlSheetRow"},
    el("div",{},el("b",{text:"Google Sheet"}),el("span",{class:"hint",id:"tlUrlSt",text:c.url?"Saved":"Not set"})),
    el("input",{id:"tlUrl",class:"tl-in",type:"url",dir:"ltr",placeholder:"Paste the web app link",value:c.url}),
    el("button",{type:"button",class:"btn ghost",id:"tlUrlSave",onclick:tlUrlSave},"Save")));}
```
4. In the wiring block (inside `if(tlOn())`) add: `setInterval(()=>tlFlush(),60000);addEventListener("online",()=>tlFlush());setTimeout(()=>tlFlush(),3000);`
5. Hook line: add `queue:()=>tlQueue().map(q=>q.x.id),flush:()=>tlFlush()`.
6. Create R/app/sheet/TimeLog.gs with exactly:
```js
// Time Log: receives finished sessions from the app. Columns A:F = Date, Start, Minutes, Area, Working on, Done. Column G (hidden) = Id, used to update instead of duplicate.
const SHEET_ID='1yHaoaEBCoSLRUYLRouawy59kKwjCPFz3FU-fW0Vi3-o',TAB='Log';
function doPost(e){const lock=LockService.getScriptLock();lock.waitLock(20000);
  try{const b=JSON.parse((e&&e.postData&&e.postData.contents)||'{}');if(b.ping)return out({ok:true});
    const sh=SpreadsheetApp.openById(SHEET_ID).getSheetByName(TAB);if(!sh)return out({ok:false,error:'No tab named Log'});
    if(!sh.isColumnHiddenByUser(7)){sh.getRange(1,7).setValue('Id');sh.hideColumns(7);}
    const ids=[];(b.rows||[]).forEach(function(r){const v=[r.date,r.start,r.minutes,r.area,r.working,r.done,r.id];
      const f=sh.getRange('G:G').createTextFinder(String(r.id)).matchEntireCell(true).findNext();
      if(f)sh.getRange(f.getRow(),1,1,7).setValues([v]);else sh.appendRow(v);ids.push(r.id);});
    return out({ok:true,ids:ids});}
  catch(err){return out({ok:false,error:String(err)});}
  finally{lock.releaseLock();}}
function doGet(){return out({ok:true});}
function out(o){return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);}
```
7. Create R/app/sheet/SETUP.md with the "What Ahmed clicks" list from the end of this plan, word for word.
8. Write L/v3/r101.js (1300 only, `tl:true,sb:true`), when '2026-12-09T09:00:00'. Seed = r98 seed plus `d.plans['tl-cfg']={url:'https://script.google.com/macros/s/TEST/exec',weekH:90,lastMin:50,lastArea:'project'}` and `d.entries['2026-12-09']={date:'2026-12-09',items:[tlx('2026-12-09','tlq1','brand','Q1',8,30,{done:'q1 done',sheet:undefined})]}` (copy `tlx` from r100; delete the `sheet` key). After `openp`, register:
   `let mode='down';const calls=[];await pg.route('https://script.google.com/**',r=>{if(mode==='down')return r.abort();calls.push(JSON.parse(r.request().postData()||'{}'));return r.fulfill({status:200,contentType:'application/json',headers:{'access-control-allow-origin':'*'},body:'{"ok":true}'});});`
   Assertions (`q1=()=>pg.evaluate("__data.entries['2026-12-09'].items.find(x=>x.id==='tlq1')")`):
   1. runFor 4000, R(300): `(await q1()).sheet` undefined; `__tl.queue()` includes 'tlq1'.
   2. mode='up'; runFor 61000, R(800): calls.length===1; `calls[0].rows[0]` deep-equals `{id:'tlq1',date:'2026-12-09',start:'08:00',minutes:30,area:'Brand',working:'Q1',done:'q1 done'}`; q1().sheet is a number; `__tl.queue()` empty.
   3. `__u33.setPage('log')`, click `.tl-row[data-id="tlq1"]`, fill `.tl-e-done` 'q1 more', click `.tl-e-save`, runFor 1000, R(800): calls.length===2; `calls[1].rows[0].done==='q1 more'` and id 'tlq1'.
   4. click `.tl-row[data-id="tlq1"]`, click `.tl-e-del`, runFor 1000, R(800): last call row minutes 0 and done starts with 'Deleted: '; raw tlq1 sheetDel true.
   5. click `#v3ut .ub-b`, runFor 1000, R(800): last call row minutes 30, done 'q1 more'; raw tlq1 sheetDel false.
   6. `__u33.setPage('timer')`, fill `#tlMin` '2', `#tlWhat` 'Q2', click `#tlStart`, runFor 2*60000+2000, R(500): `__tl.queue()` does not include the new id (waiting for Done); fill `#tlDoneIn` 'q2 done', click `#tlDoneSave`, runFor 1000, R(800): last call row working 'Q2', done 'q2 done', minutes 2.
   7. fill `#tlMin` '1', `#tlWhat` 'Q3', start, runFor 62000: no Done typed; runFor 15*60000+61000, R(800): some call row has working 'Q3' and done ''.
   8. `__u33.setPage('settings')`: `#tlUrl` value 'https://script.google.com/macros/s/TEST/exec'. Fill 'https://example.com/x', click `#tlUrlSave`: `#tlUrlSt` text 'Use the web app link that ends in /exec'. Fill 'https://script.google.com/macros/s/NEW/exec', click `#tlUrlSave`, R(800): some call has `ping===1`; `#tlUrlSt` text 'Connected'; `__data.plans['tl-cfg'].url` ends with '/NEW/exec'.
   9. no errors (filter ERR_FAILED and 'net::'). Shot `tl_settings_1300`.
9. Commands: r98 to r101.

Acceptance: r98 to r101 all PASS; TimeLog.gs and SETUP.md exist.

## Round 5: regression, backup, publish, record (runner)
1. Build and run r98 to r101 plus r63, r96 (Commands below). All PASS.
2. Full suite: `cd A && for f in v3/r*.js; do echo "== $f"; MOCKDATA=A/cut/real.json node $f 2>&1 | grep -E '^(FAIL|==)'; done`. Allowed failures: only the known baseline r1, r1d, r12, r14, r16, r48. Any other FAIL: stop and send it back to the builder.
3. Backup before publish (same method as backup id 50, kind `pre-timerlog-20261209`, collections entries, plans, settings). Record the id.
4. Publish per hub/app.md (build output A/new.html from L/build.py). Verify md5. Lock the upload function, delete the secret.
5. Docs: add a HANDOFF line: "9 Dec: published <version> (Timer + Log only, module67/style67, r98-r101). Rollback = delete version <version> rows (previous 1796131572), or per device Settings > Timer and Log only > Off. Backup id <n>. Data not touched." Add to R/hub/decisions.md: "9 Dec: app = Timer + Log + Gym + Money. Board, Today, War, Time, Plan, Review hidden (flag sb-tl), data kept. Sheet sync via Apps Script, row id in hidden column G." Add one line to R/hub/app.md Architecture: "Timer + Log mode (module67): localStorage sb-tl, off = old app."
6. Copy tests: `cp L/v3/r98.js L/v3/r99.js L/v3/r100.js L/v3/r101.js A/v3/` is done before step 1; after publish commit (Commands).

## What Ahmed clicks (once, about 3 minutes)
1. Open the Google Sheet "Time Log". Menu Extensions, then Apps Script.
2. In Code.gs select everything and delete it. Paste the whole file app/sheet/TimeLog.gs. Press Ctrl+S.
3. Top right: Deploy, then New deployment. Click the gear next to "Select type", choose Web app.
4. Description: Time Log. Execute as: Me. Who has access: Anyone. Click Deploy.
5. Click Authorize access, pick your account, click Advanced, then "Go to Time Log (unsafe)", then Allow. (It is your own script; Google shows this for every personal script.)
6. Copy the Web app link (it ends in /exec). Click Done.
7. In the app: Settings, row "Google Sheet", paste the link, Save. It should say Connected.
If he ever edits the script: Deploy, Manage deployments, pencil, Version: New version, Deploy (the link stays the same).

## Commands
```
A=/tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app
L=/home/user/ahmedfetyan/app/live
cd $L && python3 build.py $A && node --check $A/main.js
cp $L/v3/r98.js $L/v3/r99.js $L/v3/r100.js $L/v3/r101.js $L/v3/h.js $A/v3/
cd $A && for t in r98 r99 r100 r101 r63 r96; do MOCKDATA=$A/cut/real.json node v3/$t.js; done
cd /home/user/ahmedfetyan && git add app/live/module67.js app/live/style67.css app/live/build.py app/live/v3/h.js app/live/v3/r98.js app/live/v3/r99.js app/live/v3/r100.js app/live/v3/r101.js app/sheet app/PLAN_TIMER_LOG.md app/HANDOFF.md hub/decisions.md hub/app.md
git commit -m "Timer + Log only: module67, sheet sync, tests r98-r101"   (end the message with the two attribution lines from the session rules)
```
Commit after each round with the files of that round (message "Timer + Log round N").

## Open questions (need Ahmed)
1. Edit queue: today is Wednesday 9 Dec; the window closes 18:00 Egypt time. Publish today only if it is done before 18:00 or he says "vital"; otherwise it waits for Tue 15 Dec 18:00.

## Suggestions (not built)
- "Add a past session" on Log for time he forgot to start the timer.
- Recent "Working on" texts as one-tap suggestions under the field.
- Hide the Settings rows that belong to the hidden pages.

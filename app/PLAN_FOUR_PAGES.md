# Plan: the board shows four pages (written 10 Dec 2026)

Goal: nav shows only Timer, Projects, Gym, Finance (plus the Settings gear). Timer opens by default. Every other page is removed from nav and routing (code stubbed, data untouched). No "Show retired pages" switch (user change, 10 Dec).

Paths:
- R = /home/user/ahmedfetyan (git repo). L = R/app/live (live build source: build.py reads modules 1-50 from git 933bc86, plus the NEW tuple from disk).
- A = /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app (test kit: test.py mock, v3/h.js, v3/dmlib.js, cut/real.json, Playwright). Tests open A/test.html, so the build is written into A.
- New files: L/module67.js, L/style67.css, L/v3/r69b.js. (L/v3/r69.js already exists, a Today test; do not overwrite it.)

## Decisions (final, do not revisit)
1. Labels: desktop hubs "Timer", "Projects", "Gym", "Finance", "Settings". Phone bottom tabs "Timer", "Projects", "Gym", "Finance"; Settings is the gear in the phone header (existing MMORE single-item behaviour).
2. Icons (existing only): desktop Timer `time`, Projects `more` (grid, as cut1 already uses), Gym `gym`, Finance `money`, Settings `cset`. Phone Timer `mfocus`, Projects `grid`, Gym `mgym`, Finance `mmoney`.
3. "Removed" = not in nav, not routable (any other page id redirects to Timer), its global chrome hidden. Module files stay in the build because render(), state, sync, buckets and workedMin are shared with the four pages; dropping files would break them. No stored data is touched.
4. Hidden global chrome (CSS, body.p4): #pomoFab, #m33Bar (Capture bar), header button "Focus timer", Settings row #m33Row (Simple phone layout, now meaningless). Notification items whose target page is not one of the four are filtered out.
5. Timer is a port of timer/index.html: same areas (Project, Brand, Learning, Other), presets 25/50/90 + any minutes, countdown, End now, "What got done", Save, today/week hours, % of 90 h, area totals, Today list, Sync section. Week starts Saturday. No delete or edit of logged sessions anywhere (billable, append only). Local keys sb-tl-state, sb-tl-entries, sb-tl-run. Sync: `window.__sb.rpc("tl_add",{p_rows})` when window.__sb exists, else fetch to the same URL and key as timer/index.html. Totals count sessions saved in this app only.
6. On load with a finished session already past its end, do not beep (beeped=true at load). When time is up while another page is open: beep once and toast "Time's up: <what>".
7. Projects = one list of non-archived buckets: name, dates, "n of m" done, thin bar. Tap a row opens the existing bkForm(id) sheet. Button "New bucket" opens bkForm(null). No task lists, sprint labels, waterfall, capacity, archive link. The old #bucketSec and every other child of the projects page are hidden by CSS (still rendered, harmless).
8. The date header `#workView .top` is hidden on Timer and Projects. Finance and Gym are untouched.
9. Publish gate: r69b, r66, r67, r68 all PASS. Full suite is run; failures in tests that open retired pages (Today, Review, Time, Habits, Capture) are expected, listed in HANDOFF, and do not block.

---------------------------------------------------------------------
## Section 0. Preflight (runner)
1. `cd R/app/live && git show 933bc86:app/live/module.js | grep -c 'if(!KEEP.includes(p))p="today";'` must print 1.
2. Same with `'if(!KEEP.includes(page))setTimeout(()=>setPage("today"),0);'` must print 1.
3. `ls A/test.py A/v3/h.js A/v3/dmlib.js A/cut/real.json` all exist.
If any check fails, stop and report the output.

## Section 1. build.py wiring (builder)
File L/build.py.
1. Line 6: `NEW=('module65.js','module66.js','style65.css')` becomes `NEW=('module65.js','module66.js','module67.js','style65.css','style67.css')`.
2. Line 99, end of the mod chain: `+'\n'+rd('module66.js'))` becomes `+'\n'+rd('module66.js')+'\n'+rd('module67.js'))`.
3. Line 101, end of the style chain: `+'\n'+rd('style65.css'))` becomes `+'\n'+rd('style65.css')+'\n'+rd('style67.css'))`.
4. After line 105 (the `const focus=workedMin(d)` replace) and before `open(OUT+'/new.html'...)`, insert:
```
# 10 Dec: four pages. Anything not kept goes to Timer.
for _a,_b in [('if(!KEEP.includes(p))p="today";','if(!KEEP.includes(p))p="timer";'),
  ('if(!KEEP.includes(page))setTimeout(()=>setPage("today"),0);','if(!KEEP.includes(page))setTimeout(()=>setPage("timer"),0);'),
  ('const KEEP=["today","projects","gym","finance","progress","settings","sounds"];','const KEEP=["timer","projects","gym","finance","settings"];')]:
    assert s.count(_a)==1,_a;s=s.replace(_a,_b)
```
5. Create empty L/module67.js (`// r67 four pages\n`) and L/style67.css (`/* r67 four pages */\n`) so the build runs. Check: `cd L && python3 build.py A && node --check A/main.js` exits 0.

## Section 2. module67.js part A: nav, routing, default page (builder)
Append to L/module67.js, in this order. All code is top level (same scope as module33, MTABS, HUBS).
1. `const P4=["timer","projects","gym","finance","settings"];`
2. `document.body.classList.add("p4");`
3. `try{localStorage.setItem("sb-bk-hint","1");}catch(e){}` (silences the old bucket tip toast).
4. Desktop hubs:
```
HUBS.splice(0,HUBS.length,
  {id:"timer",name:"Timer",ico:"time",pages:[["timer","Timer"]]},
  {id:"projects",name:"Projects",ico:"more",pages:[["projects","Projects"]]},
  {id:"gym",name:"Gym",ico:"gym",pages:[["gym","Gym"]]},
  {id:"money",name:"Finance",ico:"money",pages:[["finance","Finance"]]},
  {id:"set",name:"Settings",ico:"cset",pages:[["settings","Settings"]]});
```
5. Phone tabs: `const P4_TABS=[["timer","Timer","mfocus",["timer"]],["projects","Projects","grid",["projects"]],["gym","Gym","mgym",["gym"]],["finance","Finance","mmoney",["finance"]]];` then
   `[MTABS,M33_TABS,M33_FULL].forEach(a=>a.splice(0,a.length,...P4_TABS.map(t=>t.slice())));`
   `MMORE.splice(0,MMORE.length,["settings","Settings"]);`
   `M33_PAGES.splice(0,M33_PAGES.length,...P4);`
6. Notifications: `{const _nl67=notifList;notifList=function(){return _nl67().filter(x=>P4.includes(x.go));};}`
7. Settings row: nothing in JS (CSS hides #m33Row).
8. Leave a placeholder comment `// part B timer` and `// part C projects` (Sections 3 and 4 fill them).
9. At the very end of the file (after parts B and C):
```
{const _sp67=setPage;setPage=function(p,...a){if(!P4.includes(p))p="timer";const r=_sp67(p,...a);try{if(p==="timer")t67View();if(p==="projects")p67Proj();}catch(e){console.warn(e);}return r;};}
{const _r67=render;render=function(){_r67();try{if(document.body.dataset.page==="projects")p67Proj();}catch(e){console.warn(e);}};}
try{buildNav();renderMobile();}catch(e){}
setTimeout(()=>{const h=location.hash.slice(1);setPage(P4.includes(h)?h:"timer");},0);
window.__p4={setPage:p=>setPage(p),page:()=>document.body.dataset.page};
```

## Section 3. module67.js part B: Timer page (builder)
Replace `// part B timer` with one block. Port timer/index.html lines 65 to 104 with these exact changes. Names outside the block: only `t67View` (function declaration hoisted at top level: write `function t67View(){T67.view();}` outside the block) and `window.__t67`.
1. `const T67=(function(){ ... return {view,sync}; })();`
2. Inside: constants `AREAS=["Project","Brand","Learning","Other"], PRE=[25,50,90], WEEK_H=90`, `SB` and `SK` copied from timer/index.html line 100. `const q=id=>document.getElementById(id), T0=document.title;`
3. `ls` helper copied (line 67). State: `let S=ls.get("sb-tl-state",{area:"Project",mins:50}),E=ls.get("sb-tl-entries",[]),R=ls.get("sb-tl-run",null),busy=false,beeped=!!(R&&!R.end&&Date.now()>=R.start+R.mins*60000);`
   `save()` writes the three keys. `pad`, `ymd`, `satOf` copied; `t12` renamed `hm12` (avoid the board's t12).
4. `mount()`: if `q("t67")` return. `const tp=document.querySelector('#workView .page[data-page="today"]');if(!tp)return;` Build with `el()` and append to `tp.parentNode`:
```
div.page[data-page=timer][aria-label=Timer][hidden]
  section#t67
    h2.p67-h "Timer"
    div.t67-card#t67Setup
      h3.t67-h "New session"
      input#t67What.t67-in placeholder "What are you working on?" autocomplete off
      div.t67-row#t67Areas
      div.t67-row#t67Mins
      input#t67Min.t67-in type number inputmode numeric min 1 placeholder "Minutes (any)"
      button.t67-btn#t67Go "Start"
    div.t67-card#t67Run hidden
      h3.t67-h#t67RunWhat
      div.t67-big#t67Clock "00:00"
      div.t67-sub#t67RunSub
      button.t67-btn.q#t67Stop "End now"
    div.t67-card#t67Fin hidden
      h3.t67-h#t67FinT "Time's up. What got done?"
      textarea#t67Done.t67-in rows 3 placeholder "Output, in one line"
      button.t67-btn#t67Save "Save"
    div.t67-card
      div.t67-stats: div>b#t67Today "0.0"+span "today h"; div>b#t67Week "0.0"+span "week h"; div>b#t67Pct "0%"+span "of 90 h"
      div.t67-bar > i#t67Bar style width:0
      div.t67-areas#t67AreaSum
    div.t67-card: h3.t67-h "Today"; ul.t67-list#t67List
    details.t67-card#t67SyncBox: summary "Sync"; div.t67-sub#t67Sync; button.t67-btn.q#t67SyncNow "Sync now"
```
   Wire handlers exactly as lines 75 to 80 (ids renamed: what to t67What, minIn to t67Min, go to t67Go, stop to t67Stop, save to t67Save, done to t67Done). chips() uses class `t67-chip` and `t67-chip on`. In Start, after `save()` call `view();tick();`.
5. `view()`: call `mount()` first; if `!q("t67")` return. Same as line 84 to 90 but no setInterval: show/hide setup/run/fin; running sets RunWhat and RunSub (`area+" · "+mins+" min · started "+hm12(...)`) then `tick()`; finished sets FinT and focuses t67Done after 50 ms only when `document.body.dataset.page==="timer"`. When not running set `document.title=T0`. Then drawSetup(), stats(), list().
6. `tick()`: if `!R||R.end` return. `left=R.start+R.mins*60000-Date.now()`. If `left<=0`: if `!beeped` then `beeped=true;beep();toast("Time's up: "+R.what);` then `view();return;`. Else write the clock text exactly as line 87 into `#t67Clock` (if present) and set `document.title=clock+" · "+R.what`.
   `setInterval(tick,1000);` once, inside the IIFE. In Start set `beeped=false`.
7. `beep()` copied (line 82 to 83). stats() and list() copied with ids renamed (sToday to t67Today, sWeek to t67Week, sPct to t67Pct, pbar to t67Bar, sAreas to t67AreaSum, list to t67List, syncSt to t67Sync); 90 becomes WEEK_H. li classes: `t67-li` plus `unsync` when not synced; spans `.w`, `.d`, `.m` as in the original. Empty text "Nothing yet today."
8. `sync()`: same guards as line 101. Build `p_rows` exactly as line 102. If `window.__sb&&window.__sb.rpc`: `const {error}=await window.__sb.rpc("tl_add",{p_rows});ok=!error;` else the fetch from line 102, `ok=r.ok`. If ok mark synced and save(). Wrap in try/catch; `busy=false;list();`.
9. Events: `q` handlers attached in mount(). `addEventListener("online",sync)`; `document.addEventListener("visibilitychange",()=>{if(!document.hidden){view();sync();}})`. No service worker code. No Notification permission code beyond the original line 77 call.
10. Return `{view,sync}`; then outside: `function t67View(){T67.view();}` and `window.__t67={view:()=>T67.view(),sync:()=>T67.sync(),entries:()=>JSON.parse(localStorage.getItem("sb-tl-entries")||"[]")};` and call `T67.view();sync` once: `setTimeout(()=>{T67.view();T67.sync();},0);`
11. No delete, edit or remove control anywhere in #t67.

## Section 4. module67.js part C: Projects (builder)
Replace `// part C projects` with:
```
function p67Proj(){const pg=document.querySelector('.page[data-page="projects"]');if(!pg)return;
  let sec=document.getElementById("p67Proj");if(!sec){sec=el("section",{id:"p67Proj",class:"p67","aria-label":"Projects"});pg.prepend(sec);}
  const L=bkList().filter(b=>!b.archived).sort(<same comparator as module6.js renderBuckets line 105>);
  const rows=L.map(b=>{const kids=bkKids(b.id),done=kids.filter(k=>k.done).length,pct=kids.length?Math.round(done/kids.length*100):0,paused=b.bState==="paused";
    const dates=<same expression as module6.js bkCard line 86 for a non-none bucket>;
    return el("button",{type:"button",class:"p67-row"+(paused?" paused":""),"data-bk":b.id,style:"--bk:"+(b.bColor||BK_COL[0]),onclick:()=>bkForm(b.id)},
      el("span",{class:"p67-name",text:b.title||"Bucket"}),
      el("span",{class:"p67-dates",text:dates}),
      el("span",{class:"p67-prog",text:(kids.length?done+" of "+kids.length:"No tasks yet")+(paused?" · Paused":"")}),
      el("span",{class:"p67-bar","aria-hidden":"true"},el("i",{style:"width:"+pct+"%"})));});
  rc(sec,el("h2",{class:"p67-h",text:"Projects"}),
    rows.length?el("div",{class:"p67-list"},...rows):el("p",{class:"hint p67-empty",text:"No projects yet."}),
    el("button",{type:"button",class:"btn ghost p67-new",onclick:()=>bkForm(null)},"New bucket"));}
```
Copy the comparator and dates expression literally from module6.js (lines 105 and 86); do not invent new ones.

## Section 5. style67.css (builder)
Write L/style67.css. Board variables only (--surface, --ink, --muted, --line, --md-primary, --accent). No new colours, no em dashes.
```
body.p4 #pomoFab,body.p4 #m33Bar,body.p4 #m33Row,body.p4 .m-acts .m-ib[aria-label="Focus timer"]{display:none!important}
body.p4.m33 .m-nav,body.p4.m1 .m-nav{grid-template-columns:repeat(4,1fr)}
body.p4[data-page="timer"] #workView .top,body.p4[data-page="projects"] #workView .top{display:none!important}
body.p4 .page[data-page="projects"]>:not(#p67Proj){display:none!important}
body.m1 .p67-h{display:none}
.p67-h{font-size:22px;font-weight:600;margin:8px 0 14px}
#t67,.p67{max-width:560px;margin:0 auto;padding:0 16px 96px}
.t67-card{background:var(--surface);border-radius:18px;padding:16px;margin:0 0 12px;box-shadow:inset 0 0 0 .5px color-mix(in oklab,var(--ink) 12%,transparent);-webkit-backdrop-filter:blur(14px);backdrop-filter:blur(14px)}
.t67-card[hidden]{display:none}
.t67-h{font-size:15px;font-weight:600;color:var(--muted);margin:0 0 12px}
.t67-in{width:100%;box-sizing:border-box;padding:12px;border-radius:12px;border:0;background:color-mix(in oklab,var(--ink) 5%,transparent);color:var(--ink);font:inherit;box-shadow:inset 0 0 0 .5px color-mix(in oklab,var(--ink) 18%,transparent)}
.t67-row{display:flex;gap:8px;flex-wrap:wrap;margin:10px 0}
.t67-chip{flex:1;min-width:70px;min-height:44px;padding:8px;border-radius:999px;border:0;background:transparent;color:var(--ink);font:inherit;font-size:14px;box-shadow:inset 0 0 0 .5px color-mix(in oklab,var(--ink) 18%,transparent);cursor:pointer}
.t67-chip.on{background:color-mix(in oklab,var(--md-primary,var(--accent)) 16%,transparent);box-shadow:inset 0 0 0 1px var(--md-primary,var(--accent))}
.t67-btn{display:block;width:100%;min-height:48px;margin-top:8px;border-radius:14px;border:0;background:color-mix(in oklab,var(--md-primary,var(--accent)) 16%,transparent);color:var(--ink);font:600 16px/1 inherit;cursor:pointer}
.t67-btn.q{background:transparent;color:var(--muted);font-weight:500;box-shadow:inset 0 0 0 .5px color-mix(in oklab,var(--ink) 18%,transparent)}
.t67-big{font:300 64px/1 ui-monospace,SFMono-Regular,Menlo,monospace;text-align:center;margin:8px 0 4px;font-variant-numeric:tabular-nums}
.t67-sub{color:var(--muted);font-size:13px;text-align:center;min-height:18px}
.t67-stats{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;text-align:center}
.t67-stats b{display:block;font-size:22px;font-weight:600;font-variant-numeric:tabular-nums}.t67-stats span{color:var(--muted);font-size:12px}
.t67-bar,.p67-bar{display:block;height:4px;border-radius:4px;overflow:hidden;background:color-mix(in oklab,var(--ink) 10%,transparent);margin:12px 0 4px}
.t67-bar i{display:block;height:100%;background:var(--md-primary,var(--accent))}
.p67-bar i{display:block;height:100%;background:var(--bk,var(--md-primary,var(--accent)))}
.t67-areas{display:flex;gap:12px;flex-wrap:wrap;color:var(--muted);font-size:13px;margin-top:8px}.t67-areas b{color:var(--ink)}
.t67-list{list-style:none;margin:0;padding:0}
.t67-li{padding:10px 0;border-top:.5px solid color-mix(in oklab,var(--ink) 12%,transparent);display:grid;grid-template-columns:1fr auto;gap:2px 10px}
.t67-li:first-child{border-top:0}.t67-li .d{color:var(--muted);font-size:13px;grid-column:1}.t67-li .m{color:var(--muted);font-size:13px;grid-row:1/3;grid-column:2;align-self:center}
.t67-li.unsync .m::after{content:" \00b7";color:var(--warn,#d9a46b)}
#t67SyncBox summary{cursor:pointer;color:var(--muted);font-size:13px}
.p67-list{display:flex;flex-direction:column;gap:10px}
.p67-row{all:unset;box-sizing:border-box;display:grid;grid-template-columns:1fr auto;gap:4px 10px;padding:14px 16px;border-radius:18px;background:var(--surface);cursor:pointer;box-shadow:inset 0 0 0 .5px color-mix(in oklab,var(--ink) 12%,transparent)}
.p67-row.paused{opacity:.6}
.p67-name{font-weight:600;grid-column:1}.p67-dates{color:var(--muted);font-size:13px;grid-column:1}
.p67-prog{color:var(--muted);font-size:13px;grid-column:2;grid-row:1/3;align-self:center;font-variant-numeric:tabular-nums}
.p67-row .p67-bar{grid-column:1/3;margin:6px 0 0}
.p67-new{margin-top:14px;width:100%}
```

## Section 6. Test L/v3/r69b.js (builder)
Structure of r66.js. `const {openp,run,shot}=require('./h.js');const {load}=require('./dmlib.js');` same `ok` helper. when `'2026-12-10T10:00:00'`.
Seed: `const d=load();Object.assign(d.tasks,{bk_t1:{title:'Test bucket',bucket:true,bStart:'2026-12-01',bEnd:'2026-12-20',bState:'active',bColor:'#2563EB',order:1},bk_k1:{title:'k one',parent:'bk_t1',done:true,order:1},bk_k2:{title:'k two',parent:'bk_t1',done:false,order:2}});` real = JSON.stringify(d).
Runs: `[[390,{m33:true}],[390,{}],[1300,{}]]`; each `openp(b,w,{when,sb:true,real,...o})`. Right after open: `await pg.evaluate("window.__tl=[];window.__sb.rpc=async(n,a)=>{if(window.__tlFail)return {data:null,error:{message:'x'}};window.__tl.push([n,a]);return {data:null,error:null};}")`. Helper `R=ms=>pg.clock.runFor(ms)`; `go=p=>pg.evaluate(`__p4.setPage('${p}')`).then(()=>R(400))`.
Assertions (in order):
1. `__p4.page()==='timer'` and `.page[data-page="timer"]` visible.
2. Width 1300: texts of `#pageTabs .ptab .tname` equal `["Timer","Projects","Gym","Finance","Settings"]`. Width 390: `#mNav .m-tab` count 4 and their innerText trimmed equal `["Timer","Projects","Gym","Finance"]`.
3. For each of `today, progress, health, time, sounds, brain, wins, linkedin, roadmap`: `go(p)` then `__p4.page()==='timer'`.
4. `#t67 button` texts contain none of "Delete", "Remove", "Edit".
5. Fill `#t67What` "Write case study"; click `#t67Areas .t67-chip` with text "Brand"; click first `#t67Mins .t67-chip`; click `#t67Go`; R(200): `#t67Run` visible, `#t67Clock` text "25:00", `#t67Setup` hidden.
6. R(60000): `#t67Clock` text "24:00".
7. `go('gym')`, R(5000), `go('timer')`: `#t67Run` visible (session survives page switch).
8. R(25*60000): `#t67Fin` visible, `#t67FinT` text starts with "Time's up."
9. Fill `#t67Done` "Draft done"; click `#t67Save`; R(500): `window.__tl.length===1`, `__tl[0][0]==='tl_add'`, row = `__tl[0][1].p_rows[0]` has minutes 25, area 'Brand', what 'Write case study', done 'Draft done', typeof start_ms 'number', typeof id 'string'.
10. `#t67List li.t67-li` count 1, text contains "Write case study" and "25 min"; `#t67Today` text "0.4"; `#t67Week` text "0.4"; `__t67.entries()[0].synced===true`.
11. `window.__tlFail=true`; fill `#t67What` "Second"; click second `#t67Mins .t67-chip` (50); click `#t67Go`; R(10*60000); click `#t67Stop`; R(200): `#t67FinT` text starts with "Ended."; click `#t67Save`; R(500): `__t67.entries()[1].minutes===10`, `.synced===false`, `#t67List li.unsync` count 1, `#t67Today` text "0.6".
12. `window.__tlFail=false`; `pg.evaluate("document.getElementById('t67SyncBox').open=true")`; click `#t67SyncNow`; R(500): `__t67.entries().every(e=>e.synced)` and `#t67Sync` text "All saved. The sheet updates by itself."
13. `const before=await pg.evaluate("JSON.stringify(window.__data.tasks)")`; `go('projects')`: `#p67Proj .p67-row` count equals `Object.values(__data.tasks).filter(t=>t&&t.bucket&&!t.archived).length`; row `[data-bk="bk_t1"]` `.p67-prog` text "1 of 2", `.p67-bar i` style width "50%", `.p67-dates` text contains "Dec" and " to "; `#bucketSec` not visible; `.page[data-page="projects"]` innerText does not match `/Sprint|Waterfall|Capacity|Outside sprints/`.
14. Click `[data-bk="bk_t1"]`; R(400): `.ps-sheet h2` text "Edit bucket"; click `.ps-sh-x`; R(400). `JSON.stringify(__data.tasks)===before`.
15. `go('gym')`: `#gymView` visible. `go('finance')`: `#finBody` visible.
16. Width 390 only: `#m33Bar` not visible, `#pomoFab` not visible, `.m-ib[aria-label="Focus timer"]` not visible; click `.m-acts .m-ib:last-child`, R(400): `__p4.page()==='settings'`; `#m33Row` not visible.
17. Width 1300 only: `#workView .top` not visible on timer (after `go('timer')`).
18. Screenshots `four_timer_<w>`, `four_proj_<w>` full page (suffix `m33` for the first 390 run).
19. `pg.errs.filter(x=>!x.includes('ERR_FAILED')).length===0`.

## Section 7. Build and test (runner)
```
cd /home/user/ahmedfetyan/app/live && python3 build.py /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app && node --check /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app/main.js
cp /home/user/ahmedfetyan/app/live/v3/r69b.js /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app/v3/
cd /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app && MOCKDATA=/tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app/cut/real.json node v3/r69b.js
cd /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app && for t in r66 r67 r68; do MOCKDATA=/tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app/cut/real.json node v3/$t.js; done
```
Gate: every line PASS. r66 to r68 call `__g5.open()` which must still work; if they fail only because the start page is now Timer, the builder adds `await pg.evaluate("__p4.setPage('gym')");await pg.clock.runFor(400);` right after openp in those files and nothing else. Then run the full suite once and list failing files in HANDOFF (Decision 9). Report fails to the builder; escalate to architect after two failed fixes.

## Section 8. Backup, publish, docs, commit (runner)
1. Backup (Supabase MCP execute_sql, project nycgqujjlwwhomuuudnx), before publish:
   `select column_name from information_schema.columns where table_schema='public' and table_name='backups' order by ordinal_position;` If it lists owner, kind, data run
   `insert into public.backups(owner,kind,data) select owner,'pre-four-pages-20261210',jsonb_object_agg(col,docs) from (select owner,col,jsonb_object_agg(id,data) docs from public.docs group by owner,col) t group by owner returning id, kind;`
   Also record `select count(*) from public.time_log;` (no change expected). Record the backup id. If columns differ, stop and report.
2. Publish A/main.js build per hub/app.md "Publish flow". Record the new version.
3. Rollback: delete the new version rows in app_code (previous live 1796828778). Data rollback only if ever needed: restore from the backup id.
4. Docs: hub/app.md line 5 becomes `- Four pages (module67, 10 Dec): Timer (default), Projects, Gym, Finance; Settings via the gear. Other pages are unreachable, their data is kept. Phone shows the same four tabs.` Update the "Latest live" line in Rollback. Add to hub/decisions.md: `- 10 Dec 2026: board cut to four pages (Timer, Projects, Gym, Finance). Others removed from nav and routing, code kept as stubs, data untouched. Backup <id>.` Add a HANDOFF line with version, backup id, rollback, failing old tests.
5. Commit:
```
cd /home/user/ahmedfetyan && git add app/live/build.py app/live/module67.js app/live/style67.css app/live/v3/r69b.js app/live/v3/r66.js app/live/v3/r67.js app/live/v3/r68.js app/PLAN_FOUR_PAGES.md hub/app.md hub/decisions.md app/HANDOFF.md && git commit -m "Board: four pages (Timer, Projects, Gym, Finance), module67

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01MKQMY936nf8F3hnvnAFzUb"
```

## Open questions (need Ahmed)
1. Queue: today is Thursday, outside the Tue 18:00 to Wed 18:00 window and not "vital". Build now and publish now, or build now and publish in the window?
2. Timer totals count only sessions saved in the board. Sessions from the standalone Timer app are not pulled (no read rpc on time_log). Add a read rpc later?
3. Physically deleting retired module files needs a dependency audit (architect round). This plan keeps them as unreachable stubs. OK?

## Addendum (10 Dec, main session)
- Ahmed marked this change vital: publish as soon as the gate passes.
- Totals count sessions saved in this app only (decision 5 stands). No read rpc for now.

// r67 four pages
const P4=["timer","projects","gym","finance","settings"];
document.body.classList.add("p4");
try{localStorage.setItem("sb-bk-hint","1");}catch(e){}
HUBS.splice(0,HUBS.length,
  {id:"timer",name:"Timer",ico:"time",pages:[["timer","Timer"]]},
  {id:"projects",name:"Projects",ico:"more",pages:[["projects","Projects"]]},
  {id:"gym",name:"Gym",ico:"gym",pages:[["gym","Gym"]]},
  {id:"money",name:"Finance",ico:"money",pages:[["finance","Finance"]]},
  {id:"set",name:"Settings",ico:"cset",pages:[["settings","Settings"]]});
const P4_TABS=[["timer","Timer","mfocus",["timer"]],["projects","Projects","grid",["projects"]],["gym","Gym","mgym",["gym"]],["finance","Finance","mmoney",["finance"]]];
[MTABS,M33_TABS,M33_FULL].forEach(a=>a.splice(0,a.length,...P4_TABS.map(t=>t.slice())));
MMORE.splice(0,MMORE.length,["settings","Settings"]);
M33_PAGES.splice(0,M33_PAGES.length,...P4);
{const _nl67=notifList;notifList=function(){return _nl67().filter(x=>P4.includes(x.go));};}
const T67=(function(){
  const AREAS=["Project","Brand","Learning","Other"],PRE=[25,50,90],WEEK_H=90;
  const SB="https://nycgqujjlwwhomuuudnx.supabase.co",SK="sb_publishable_TsoK2XSajUiINQtl-st1_g_Y-ykHIBR";
  const q=id=>document.getElementById(id),T0=document.title;
  const ls={get(k,d){try{const v=localStorage.getItem(k);return v==null?d:JSON.parse(v)}catch(e){return d}},set(k,v){try{localStorage.setItem(k,JSON.stringify(v))}catch(e){}}};
  let S=ls.get("sb-tl-state",{area:"Project",mins:50}),E=ls.get("sb-tl-entries",[]),R=ls.get("sb-tl-run",null),busy=false,beeped=!!(R&&!R.end&&Date.now()>=R.start+R.mins*60000);
  const save=()=>{ls.set("sb-tl-state",S);ls.set("sb-tl-entries",E);ls.set("sb-tl-run",R)};
  const pad=n=>String(n).padStart(2,"0"),ymd=d=>d.getFullYear()+"-"+pad(d.getMonth()+1)+"-"+pad(d.getDate());
  const hm12=d=>{let h=d.getHours(),m=pad(d.getMinutes());return (h%12||12)+":"+m+" "+(h<12?"am":"pm")};
  const satOf=d=>{const x=new Date(d.getFullYear(),d.getMonth(),d.getDate());x.setDate(x.getDate()-((x.getDay()+1)%7));return x};
  function chips(box,items,cur,fn,fmt){box.replaceChildren(...items.map(v=>{const b=document.createElement("button");b.className="t67-chip"+(v===cur?" on":"");b.textContent=fmt?fmt(v):v;b.onclick=()=>fn(v);return b}))}
  function drawSetup(){chips(q("t67Areas"),AREAS,S.area,v=>{S.area=v;save();drawSetup()});chips(q("t67Mins"),PRE,S.mins,v=>{S.mins=v;q("t67Min").value="";save();drawSetup()},v=>v+" min")}
  function mount(){
    if(q("t67"))return;
    const tp=document.querySelector('#workView .page[data-page="today"]');if(!tp)return;
    const card=(id,hid,...k)=>{const d=el("div",{class:"t67-card",id:id},...k);if(hid)d.hidden=true;return d;};
    const sec=el("section",{id:"t67"},
      el("h2",{class:"p67-h",text:"Timer"}),
      card("t67Setup",false,
        el("h3",{class:"t67-h",text:"New session"}),
        el("input",{id:"t67What",class:"t67-in",placeholder:"What are you working on?",autocomplete:"off"}),
        el("div",{class:"t67-row",id:"t67Areas"}),
        el("div",{class:"t67-row",id:"t67Mins"}),
        el("input",{id:"t67Min",class:"t67-in",type:"number",inputmode:"numeric",min:"1",placeholder:"Minutes (any)"}),
        el("button",{class:"t67-btn",id:"t67Go",type:"button",text:"Start"})),
      card("t67Run",true,
        el("h3",{class:"t67-h",id:"t67RunWhat"}),
        el("div",{class:"t67-big",id:"t67Clock",text:"00:00"}),
        el("div",{class:"t67-sub",id:"t67RunSub"}),
        el("button",{class:"t67-btn q",id:"t67Stop",type:"button",text:"End now"})),
      card("t67Fin",true,
        el("h3",{class:"t67-h",id:"t67FinT",text:"Time's up. What got done?"}),
        el("textarea",{id:"t67Done",class:"t67-in",rows:"3",placeholder:"Output, in one line"}),
        el("button",{class:"t67-btn",id:"t67Save",type:"button",text:"Save"})),
      card(null,false,
        el("div",{class:"t67-stats"},
          el("div",null,el("b",{id:"t67Today",text:"0.0"}),el("span",{text:"today h"})),
          el("div",null,el("b",{id:"t67Week",text:"0.0"}),el("span",{text:"week h"})),
          el("div",null,el("b",{id:"t67Pct",text:"0%"}),el("span",{text:"of 90 h"}))),
        el("div",{class:"t67-bar"},el("i",{id:"t67Bar",style:"width:0"})),
        el("div",{class:"t67-areas",id:"t67AreaSum"})),
      card(null,false,el("h3",{class:"t67-h",text:"Today"}),el("ul",{class:"t67-list",id:"t67List"})),
      el("details",{class:"t67-card",id:"t67SyncBox"},
        el("summary",{text:"Sync"}),
        el("div",{class:"t67-sub",id:"t67Sync"}),
        el("button",{class:"t67-btn q",id:"t67SyncNow",type:"button",text:"Sync now"})));
    const pg=el("div",{class:"page","data-page":"timer","aria-label":"Timer"},sec);pg.hidden=true;
    tp.parentNode.appendChild(pg);
    q("t67Min").oninput=()=>{const v=parseInt(q("t67Min").value);if(v>0){S.mins=v;save();chips(q("t67Mins"),PRE,-1,()=>{},v=>v+" min")}};
    q("t67Go").onclick=()=>{const w=q("t67What").value.trim();if(!w){q("t67What").focus();return}
      R={id:Date.now().toString(36)+Math.random().toString(36).slice(2,6),what:w,area:S.area,mins:S.mins,start:Date.now()};q("t67What").value="";beeped=false;save();view();tick();try{Notification&&Notification.permission==="default"&&Notification.requestPermission()}catch(e){}};
    q("t67Stop").onclick=()=>{if(!R)return;R.end=Date.now();save();view()};
    q("t67Save").onclick=()=>{if(!R)return;const end=R.end||Math.min(Date.now(),R.start+R.mins*60000);const used=Math.max(1,Math.round((end-R.start)/60000));
      E.push({id:R.id,start:R.start,minutes:used,area:R.area,what:R.what,done:q("t67Done").value.trim(),synced:false});R=null;q("t67Done").value="";save();view();sync()};
    q("t67SyncNow").onclick=sync;
  }
  function beep(){try{navigator.vibrate&&navigator.vibrate([300,150,300,150,300]);const a=new AudioContext(),o=a.createOscillator(),g=a.createGain();o.frequency.value=660;o.connect(g);g.connect(a.destination);g.gain.setValueAtTime(.25,a.currentTime);g.gain.exponentialRampToValueAtTime(.001,a.currentTime+1.2);o.start();o.stop(a.currentTime+1.2)}catch(e){}
    try{if(Notification.permission==="granted")new Notification("Time's up",{body:R?R.what:""})}catch(e){}}
  function view(){
    mount();if(!q("t67"))return;
    const running=R&&!R.end&&Date.now()<R.start+R.mins*60000,finished=R&&!running;
    q("t67Setup").hidden=!!R;q("t67Run").hidden=!running;q("t67Fin").hidden=!finished;
    if(running){q("t67RunWhat").textContent=R.what;q("t67RunSub").textContent=R.area+" · "+R.mins+" min · started "+hm12(new Date(R.start));tick();}
    else document.title=T0;
    if(finished){q("t67FinT").textContent=(R.end?"Ended. ":"Time's up. ")+"What got done on "+R.what+"?";setTimeout(()=>{if(document.body.dataset.page==="timer")q("t67Done").focus()},50)}
    drawSetup();stats();list();
  }
  function tick(){
    if(!R||R.end)return;
    const left=R.start+R.mins*60000-Date.now();
    if(left<=0){if(!beeped){beeped=true;beep();toast("Time's up: "+R.what);}view();return;}
    const s=Math.ceil(left/1000),c=(s>=3600?Math.floor(s/3600)+":":"")+pad(Math.floor(s%3600/60))+":"+pad(s%60);
    const ck=q("t67Clock");if(ck)ck.textContent=c;
    document.title=c+" · "+R.what;
  }
  setInterval(tick,1000);
  function stats(){const now=new Date(),td=ymd(now),ws=satOf(now).getTime(),we=ws+7*864e5;let t=0,w=0;const a={};
    E.forEach(e=>{const d=new Date(e.start);if(ymd(d)===td)t+=e.minutes;if(e.start>=ws&&e.start<we){w+=e.minutes;a[e.area]=(a[e.area]||0)+e.minutes}});
    q("t67Today").textContent=(t/60).toFixed(1);q("t67Week").textContent=(w/60).toFixed(1);const p=Math.round(w/60/WEEK_H*100);q("t67Pct").textContent=p+"%";q("t67Bar").style.width=Math.min(100,p)+"%";
    q("t67AreaSum").replaceChildren(...AREAS.filter(k=>a[k]).map(k=>{const s=document.createElement("span");s.append(k+" ");const b=document.createElement("b");b.textContent=(a[k]/60).toFixed(1)+" h";s.append(b);return s}))}
  function list(){
    if(!q("t67List"))return;
    const td=ymd(new Date()),xs=E.filter(e=>ymd(new Date(e.start))===td).reverse();
    q("t67List").replaceChildren(...(xs.length?xs.map(e=>{const li=document.createElement("li");li.className="t67-li"+(e.synced?"":" unsync");
      const w=document.createElement("span");w.className="w";w.textContent=e.what;const d=document.createElement("span");d.className="d";d.textContent=hm12(new Date(e.start))+" · "+e.area+(e.done?" · "+e.done:"");
      const m=document.createElement("span");m.className="m";m.textContent=e.minutes+" min";li.append(w,m,d);return li}):[Object.assign(document.createElement("li"),{className:"t67-li",textContent:"Nothing yet today."})]));
    const n=E.filter(e=>!e.synced).length;q("t67Sync").textContent=n?n+" waiting to send.":"All saved. The sheet updates by itself."}
  async function sync(){
    if(busy||!navigator.onLine)return list();const xs=E.filter(e=>!e.synced);if(!xs.length)return list();busy=true;
    try{
      const p_rows=xs.map(e=>({id:e.id,start_ms:e.start,minutes:e.minutes,area:e.area,what:e.what,done:e.done}));let ok=false;
      if(window.__sb&&window.__sb.rpc){const {error}=await window.__sb.rpc("tl_add",{p_rows});ok=!error;}
      else{const r=await fetch(SB+"/rest/v1/rpc/tl_add",{method:"POST",headers:{apikey:SK,Authorization:"Bearer "+SK,"Content-Type":"application/json"},body:JSON.stringify({p_rows})});ok=r.ok;}
      if(ok){xs.forEach(e=>e.synced=true);save()}
    }catch(e){}
    busy=false;list();
  }
  addEventListener("online",sync);
  document.addEventListener("visibilitychange",()=>{if(!document.hidden){view();sync();}});
  return {view,sync};
})();
function t67View(){T67.view();}
window.__t67={view:()=>T67.view(),sync:()=>T67.sync(),entries:()=>JSON.parse(localStorage.getItem("sb-tl-entries")||"[]")};
setTimeout(()=>{T67.view();T67.sync();},0);
function p67Proj(){const pg=document.querySelector('.page[data-page="projects"]');if(!pg)return;
  let sec=document.getElementById("p67Proj");if(!sec){sec=el("section",{id:"p67Proj",class:"p67","aria-label":"Projects"});pg.prepend(sec);}
  const L=bkList().filter(b=>!b.archived).sort((a,b)=>(a.bState==="paused")-(b.bState==="paused")||(a.bStart?0:1)-(b.bStart?0:1)||String(a.bStart||"").localeCompare(String(b.bStart||""))||String(a.title).localeCompare(String(b.title)));
  const rows=L.map(b=>{const kids=bkKids(b.id),done=kids.filter(k=>k.done).length,pct=kids.length?Math.round(done/kids.length*100):0,paused=b.bState==="paused";
    const dates=(b.bStart||b.bEnd?(bkShort(b.bStart)||"")+(b.bStart&&b.bEnd?" to ":"")+(b.bEnd?(b.bStart?"":"Until ")+bkShort(b.bEnd):""):"No dates");
    return el("button",{type:"button",class:"p67-row"+(paused?" paused":""),"data-bk":b.id,style:"--bk:"+(b.bColor||BK_COL[0]),onclick:()=>bkForm(b.id)},
      el("span",{class:"p67-name",text:b.title||"Bucket"}),
      el("span",{class:"p67-dates",text:dates}),
      el("span",{class:"p67-prog",text:(kids.length?done+" of "+kids.length:"No tasks yet")+(paused?" · Paused":"")}),
      el("span",{class:"p67-bar","aria-hidden":"true"},el("i",{style:"width:"+pct+"%"})));});
  rc(sec,el("h2",{class:"p67-h",text:"Projects"}),
    rows.length?el("div",{class:"p67-list"},...rows):el("p",{class:"hint p67-empty",text:"No projects yet."}),
    el("button",{type:"button",class:"btn ghost p67-new",onclick:()=>bkForm(null)},"New bucket"));}
{const _sp67=setPage;setPage=function(p,...a){if(!P4.includes(p))p="timer";const r=_sp67(p,...a);try{if(p==="timer")t67View();if(p==="projects")p67Proj();}catch(e){console.warn(e);}return r;};}
{const _r67=render;render=function(){_r67();try{if(document.body.dataset.page==="projects")p67Proj();}catch(e){console.warn(e);}};}
try{buildNav();renderMobile();}catch(e){}
setTimeout(()=>{const h=location.hash.slice(1);setPage(P4.includes(h)?h:"timer");},0);
window.__p4={setPage:p=>setPage(p),page:()=>document.body.dataset.page};

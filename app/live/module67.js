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
// part B timer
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

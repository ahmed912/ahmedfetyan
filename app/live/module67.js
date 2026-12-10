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
// part C projects
{const _sp67=setPage;setPage=function(p,...a){if(!P4.includes(p))p="timer";const r=_sp67(p,...a);try{if(p==="timer")t67View();if(p==="projects")p67Proj();}catch(e){console.warn(e);}return r;};}
{const _r67=render;render=function(){_r67();try{if(document.body.dataset.page==="projects")p67Proj();}catch(e){console.warn(e);}};}
try{buildNav();renderMobile();}catch(e){}
setTimeout(()=>{const h=location.hash.slice(1);setPage(P4.includes(h)?h:"timer");},0);
window.__p4={setPage:p=>setPage(p),page:()=>document.body.dataset.page};

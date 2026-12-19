// r68 gym rhythm: Day 1, Day 2, Rest, Day 3, Day 4, Rest. Same exercises, cardio goal on rest days. No data writes.
GYM[7].sl[2]=GYM[0].sl[2];
[7,8,9,10].forEach(i=>{if(GYM[i]&&GYM[i].g.indexOf("مشي في أيام الراحة")<0)GYM[i].g+=" · مشي في أيام الراحة";});
G4_KCAL[0]="٢٢٠٠";G4_KCAL[1]="٢٢٥٠";{const _pt=gProteinT;gProteinT=function(){return gGoal().proteinT||160;};}
const G68_A=[["٥:١٥ الصبح","بعد الفجر","٣ بيضات كاملين"],["٨ الصبح","بريك الشغل","٥٠ جرام شوفان وفاكهة"],["١٢ الضهر","الغدا","٢٠٠ جرام فراخ (نيّة)، و٢٠٠ جرام رز أو بطاطا مسلوقة، وسلطة كبيرة، ومعلقة زيت زيتون"],["٤:١٥ العصر","الجيم",""],["٥:٤٥ المغرب","بعد الجيم","١٥٠ جرام بطاطا مسلوقة و٣ بيضات"],["٨:٣٠ بالليل","العشا","٢٠٠ جرام قريش، وخضار، وعلبة زبادي"],["١٠:٣٠ بالليل","قبل النوم","١٠٠ جرام قريش، وفاكهة، و٢٥ جرام لوز أو عين جمل"]];
const G68_F="الفاكهة: جوافة، برتقال، يوسفي، موزة، كمثرى، فراولة.";
const G68_B=[["قبل الفجر","السحور","٣ بيضات، و٥٠ جرام شوفان أو نص رغيف بلدي، وزبادي، وخيار، ومية كتير"],["المغرب","الفطار مع أهلك","تمرتين ومية وشوربة، وبعدها ٢٠٠ جرام لحمة أو فراخ، و٦ معالق رز أو ٨ لـ ١٠ صوابع محشي أو طبق مكرونة متوسط، وسلطة كبيرة"],["بعد الفطار بساعتين ونص","خفيف","٢٠٠ جرام قريش، وفاكهة، وزبادي"]];
const G68_BL=["من غير دهن بتضيفه انت (زيت سلطة، مكسرات، سمنة زيادة).","خد من فوق الحلة، وشيل الدهن اللي باين من اللحمة.","الجيم: خليه يوم راحة وامشي ٣٠ دقيقة بعد الفطار، أو اتمرن الساعة ٨.","يومين صيام على الأقل في الأسبوع."];
const G68_RULES=["البيض دايمًا كامل، اسلق لـ ٣ أو ٤ أيام.","الفراخ ٢٠٠ جرام في اليوم بالكتير.","يوم الراحة: من غير بطاطا بعد الجيم، والبيض زي ما هو.","لو اتأخرت في الجيم: ٣ بيضات و١٠٠ جرام بطاطا و١٠٠ جرام قريش.","أكل بيت في يوم مش صيام: الرز ٤ معالق، المحشي ٦ لـ ٨ صوابع، وشيل البطاطا بعد الجيم والمكسرات والزيت."];

function g68Rows(a){return el("ul",{class:"g68-meals"},...a.map(m=>el("li",{},el("b",{text:m[0]}),el("span",{text:m[1]+(m[2]?": "+m[2]:"")}))));}
function g68Diet(){return el("details",{class:"g-rules g68-diet"},el("summary",{text:"خطة الأكل"}),el("div",{class:"g68-h",text:"اليوم العادي"}),g68Rows(G68_A),el("div",{class:"g68-fr",text:G68_F}),el("div",{class:"g68-h",text:"يوم الصيام وأكل البيت"}),g68Rows(G68_B),el("ul",{class:"g68-dr"},...G68_BL.map(r=>el("li",{text:r}))),el("div",{class:"g68-h",text:"القواعد"}),el("ul",{class:"g68-dr"},...G68_RULES.map(r=>el("li",{text:r}))));}
{const _gt=gToday;gToday=function(){const out=_gt();try{
  const c=g6Cycle(iso(new Date()));
  const tg=out.findIndex(n=>n&&n.querySelector&&n.querySelector(".g4-target"));
  if(tg>=0)out.splice(tg+1,0,g68Diet());
  const wk=out.findIndex(n=>n&&n.classList&&n.classList.contains("g5-week"));
  if(wk>=0)out.splice(wk+1,0,el("div",{class:"g68-rhythm",text:"اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · راحة"}));
  if((c.last===1||c.last===3)&&c.done[c.last]){
    const li=out.findIndex(n=>n&&n.classList&&n.classList.contains("g5-list"));
    if(li>=0)out.splice(li,0,el("div",{class:"g68-rest"},el("div",{text:"راحة: مشي ٣٠ لـ ٤٥ دقيقة"}),el("div",{class:"g68-potato",text:"النهارده: من غير بطاطا بعد الجيم، والبيض زي ما هو"})));}
  }catch(e){console.warn(e);}return out;};}
if(window.__g5)Object.assign(window.__g5,{idx:G4_IDX.slice(),gym:()=>GYM,stubSess:f=>{gSessions=f;renderGym();}});

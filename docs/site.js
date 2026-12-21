const $ = id => document.getElementById(id);
const themes = [
  ["Standard", "#85888e", 6, 8], ["Slate", "#7897c7", 6, 8],
  ["Sage", "#609d86", 4, 4], ["Amber", "#c18a4b", 8, 12]
];
const periods = ["Day","Week","Month"];
const state = { style:"outline", selected:0, period:"Week", open:false, disabled:false };
const root = document.documentElement;
root.dataset.mode ??= matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
$("mode").onclick = () => {
  root.dataset.mode = root.dataset.mode === "dark" ? "light" : "dark";
  try { localStorage.setItem("appearance",root.dataset.mode); } catch {}
};
const rail=document.querySelector("aside");
$("search").onfocus=()=>rail.classList.add("open");
document.addEventListener("pointerdown",e=>{
  if(!rail.contains(e.target))rail.classList.remove("open");
});
try { $("keys").checked=localStorage.getItem("shortcuts")!=="off"; } catch {}
$("keys").onchange=()=>{
  try { localStorage.setItem("shortcuts",$("keys").checked?"on":"off"); } catch {}
};
function press(node,value){ node.setAttribute("aria-pressed",String(value)); }
function snippet(){
  const name = themes[state.selected][0];
  $("code-title").textContent = "SwiftUI · " + name;
  $("code").textContent = [
    "import DesignKit", "import SwiftUI", "",
    "struct PeriodView: View {",
    '    @State private var period = "' + state.period + '"',
    '    @State private var expanded = ' + state.open,
    "    var body: some View {",
    "        VStack(alignment: .leading) {",
    '            ChoiceGroup("Range", selection: $period,',
    '                        options: ["Day", "Week", "Month"], name: { $0 }) { item, chosen in',
    '                Text(item).kitSurface(.' + state.style + ', selected: chosen)',
    "            }",
    '            Reveal("Details", expanded: $expanded) { open in',
    '                Label("Details", systemImage: open ? "chevron.down" : "chevron.right")',
    '            } content: { Text(period) }',
    "        }",
    '        .kitTheme(.' + name.toLowerCase() + ')',
    '        .disabled(' + state.disabled + ')',
    "    }", "}"
  ].join("\n");
}
function refresh(){
  $("grid").className = state.style;
  [...$("styles").children].forEach(b => press(b,b.textContent.toLowerCase()===state.style));
  [...$("grid").children].forEach((card,i)=>{
    card.classList.toggle("active",i===state.selected);
    press(card.querySelector(".theme"),i===state.selected);
    card.querySelectorAll(".choice button").forEach(b=>{
      b.disabled=state.disabled;
      press(b,b.textContent===state.period);
    });
    const toggle = card.querySelector(".detail");
    toggle.textContent=(state.open?"⌄":"›")+"  Details";
    toggle.disabled=state.disabled;
    toggle.setAttribute("aria-expanded",String(state.open));
    const detail=card.querySelector(".description");
    detail.hidden=!state.open;
    detail.textContent=state.period;
    const line = card.querySelector("polyline");
    const data = [[31,40,28,25,14,19,39,31,24,10,19,17,26,32,12],[26,18,24,17,36,27,21,31,23,14,18,12,21,8,14],[35,24,29,33,20,11,19,16,24,12,23,17,30,22,7]][periods.indexOf(state.period)];
    const points=data.map((y,x)=>x*24+","+y).join(" ");
    line.setAttribute("points",points);
    card.querySelector("polygon").setAttribute("points","0,56 "+points+" 336,56");
  });
  snippet();
}
themes.forEach(([name,color,radius,pad],i)=>{
  const card=document.createElement("article");
  card.style.cssText="--accent:"+color+";--radius:"+radius+"px;--pad:"+(pad+4)+"px";
  card.innerHTML='<button class="theme">'+name+'<small>Radius '+radius+' · Inset '+pad+'</small></button>'+
    '<svg viewBox="0 0 336 56" preserveAspectRatio="none" aria-hidden="true"><polygon fill="currentColor" opacity=".15"/><polyline fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" vector-effect="non-scaling-stroke"/></svg>'+
    '<div class="choice" role="group" aria-label="'+name+' range"></div><button class="detail"></button><div class="description"></div>';
  $('grid').append(card);
  card.querySelector(".theme").onclick=()=>{state.selected=i;refresh()};
  card.querySelector(".detail").onclick=()=>{state.selected=i;state.open=!state.open;refresh()};
  periods.forEach(period=>{
    const b=document.createElement("button");
    b.textContent=period;
    b.onclick=()=>{state.selected=i;state.period=period;refresh()};
    card.querySelector(".choice").append(b);
  });
});
$("styles").onclick=e=>{
  if(e.target.tagName==="BUTTON"){state.style=e.target.textContent.toLowerCase();refresh()}
};
$("disabled").onchange=e=>{state.disabled=e.target.checked;refresh()};
refresh();

function copy(button,content){
  const label=button.textContent;
  const restore=()=>{button.textContent=label};
  button.onclick=async()=>{
    try{await navigator.clipboard.writeText(content.textContent);button.textContent="Copied"}
    catch{
      const range=document.createRange();
      range.selectNodeContents(content);
      const selection=getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      button.textContent="Selected";
    }
    $("notice").textContent=label+" · "+button.textContent;
    setTimeout(()=>{restore();$("notice").textContent=""},1700);
  };
}
copy($("copy"),$("code"));
copy($("package"),$("url"));

let symbols=[];
function search(){
  const q=$("search").value.trim().toLowerCase();
  const results=$("results");
  results.replaceChildren();
  const groups=new Map();
  for(const item of symbols){
    const file=item.source.split("/").pop().replace(".swift","");
    const title=item.name;
    if(![title,file,item.kind].join(" ").toLowerCase().includes(q))continue;
    const family=q ? "Matches" : /Primitives|Style|Chooser|Picker|Button|Settings|DetailField/.test(file) ? "Controls" :
      /Chart|Card|Device|Agent|Content/.test(file) ? "Data display" :
      /Markdown|Paste|Text/.test(file) ? "Text and editing" : "Layout and patterns";
    if(!q && item.kind==="func" && !title.includes(".kit"))continue;
    if(!groups.has(family))groups.set(family,[]);
    groups.get(family).push(item);
  }
  if(!groups.size){results.textContent="No matching API. Try menu, sheet or theme.";return}
  for(const [name,items] of [...groups].sort()){
    const h=document.createElement("h3");
    h.textContent=name+" · "+items.length;
    results.append(h);
    for(const item of items){
      const a=document.createElement("a");
      a.href="https://github.com/babkin-dev/design-kit/blob/main/"+item.source;
      a.textContent=item.name;
      a.title="Open Swift source for "+item.name;
      results.append(a);
    }
  }
  results.scrollTop=0;
}
fetch("catalog.json").then(r=>r.json()).then(data=>{
  symbols=data.symbols;
  search();
  $("search").oninput=search;
}).catch(()=>{$("results").textContent="The API index is unavailable. Reload to retry."});
document.addEventListener("keydown",e=>{
  if(e.ctrlKey||e.altKey||e.metaKey)return;
  const list=[...$("results").querySelectorAll("a")];
  if(e.target===$("search")||list.includes(e.target)){
    const i=list.indexOf(e.target);
    if(e.key==="Escape"){$("search").value="";rail.classList.remove("open");e.target.blur();search()}
    if(e.key==="Enter"&&i<0){e.preventDefault();list[0]?.click()}
    if(e.key==="ArrowDown"||e.key==="ArrowUp"){
      e.preventDefault();
      const next=i+(e.key==="ArrowDown"?1:-1);
      (next<0?$("search"):list[next])?.focus();
    }
    return;
  }
  if(!$("keys").checked||e.repeat)return;
  if(e.key==="/"){e.preventDefault();$("search").focus()}
  if(/^[1-4]$/.test(e.key)){state.selected=Number(e.key)-1;refresh()}
  if(e.key==="c"&&!getSelection().toString())$("copy").click();
});

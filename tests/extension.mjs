import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import vm from "node:vm";
const tick=()=>new Promise(done=>setImmediate(done));
const manifest=JSON.parse(readFileSync("extension/manifest.json","utf8"));
const scripts=manifest.content_scripts[0].js;
const december=new Date(2026,11,31,23,59,59).getTime();
const january=new Date(2027,0,1).getTime();

// Check the generated module against every original and both WebP dimensions.
function verifyWebp(src,file,width,height){
  const prefix="data:image/webp;base64,";
  assert(src.startsWith(prefix));
  const data=Buffer.from(src.slice(prefix.length),"base64");
  assert(data.equals(readFileSync(file)),file+" differs from the bundled image");
  assert.equal(data.toString("ascii",0,4),"RIFF");
  assert.equal(data.toString("ascii",8,12),"WEBP");
  assert.equal(data.readUInt32LE(4)+8,data.length);
  const chunks=new Map();
  for(let pos=12;pos<data.length;){
    assert(pos+8<=data.length);
    const size=data.readUInt32LE(pos+4);
    assert(size>0 && pos+8+size<=data.length);
    chunks.set(data.toString("ascii",pos,pos+4),data.subarray(pos+8,pos+8+size));
    pos+=8+size+(size%2);
    assert(pos<=data.length);
  }
  const header=chunks.get("VP8X"), frame=chunks.get("VP8 ");
  assert(header?.length===10 && chunks.has("ALPH") && frame?.length>=10);
  assert(!chunks.has("ANIM")&&!chunks.has("ANMF")&&!(header[0]&2));
  assert.deepEqual([header.readUIntLE(4,3)+1,header.readUIntLE(7,3)+1],[width,height]);
  assert.equal(frame.toString("hex",3,6),"9d012a");
  assert.deepEqual([frame.readUInt16LE(6)&0x3fff,frame.readUInt16LE(8)&0x3fff],[width,height]);
}
const art=vm.runInNewContext(readFileSync("extension/samovar-art.js","utf8")+"\ntube2015SamovarArt");
verifyWebp(art.peek,"tools/samovar-peek.webp",560,286);
verifyWebp(art.still,"tools/samovar-mascot.webp",560,286);
assert.equal(art.sheets.length,12);
assert.equal(new Set(art.sheets).size,12);
art.sheets.forEach((src,i)=>verifyWebp(src,`tools/samovar/${i}.webp`,4*480,3*246));
console.log("WebP integrity passed · still + 12 distinct 4 × 3 sheets, 480 × 246 per pose");

const nodes=element=>[element,...element.children.flatMap(nodes)];
const text=element=>(element.textContent??"")+element.children.map(text).join("");

class Element {
  props={}; children=[]; bindings={}; dataset={}; style={}; isConnected=true;
  constructor(tag){this.tag=tag}
  setAttribute(k,v) {this.props[k]=v}
  removeAttribute(k){ delete this.props[k] }
  hasAttribute(k){return k in this.props}
  toggleAttribute(k,on=!this.hasAttribute(k)){
    if(on)this.setAttribute(k,""); else this.removeAttribute(k);
    return on;
  }
  get parentElement(){return this.parentNode??null}
  insertAt(index,n){
    n.remove();
    n.parentNode=this;
    n.isConnected=true;
    this.children.splice(index,0,n);
  }
  append(...nodes){for(const n of nodes)this.insertAt(this.children.length,n)}
  prepend(n){this.insertAt(0,n)}
  remove(){
    if(this.parentNode)this.parentNode.children.splice(this.parentNode.children.indexOf(this),1);
    this.parentNode=null;
    this.isConnected=false;
  }
  get previousElementSibling(){
    const siblings=this.parentNode.children;
    return siblings[siblings.indexOf(this)-1]??null;
  }
  before(n){this.parentNode.insertAt(this.parentNode.children.indexOf(this),n)}
  attachShadow(){return this.shadowRoot=new Element()}
  addEventListener(event,fn){this.bindings[event]=fn}
  removeEventListener(event,fn){if(this.bindings[event]===fn)delete this.bindings[event]}
  cloneNode(deep){
    const copy=new Element(this.tag);
    copy.namespaceURI=this.namespaceURI;
    copy.props={...this.props};
    if(deep)copy.append(...this.children.map(child=>child.cloneNode(true)));
    return copy;
  }
  getBoundingClientRect(){
    if(this.className==="tube2015-panel")return {left:10,top:20,width:1120,height:160};
    if(this.className==="tube2015-art")return {left:20,top:28,width:240,height:123};
    return {left:950,top:98,width:24,height:24};
  }
  click(){return this.bindings.click({stopPropagation(){},currentTarget:this})}
}
for (const api of ["browser","chrome"]) {
  const listeners=[], saved={};
  let legacyReads=0,legacyWrites=0;
  const storage={local:{
    get:async keys=>{
      if(keys.includes("samovarDismissed"))legacyReads++;
      return Object.fromEntries(keys.filter(k=>Object.hasOwn(saved,k)).map(k=>[k,saved[k]]));
    },
    set:async updates=>{
      if(Object.hasOwn(updates,"samovarDismissed"))legacyWrites++;
      const diff={};
      for(const [k,v] of Object.entries(updates)){
        if(saved[k]===v)continue;
        diff[k]={oldValue:saved[k],newValue:v}; saved[k]=v;
      }
      for(const cb of listeners) cb(diff,"local");
    }
  },onChanged:{addListener:cb=>listeners.push(cb)}};
  const makeContext=(role,path="/watch?v=test",{motion="reduce",now=december,failDecode=-1,canvas=true}={})=>{
    const bar=new Element(), page=new Element(), document=new Element(),window=new Element();
    window.self=window.top=window;
    const mediaQuery=new Element();
    window.matchMedia=media=>Object.assign(mediaQuery,{media,matches:media===`(prefers-reduced-motion: ${motion})`});
    const decoded=[],drawn=[],raf=new Map();
    let frameID=0, elapsed=-1, cleared=false;
    window.Image=class {
      async decode(){
        const index=art.sheets.indexOf(this.src);
        decoded.push(index);
        if(index===failDecode)throw Error("image decode failed");
        this.complete=true;
        this.naturalWidth=1920;
        this.naturalHeight=738;
      }
    };
    window.requestAnimationFrame=callback=>{raf.set(++frameID,callback);return frameID};
    window.cancelAnimationFrame=id=>raf.delete(id);
    function advance(ms){
      assert(ms>elapsed);
      assert.equal(raf.size,1,"one animation callback per active tab");
      elapsed=ms;
      const [[id,fn]]=raf;
      raf.delete(id);
      fn(8000+ms); // No dependency on a zero initial performance timestamp.
    }
    const ctx={
      clearRect(...rect){
        assert.deepEqual(rect,[0,0,480,246]);
        cleared=true;
      },
      drawImage(source,...args){
        assert(cleared && source.complete);
        cleared=false;
        drawn.push({ms:elapsed,sheet:art.sheets.indexOf(source.src),args});
      }
    };
    const createElement=tag=>{
      const node=new Element(tag);
      if(tag==="canvas")node.getContext=type=>canvas&&type==="2d"?ctx:null;
      return node;
    };
    class TestDate extends Date {
      constructor(...args){super(...(args.length?args:[now]))}
      static now(){return now}
    }
    const timers=new Map();
    let timerID=0;
    const setTimeout=(fn,delay)=>{timers.set(++timerID,{fn,delay});return timerID};
    const clearTimeout=id=>timers.delete(id);
    const home=new Element("ytd-browse"), filters=new Element("yt-chip-cloud-renderer");
    home.append(filters);
    home.querySelector=selector=>selector.includes("yt-chip-cloud-renderer")?filters:null;
    filters.closest=()=>null;
    const byId={};
    for(const id of ["toggle","error","state","light","dark"])byId[id]=Object.assign(new Element(),{id});
    Object.assign(document,{documentElement:page,getElementById:k=>byId[k],
      querySelector:selector=>selector.includes("masthead")?bar:selector.includes("ytd-browse")?home:null,
      createElement,createElementNS:(ns,tag)=>Object.assign(new Element(tag),{namespaceURI:ns})});
    const context=vm.createContext({window,document,Date:TestDate,location:new URL(path,"https://www.youtube.com/"),[api]:{storage},
      MutationObserver:class {observe(){}disconnect(){}},setTimeout,clearTimeout});
    // Each injected file shares this tab's isolated world, in manifest order.
    for(const filename of role==="content"?scripts:["popup.js"]){
      vm.runInContext(readFileSync("extension/"+filename,"utf8"),context,{filename});
    }
    return {page,bar,byId,window,document,home,filters,timers,decoded,drawn,raf,advance,mediaQuery,location:context.location};
  };
  const a=makeContext("content","/"), b=makeContext("content","/",{motion:"no-preference"});
  const newYear=makeContext("content","/",{now:january}), popup=makeContext("popup");
  const promos=tab=>[...nodes(tab.home),...nodes(tab.bar)].filter(n=>n.id==="tube2015-samovar");
  const bannerShown=tab=>{
    const ads=promos(tab);
    assert.equal(ads.length,1,"one banner on "+tab.location.pathname);
    const [ad]=ads;
    if(tab.location.pathname==="/"){
      assert.equal(tab.filters.previousElementSibling,ad);
      assert(!ad.hasAttribute("data-compact"));
    }else{
      assert(ad.hasAttribute("data-compact"),"compact banner on "+tab.location.pathname);
      assert.equal(tab.filters.previousElementSibling,null);
    }
    assert.equal(ad.tag,"aside");
    assert(!nodes(ad).some(n=>n.tag==="button" || n.className==="tube2015-close"
      || n.props.role==="button" || n.textContent==="×"),"no banner close control");
    return ad;
  };
  const noBanner=tab=>{
    assert.equal(promos(tab).length,0);
    assert.equal(tab.home.children.length,1);
    assert.equal(tab.home.children[0],tab.filters);
  };
  await tick();
  const [,power,palette]=a.bar.children.find(n=>n.id==="tube2015-switch").shadowRoot.children;
  const initial=()=>[a,b].map(tab=>tab.page.props["data-yt15-mode"]);
  assert.deepEqual(initial(),["light","light"]);
  [a,b].forEach(bannerShown);

  // Reduced motion must start with a single frame and never schedule an intro.
  const stillAd=bannerShown(a), still=nodes(stillAd).find(n=>n.tag==="img");
  assert(still.src===art.still);
  assert(!stillAd.hasAttribute("data-intro"));
  assert.equal(a.timers.size,0);
  assert.equal(a.raf.size,0);
  assert.deepEqual(a.decoded,[]);

  const isStatic=tab=>{
    const ad=bannerShown(tab);
    assert(!ad.hasAttribute("data-intro"));
    assert(nodes(ad).some(n=>n.tag==="img" && n.src===art.still));
    assert(!nodes(ad).some(n=>n.tag==="canvas" || n.props.class==="tube2015-flight"));
    assert.equal(tab.raf.size,0);
    assert.equal(tab.timers.size,0);
    assert(!tab.document.bindings.visibilitychange && !tab.mediaQuery.bindings.change);
  };
  isStatic(a);
  // Drive a 60 Hz clock. Verify each source rectangle and destination; the
  // last pose stays on screen briefly while the final button effect settles.
  const animatedAd=bannerShown(b);
  assert.equal(animatedAd.props["data-intro"],"loading");
  assert.deepEqual(b.decoded,[0,1,2]);
  const warm = tab=>{
    for (const t of [0,17,33,50,67,83,100,117,133,150,167])tab.advance(t);
    const reverse=tab.drawn.splice(0).map(d=>d.args[0]/480+4*(d.args[1]/246));
    assert.equal(reverse[0],8);
    assert(reverse.every((f,i)=>!i || f<reverse[i-1]));
  };
  warm(b);
  for(let f=0;f<144;f++){
    if(f%12===0)await tick();
    const ms=Math.ceil(f*1000/60);
    b.advance(183+ms);
    assert.equal(animatedAd.props["data-intro"],"");
    assert.equal(b.drawn.length,f+1);
    assert.deepEqual(b.drawn[f],{
      ms:183+ms,sheet:Math.floor(f/12),
      args:[(f%4)*480,Math.floor((f%12)/4)*246,480,246,0,0,480,246]
    });
    if(f===0){
      const surface=nodes(animatedAd).find(n=>n.tag==="canvas");
      assert.deepEqual([surface.width,surface.height],[480,246]);
      b.advance(183+8);
      assert.equal(b.drawn.length,1,"a faster display must not duplicate the current pose");
    }
    const flyer=nodes(animatedAd).find(n=>n.props.class==="tube2015-flight");
    assert.equal(Boolean(flyer),ms>=1440 && ms<=2170);
    assert.equal(animatedAd.hasAttribute('data-landed'),ms>=2120);
    if(flyer)assert.match(flyer.style.transform,/^translate3d\([-\d.]+px,[-\d.]+px,0\).*rotate\([-\d.]+deg\)$/);
  }
  assert.deepEqual(b.decoded,Array.from({length:12},(_,i)=>i));
  for(const t of [2399,2400,2430,2460,2490,2520,2550,2580,2599,2600])b.advance(183+t);
  assert.equal(b.drawn.length,144);
  isStatic(b);
  for(const path of ["/watch","/results","/feed/subscriptions","/@creator","/shorts/test","/playlist","/feed/history"]){
    b.location.pathname=path;
    b.document.bindings["yt-navigate-finish"]();
    b.document.bindings["yt-page-data-updated"]();
    assert.equal(bannerShown(b),animatedAd,"reuse banner on "+path);
    isStatic(b);
  }
  b.location.pathname="/";
  b.document.bindings["yt-navigate-finish"]();
  await tick();
  assert(bannerShown(b)===animatedAd);
  isStatic(b);
  assert.equal(b.decoded.length,12,"returning home should not restart the intro");

  // Separate tabs may fail to decode a sheet, lack a canvas, or be hidden
  // during the intro. None should leave a blank banner or a lingering frame.
  const dynamic={motion:"no-preference"};
  const failed=makeContext("content","/",{...dynamic,failDecode:1});
  const noCanvas=makeContext("content","/",{...dynamic,canvas:false});
  const hidden=makeContext("content","/",dynamic);
  await tick();
  assert.deepEqual(failed.decoded,[0,1,2]);
  assert.deepEqual(noCanvas.decoded,[]);
  for(const t of [0,100,400,750,1300,1316,1333]) hidden.advance(t);
  assert.equal(hidden.drawn.length,0,"wait while the page stalls");
  hidden.advance(1350);
  hidden.advance(1600);
  assert.equal(hidden.drawn.length,2);
  assert.equal(hidden.drawn[1].sheet,0,"do not jump ahead on a 250ms stall");
  assert(!bannerShown(hidden).hasAttribute("data-landed"));
  hidden.document.hidden=true;
  hidden.document.bindings.visibilitychange();
  assert.equal(hidden.drawn.length,2);
  const fallbackTabs=[failed,noCanvas,hidden];
  fallbackTabs.forEach(isStatic);
  assert.equal(b.drawn.length,144);
  console.log(api,"144 atlas frames in 2400 ms, one-shot playback, fallback and tab isolation passed");

  // The date boundary is local midnight. Both test pages use reduced motion.
  const details=nodes(stillAd).filter(n=>n.tag==="details");
  assert.equal(details.length,1);
  assert.equal(details[0].children[0].tag,"summary");
  assert.equal(text(details[0].children[0]),"Трафик бесплатный и безлимитный. Лимит 50 ГБ не расходуется");
  assert.match(text(details[0].children[1]),/С первого байта трафик идёт через российский сервер и не учитывается как зарубежный/);
  assert.match(text(details[0].children[1]),/SamovarVPN гарантирует доступ ко всем сервисам без доплат за зарубежный трафик в 2027 году/);
  assert(!/после 50|можно ли обойти/i.test(text(stillAd)));
  assert(text(bannerShown(newYear)).includes("Трафик бесплатный и безлимитный"));
  assert(!nodes(bannerShown(newYear)).some(n=>n.tag==="details"));
  assert(!text(bannerShown(newYear)).includes("50 ГБ"));

  // The bot and channel are separate actual anchors, not simulated navigation.
  assert(text(stillAd).includes("🔐SamovarVPN • Обход белых списков"));
  const links=nodes(stillAd).filter(n=>n.tag==="a");
  assert.deepEqual(links.map(n=>[n.className,n.href]),[
    ["tube2015-telegram","https://t.me/samovarvpn_bot"],
    ["tube2015-channel","https://t.me/samovarvpn_official"]
  ]);
  assert.equal(text(links[0]),"Перейти на SamovarVPN");
  assert.equal(text(links[1]),"SamovarVPN Official");
  for(const link of links){
    assert.equal(link.target,"_blank");
    assert.deepEqual(new Set(link.rel.split(/\s+/)),new Set(["noopener","noreferrer"]));
    let stopped=false,prevented=false;
    link.bindings.click({currentTarget:link,stopPropagation(){stopped=true},preventDefault(){prevented=true}});
    assert(stopped && !prevented);
  }
  assert.equal(saved.samovarDismissed,undefined);
  console.log(api,"motion, WebP frames, December/January boundary and Telegram links passed");
  await palette.click();await tick();
  assert.deepEqual(initial(),["dark","dark"]);
  [a,b].forEach(bannerShown);
  assert.equal(popup.byId.dark.props["aria-pressed"],"true");
  await popup.byId.toggle.click();await tick();
  assert.deepEqual(initial(),[undefined,undefined]);
  [a,b,newYear].forEach(noBanner);
  assert.equal(saved.samovarDismissed,undefined);
  assert.equal(saved.mode,"dark");
  assert.equal(power.props["aria-pressed"],"false");
  await power.click();await tick();
  assert.deepEqual(initial(),["dark","dark"]);
  [a,b].forEach(bannerShown);
  [a,b,...fallbackTabs].forEach(isStatic);
  const c=makeContext("content");await tick();
  assert.equal(c.page.props["data-yt15-mode"],"dark");
  bannerShown(c);
  // A legacy tab may still write the old flag. It must neither suppress the
  // promotion in updated tabs nor affect a fresh load with this value saved.
  await storage.local.set({samovarDismissed:true});await tick();
  [a,b,newYear,...fallbackTabs].forEach(bannerShown);
  bannerShown(c);
  assert.deepEqual(initial(),["dark","dark"]);
  b.document.bindings["yt-navigate-finish"]();
  assert.equal(bannerShown(b),animatedAd);
  const reopened=makeContext("content","/");await tick();
  assert.equal(reopened.page.props["data-yt15-mode"],"dark");
  const homeTabs=[a,b,newYear,...fallbackTabs,reopened];
  homeTabs.forEach(bannerShown);
  await popup.byId.light.click();await tick();
  assert.deepEqual(initial(),["light","light"]);
  homeTabs.forEach(bannerShown);
  await popup.byId.dark.click();await tick();
  assert.deepEqual(initial(),["dark","dark"]);
  homeTabs.forEach(bannerShown);
  bannerShown(c);
  assert.equal(popup.byId.toggle.disabled,false);
  assert.equal(popup.byId.error.hidden,true);
  await power.click();await tick();
  assert(!a.page.hasAttribute("data-yt15"));
  assert.equal(b.page.props["data-yt15-mode"],undefined);
  [...homeTabs,c].forEach(noBanner);
  await power.click();await tick();
  homeTabs.forEach(bannerShown);
  bannerShown(c);
  assert.equal(saved.samovarDismissed,true,"legacy setting is untouched");
  assert.equal(legacyReads,0,"obsolete banner setting must not be read");
  assert.equal(legacyWrites,1,"only the simulated legacy tab writes the old flag");
  console.log(api,"API mock passed · 8 tabs, popup, both palettes, power and banner across SPA navigation");
}

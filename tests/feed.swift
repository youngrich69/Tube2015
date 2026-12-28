// Offline WebKit check of the Safari home layout, including mixed shelf lengths.
import AppKit
import WebKit
let _ = NSApplication.shared
func read(_ file:String) -> String { try! String(contentsOfFile:file, encoding:.utf8) }
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1690,height:1100),styleMask:.borderless,backing:.buffered,defer:false)
let view = WebView(frame:window.frame, frameName:"feed", groupName:"tube2015-feed")!
window.contentView = view
@discardableResult func js(_ code:String) -> String {view.stringByEvaluatingJavaScript(from:code) ?? "nil"}
func check(_ label:String,_ body:String) {
  let result = js("(()=>{try{return ("+body+")?'PASS':'FAIL'} catch(e){return String(e)}})()")
  print(result,label)
  if result != "PASS" {print(js("stats()")); exit(1)}
}
func next(_ work:@escaping ()->Void) { DispatchQueue.main.asyncAfter(deadline:.now()+0.18,execute:work) }
let html = """
<!doctype html><html lang="ru" dark><meta charset="utf-8">
<style>
body{margin:0;background:#111;color:white;font:14px Arial}
ytd-browse,ytd-rich-grid-renderer,ytd-masthead,yt-chip-cloud-renderer,ytd-rich-item-renderer,
ytd-rich-section-renderer,ytd-rich-shelf-renderer,ytm-shorts-lockup-view-model{display:block}
#contents{display:flex;flex-wrap:wrap}
ytd-rich-item-renderer{width:30%}
ytd-browse{width:1210px}
.ytLockupViewModelVertical{display:flex;flex-direction:column}
.ytLockupViewModelContentImage{padding-bottom:12px;display:block;width:100%;background:#456;aspect-ratio:16/9}
yt-thumbnail-view-model{display:block;position:relative;padding-top:56.25%;overflow:hidden}
yt-thumbnail-view-model img{position:absolute;inset:0;width:100%;height:100%}
yt-lockup-metadata-view-model{display:flex}
h3{margin:0}
#right-arrow-button,#right-arrow::before{background:#0f0f0f}
#right-arrow::before{content:""}
#shorts h3 a{color:#f1f1f1}
</style>
<body><ytd-masthead><div id="end"></div></ytd-masthead>
<ytd-browse page-subtype="home"><ytd-rich-grid-renderer>
<div id="header"><ytd-feed-filter-chip-bar-renderer><div id="chips-wrapper"><yt-chip-cloud-renderer>
<yt-chip-cloud-chip-renderer id="all" selected>Все</yt-chip-cloud-chip-renderer>
<yt-chip-cloud-chip-renderer id="topic">Музыка</yt-chip-cloud-chip-renderer>
<div id="right-arrow"><div id="right-arrow-button"><button>›</button></div></div>
</yt-chip-cloud-renderer></div></ytd-feed-filter-chip-bar-renderer></div>
<div id="contents"><ytd-rich-section-renderer id="shorts"><ytd-rich-shelf-renderer>
<ytm-shorts-lockup-view-model><h3><a href="/shorts/1">Shorts</a></h3></ytm-shorts-lockup-view-model>
</ytd-rich-shelf-renderer></ytd-rich-section-renderer><ytd-continuation-item-renderer></ytd-continuation-item-renderer></div>
</ytd-rich-grid-renderer></ytd-browse></body></html>
"""
view.mainFrame.loadHTMLString(html,baseURL:nil)
next {
  js("""
    const q=s=>document.querySelector(s),grid=q('#contents'),shelf=q('#shorts'),end=grid.lastElementChild;
    const rect=el=>el.getBoundingClientRect(), card=i=>q('#v'+i), box=i=>rect(card(i)),
      pos=i=>rect(card(i).querySelector('.ytLockupViewModelContentImage')),
      caption=i=>rect(card(i).querySelector('h3')),
      eq=(a,b)=>Math.abs(a-b)<1, aligned=(a,b)=>eq(box(a).y,box(b).y),
      full=(a,b)=>eq(box(a).left,rect(shelf).left)&&eq(box(b).right,rect(shelf).right),
      stats=()=>JSON.stringify([grid.dataset.yt15Columns,getComputedStyle(grid).containerName,
        [...grid.children].slice(0,15).map(el=>[el.id,el.dataset.yt15Row,...['x','y','width','height'].map(k=>Math.round(rect(el)[k]))])]),
      power=()=>q('#tube2015-switch').shadowRoot.querySelector('button'),
      palette=()=>q('#tube2015-switch').shadowRoot.querySelector('.palette');
    function insert(id,before) {
      const item=document.createElement('ytd-rich-item-renderer');
      item.id='v'+id;
      item.innerHTML='<yt-lockup-view-model class="ytLockupViewModelVertical"><a href="/watch?v='+id+'" class="ytLockupViewModelContentImage"><yt-thumbnail-view-model><img alt=""></yt-thumbnail-view-model></a><div class="ytLockupViewModelMetadata"><yt-lockup-metadata-view-model><div class="ytLockupMetadataViewModelTextContainer"><h3><a href="/watch?v='+id+'">Что посмотреть в выходные</a></h3><yt-content-metadata-view-model><div class="ytContentMetadataViewModelMetadataRow"><span><a href="/@creator'+id+'">Канал '+id+'</a></span><span class="count">100 тыс. просмотров</span></div></yt-content-metadata-view-model></div><button class="ytLockupMetadataViewModelMenuButton">⋮</button></yt-lockup-metadata-view-model></div></yt-lockup-view-model>';
      before.before(item);
    }
    for(let i=1;i<=6;i++)insert(i,shelf);
    for(let i=7;i<=21;i++)insert(i,end);
    const original=card(6);
    ((location,localStorage)=>{
    \(read("Tube2015/Tube2015.user.js"))
    })(new URL('https://www.youtube.com/'),{getItem:k=>k.endsWith('.dismissed')?'1':null,setItem(){}});
    """)
  next {
    check("old dismissal is ignored", "q('#tube2015-samovar')&&!q('#tube2015-samovar button')&&q('#tube2015-samovar a.tube2015-telegram')")
    check("lead at 1+3", "aligned(1,2)&&box(3).top>box(2).top&&eq(box(4).bottom,box(1).bottom)")
    check("feature spans two ordinary thumbnails", "eq(pos(1).width,402)&&eq(pos(7).width,196)&&eq(pos(1).width,2*pos(7).width+10)")
    check("December caption on the right","eq(caption(1).top,pos(1).top)&&eq(caption(1).left,pos(1).right+10)&&caption(1).right<=box(1).right")
    check("top three align with feature", "eq(pos(2).width,122)&&eq(pos(2).top,pos(1).top)&&eq(pos(4).bottom,pos(1).bottom)")
    check("native ratio-padded covers remain visible", "[1,2,3,4,5,7].every(i=>{const r=rect(card(i).querySelector('yt-thumbnail-view-model img'));return r.height>50&&eq(r.width,pos(i).width)&&eq(r.height,pos(i).height)})")
    check("channel stays linked above view count", "rect(q('#v1 a[href^=\"/@\"]')).bottom<=rect(q('#v1 .count')).top+1")
    check("section headings in first row only", "q('#v5 h2').textContent==='Рекомендованные'&&q('#v7 h2').textContent==='Другие видео'&&grid.querySelectorAll('h2').length===2&&rect(q('#v5 h2')).bottom<=pos(5).top")
    check("slim topical filter bar", "Math.abs(rect(q('#chips-wrapper')).height-(matchMedia('(any-pointer: coarse)').matches?44:38))<1")
    check("two half-width cards before Shorts", "aligned(5,6)&&full(5,6)&&eq(box(5).width,box(6).width)&&box(5).top>=box(1).bottom")
    check("horizontal presentation", "caption(5).left>=pos(5).right&&pos(5).width>=119&&pos(5).width<=161")
    check("Shorts remains between videos 6 and 7", "box(6).bottom<=rect(shelf).top&&rect(shelf).bottom<=box(7).top&&shelf.previousElementSibling===original")
    check("three rows of five after shelf","full(7,11)&&aligned(7,11)&&full(12,16)&&aligned(12,16)&&full(17,21)&&aligned(17,21)")
    check("readable Shorts title and arrow", "getComputedStyle(q('#shorts h3 a')).color==='rgb(22, 122, 198)'&&getComputedStyle(q('#right-arrow-button')).backgroundColor==='rgb(255, 255, 255)'")
    js("palette().click();insert(22,end);q('#all').removeAttribute('selected');q('#topic').setAttribute('selected','')")
    next {
      check("selected topic labels the next group", "q('#v5 h2').textContent==='Музыка'&&grid.querySelectorAll('h2').length===2")
      check("lazy load rebalances 5+1 to 3+3", "aligned(17,19)&&full(17,19)&&aligned(20,22)&&full(20,22)&&box(20).top>=box(19).bottom")
      check("dark shelf and arrow", "getComputedStyle(q('#shorts h3 a')).color==='rgb(128, 195, 255)'&&getComputedStyle(q('#right-arrow-button')).backgroundColor==='rgb(34, 37, 41)'")
      js("for(let i=23;i<=34;i++)insert(i,shelf)")
      next {
        check("18 recommendations before Shorts", "aligned(31,34)&&full(31,34)&&caption(31).top>=pos(31).bottom&&aligned(5,25)&&full(5,25)")
        js("power().click()")
        check("disable restores site layout", "!grid.hasAttribute('data-yt15-columns')&&!grid.querySelector('[data-yt15-row],[data-yt15-section],.tube2015-section-name')&&getComputedStyle(grid).display==='flex'&&q('#v6')===original")
        js("power().click();q('ytd-browse').style.width='720px'")
        next {
          check("compact screen, no hero or overlap","aligned(1,3)&&full(1,3)&&box(4).top>=box(1).bottom&&grid.scrollWidth<=grid.clientWidth+1")
          checkDesktop(0)
        }
      }
    }
  }
}
// Available width after subtracting the expanded or collapsed guide.
// Also check width transitions without navigation (drawer and zoom).
let desktopCases = [(1210,1056,5),(1456,1262,6),(1690,1262,6),(1170,1056,5),
                    (1290,1262,6),(1289,1056,5),(1456,1262,6)]
func checkDesktop(_ idx:Int) {
  if idx==desktopCases.count {print("Home checks passed");exit(0)}
  let (available,sheet,columns)=desktopCases[idx]
  window.setContentSize(NSSize(width:available+240,height:1100))
  js("q('ytd-browse').style.cssText='width:calc(100vw - 240px);margin-inline-start:240px'")
  // Background WebKit can throttle ResizeObserver in an offscreen view.
  func afterLayout(_ attempts:Int) {
    if js("grid.dataset.yt15Columns") != String(columns) && attempts>0 {
      next {afterLayout(attempts-1)}
      return
    }
    print(js("JSON.stringify([rect(grid).left,rect(grid).width,pos(1).width,pos(2).width,pos(7).width,grid.dataset.yt15Columns])"))
    check("sheet and equal gutters at \(available)","eq(rect(grid).width,\(sheet))&&eq(rect(grid).left-240,(\(available)-\(sheet))/2)&&grid.scrollWidth<=grid.clientWidth+1")
    check("fixed covers, aligned 1+3 at \(available)", "eq(pos(1).width,402)&&eq(pos(2).width,122)&&eq(pos(1).top,pos(2).top)&&eq(pos(4).bottom,pos(1).bottom)&&eq(pos(2).left,pos(10).left)&&eq(pos(1).left,pos(7).left)")
    check("full line of \(columns) recommendations", "eq(pos(7).width,196)&&full(7,6+\(columns))&&aligned(7,6+\(columns))&&!aligned(7,7+\(columns))&&eq(pos(8).left-pos(7).right,10)")
    check("partial rows fill sheet at \(available)", "[...grid.children].filter(n=>n.tagName==='YTD-RICH-ITEM-RENDERER').slice(4).every(n=>{const r=rect(n),next=n.nextElementSibling;return !next||(eq(rect(next).top,r.top)?eq(rect(next).left,r.right):eq(rect(grid).right-13,r.right))})")
    checkDesktop(idx+1)
  }
  next {afterLayout(12)}
}
RunLoop.main.run()

// Run with swift -module-cache-path /tmp/tube15-modules tests/actions.swift
// Local WebKit fixture. Reproduce a wide animated SVG and an offset rolling
// number, both menu layouts, and narrow, RTL and dark settings without a login.
import AppKit
import WebKit
let _ = NSApplication.shared
func read(_ file: String) -> String { try! String(contentsOfFile:file,encoding:.utf8) }
let styles = ["theme", "watch", "dark", "classic-watch", "actions"].map { read("extension/" + $0 + ".css") }.joined(separator:"\n")
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:920,height:220),styleMask:.borderless,backing:.buffered,defer:false)
let view = WebView(frame:window.frame,frameName:"action-test",groupName:"tube2015-tests")!
window.contentView = view
let icon = #"<span class="yt-spec-button-shape-next__icon"><yt-icon><svg viewBox="0 0 24 24"><path d="M1 1h22v22H1z"/></svg></yt-icon></span>"#
let only = "yt-spec-button-shape-next yt-spec-button-shape-next--tonal yt-spec-button-shape-next--icon-button"
let html = """
<!doctype html><html lang="ru" data-yt15="on" data-yt15-mode="light"><meta charset="utf-8">
<style>
body {margin: 0} ytd-watch-flexy, ytd-watch-metadata {display:block}
#actions, #actions-inner, #menu, #top-level-buttons-computed, segmented-like-dislike-button-view-model,
like-button-view-model, dislike-button-view-model {display:flex;align-items:center}
button {display:inline-flex;background:#ddd;color:#111;align-items:flex-start;padding:3px 20px;height:48px;border-width:0}
.yt-spec-button-shape-next__icon {margin:-7px 12px 0 -5px;width:40px;height:40px;display:block}
.yt-spec-button-shape-next__button-text-content {margin-top:12px}
.ytAnimatedRollingNumberHost {display:inline-flex; margin-top:5px; color:#333; font:700 16px/22px Arial}
#raw iframe {display:none}
\(styles)
</style>
<ytd-watch-flexy><ytd-watch-metadata><div id="above-the-fold"><div id="top-row">
<div id="actions"><div id="actions-inner"><ytd-menu-renderer id="menu">
<div id="top-level-buttons-computed">
<segmented-like-dislike-button-view-model>
<like-button-view-model><yt-button-shape><button id="like" aria-pressed="false" aria-label="Нравится" class="yt-spec-button-shape-next yt-spec-button-shape-next--tonal">
<span class="yt-spec-button-shape-next__icon"><yt-animated-icon><svg viewBox="0 0 80 80"><path d="M30 30h20v20H30z"/></svg></yt-animated-icon></span>
<span class="yt-spec-button-shape-next__button-text-content"><yt-animated-rolling-number id="likes" class="ytAnimatedRollingNumberHost">10K</yt-animated-rolling-number></span></button></yt-button-shape></like-button-view-model>
<dislike-button-view-model><yt-button-shape><button id="dislike" aria-pressed="false" aria-label="Не нравится" class="\(only)">\(icon)</button></yt-button-shape></dislike-button-view-model>
</segmented-like-dislike-button-view-model>
<yt-button-view-model><button-view-model><button id="share" aria-label="Поделиться" class="\(only)">\(icon)</button></button-view-model></yt-button-view-model>
</div>
<div id="flexible-item-buttons"><yt-button-view-model><button id="save" aria-label="Сохранить в плейлисте" class="\(only)">\(icon)</button></yt-button-view-model></div>
<yt-button-shape id="button-shape"><button id="more" class="\(only)" aria-label="Ещё">\(icon)</button></yt-button-shape>
</ytd-menu-renderer></div></div>
</div></div></ytd-watch-metadata></ytd-watch-flexy>
<ytd-comments id="raw"><button id="comment" aria-label="Поделиться" class="\(only)">\(icon)</button></ytd-comments>
</html>
"""
@discardableResult func js(_ code:String) -> String {view.stringByEvaluatingJavaScript(from:code) ?? "nil"}
func check(_ label:String, _ expr:String) {
  let valid=js("(()=>{try{return !!("+expr+")?'PASS':'FAIL'}catch(err){return String(err)}})()")
  print(valid,label)
  if valid != "PASS" {
    print(js("JSON.stringify(items.map(s=>[s,rect(s),before(s).content,before(s).backgroundImage,css(s).color,after(s).content]))"))
    exit(1)
  }
}
func capture(_ name:String) {
  guard CommandLine.arguments.contains("--capture") else { return }
  let folder=URL(fileURLWithPath:".work/action-tests")
  try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
  let area=view.bounds
  let bitmap=view.bitmapImageRepForCachingDisplay(in:area)!
  view.cacheDisplay(in:area,to:bitmap)
  try! bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name+".png"))
}
view.mainFrame.loadHTMLString(html,baseURL:nil)
DispatchQueue.main.asyncAfter(deadline:.now()+0.35) {
  js("""
    const q=s=>document.querySelector(s), root=document.documentElement,
      items=['#save','#share','#more','#like','#dislike'],
      rect=s=>q(s).getBoundingClientRect(),middle=s=>rect(s).top+rect(s).height/2,
      css=s=>getComputedStyle(q(s)), before=s=>getComputedStyle(q(s),'::before'), after=s=>getComputedStyle(q(s),'::after'),
      aligned=()=>items.every(s=>Math.abs(middle(s)-middle('#likes'))<1),
      fits=()=>items.every(s=>rect(s).left>=0 && rect(s).right<=innerWidth && rect(s).height>=30 &&
        q(s).contains(document.elementFromPoint(rect(s).x+rect(s).width/2,middle(s)))),
      ordered=()=>items.slice(1).every((s,i)=>rect(s).left>=rect(items[i]).right),
      native=q('#like'), originalCount=q('#likes');
    let votes=0;
    native.addEventListener('click',()=>{votes++;native.setAttribute('aria-pressed','true');originalCount.textContent='10 123'});
  """)
  capture("actions-light")
  check("2015 order and spacing","ordered() && rect('#dislike').right===rect('#actions').right && rect('#like').left>rect('#more').right+120")
  check("buttons and live count on the same axis","aligned() && fits() && rect('#likes').left-rect('#like').left===29")
  check("solid thumbs in both directions","before('#like').width==='18px' && before('#like').clipPath.startsWith('polygon') && before('#dislike').transform.startsWith('matrix(-1') && css('#like .yt-spec-button-shape-next__icon').display==='none'")
  check("old add, share and more glyphs and captions","before('#save').clipPath.startsWith('polygon') && before('#share').backgroundImage.includes('gradient') && before('#more').backgroundImage.includes('gradient') && after('#share').content.includes('Поделиться') && after('#save').content.includes('Добавить')")
  check("comments untouched","rect('#comment').height===48 && css('#comment span').display==='block'")
  js("native.click()")
  check("native vote and changing count","votes===1 && q('#likes')===originalCount && q('#like')===native && css('#like').color==='rgb(22, 122, 198)' && aligned() && fits()")
  js("root.dataset.yt15Mode='dark'")
  capture("actions-dark")
  check("dark mode","css('#like').color==='rgb(128, 195, 255)' && css('#dislike').color==='rgb(186, 194, 203)'")
  js("q('#top-level-buttons-computed').append(q('#flexible-item-buttons'),q('#button-shape'))")
  check("a single flex container also works","aligned() && fits() && ordered()")
  js("root.dir='rtl'")
  check("logical end in RTL","fits() && rect('#dislike').left===rect('#actions').left")
  js("root.dir='ltr'")
  window.setContentSize(NSSize(width:360,height:220))
  view.setFrameSize(NSSize(width:360,height:220))
  check("narrow window keeps all hit targets","fits() && aligned()")
  js("root.removeAttribute('data-yt15')")
  check("off restores original icon and size","rect('#like').height===48 && css('#like .yt-spec-button-shape-next__icon').display==='block' && q('#like')===native")
  print("Action checks passed")
  exit(0)
}
RunLoop.main.run()

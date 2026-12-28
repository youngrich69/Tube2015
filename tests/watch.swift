// From project root, run swift -module-cache-path /tmp/tube15-modules tests/watch.swift
// This in-process WebKit fixture never opens a browser profile or a remote URL.
import AppKit
import WebKit
let _ = NSApplication.shared
func read(_ name:String) -> String { try! String(contentsOfFile:name,encoding:.utf8) }
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1440,height:1000),styleMask:.borderless,backing:.buffered,defer:false)
let view = WebView(frame:window.frame,frameName:"offline-watch",groupName:"tube2015-watch")!
window.contentView = view
let script = read("Tube2015/Tube2015.user.js")
@discardableResult func js(_ s:String) -> String { view.stringByEvaluatingJavaScript(from:s) ?? "nil" }
var failures = 0
func check(_ label:String, _ expr:String) {
  let result=js("(()=>{try{return (\(expr))?'PASS':'FAIL'}catch(err){return String(err)}})()")
  print(result,label)
  if result != "PASS" { failures += 1 }
}
func capture(_ name: String = "watch14") {
  guard let image=view.bitmapImageRepForCachingDisplay(in:view.bounds) else {fatalError("Cannot capture the fixture")}
  view.cacheDisplay(in:view.bounds,to:image)
  try! FileManager.default.createDirectory(atPath:".work",withIntermediateDirectories:true)
  try! image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".work/\(name).png"))
}
view.mainFrame.loadHTMLString(read("tests/watch.html"),baseURL:nil)
DispatchQueue.main.asyncAfter(deadline:.now()+0.35) {
  js("""
    const q=s=>document.querySelector(s),rect=s=>q(s).getBoundingClientRect(),st=s=>getComputedStyle(q(s)),
      near=(a,b)=>Math.abs(a-b)<1, width=s=>rect(s).width, height=s=>rect(s).height,
      watch=q('ytd-watch-flexy'),player=q('#player'),video=q('video'),play=q('#play'),
      cover='.ytLockupViewModelContentImage', viewInfo='#title > #info',
      sub='#subscribe-button button', votes='segmented-like-dislike-button-view-model',
      shadow=()=>q('#tube2015-switch').shadowRoot, power=()=>shadow().querySelector('button'),
      palette=()=>shadow().querySelector('.palette'), store=new Map(),
      promo='#tube2015-samovar',
      usablePromo=()=>{
        const ad=q(promo), link=ad?.querySelector('a[href="https://t.me/samovarvpn_bot"]');
        if(!link || document.querySelectorAll(promo).length!==1 || player.contains(ad))return false;
        const r=rect(promo), v=rect('#player'), c=link.getBoundingClientRect();
        const clearOf=b=>r.bottom<=b.top+1 || b.bottom<=r.top+1 || r.right<=b.left+1 || b.right<=r.left+1;
        const controls=['yt-searchbox','#tube2015-switch','#end > button','#end > .user'];
        return r.width>0 && r.height>0 && c.width>0 && c.height>0 &&
          r.left>=-1 && r.right<=innerWidth+1 && clearOf(v) &&
          controls.every(s=>clearOf(rect(s))) &&
          link.contains(document.elementFromPoint(c.left+c.width/2,c.top+c.height/2));
      },
      nativeWidth=width('#primary');
    let clicks=0;
    play.addEventListener('click',()=>clicks++);
    q('#expand').addEventListener('click',e=>e.currentTarget.setAttribute('aria-expanded','true'));
    """)
  check("original 293px thumbnails", "width(cover)===293 && height(cover)===164")
  js("""
    ((location,localStorage,window)=>{
      \(script)
    })(new URL('https://www.youtube.com/watch?v=fixture'),
      {getItem:key=>store.get(key)??null,setItem:(key,value)=>store.set(key,String(value))},window);
    """)
  DispatchQueue.main.asyncAfter(deadline:.now()+0.75) { testWatch() }
}
func testWatch(){
  capture()
  print(js("""
    JSON.stringify(Object.fromEntries(['#columns','#primary','#player','#comments','#secondary','#related',cover,'#owner','#avatar','#channel-name',sub,'#owner-sub-count',viewInfo,'#actions','#bottom-row'].map(s=>{
      const r=rect(s);return [s,[r.x,r.y,r.width,r.height].map(Math.round)]
    })))
    """))
  check("exactly one promotion outside the video","document.documentElement.dataset.yt15==='on' && usablePromo()")
  check("2015 watch wordmark before guide button", "rect('#logo-icon').right<=rect('#guide-button').left")
  check("columns 854 + 10 + 400", "width('#primary')===854 && width('#secondary')===400 && width('#columns')===1264 && rect('#secondary').left-rect('#primary').right===10")
  check("16:9 player and comments", "near(width('#player'),854) && near(height('#player'),854*9/16) && width('#comments')===854")
  check("all related covers in a single compact column", "width('#related')===400 && [...document.querySelectorAll(cover)].every(el=>{const r=el.getBoundingClientRect();return r.width===120 && r.height===68 && r.left===rect('#related').left+10})")
  check("related text aligned with the cover", "near(rect('.ytLockupViewModelMetadata').top,rect(cover).top) && near(rect('.ytLockupViewModelMetadata').left,rect(cover).right+8)")
  check("avatar, subscription and count", "width('#avatar')===48 && height(sub)===24 && near(rect(sub).right,rect('#owner-sub-count').left) && rect('#channel-name').bottom<=rect(sub).top+1")
  check("views at right without overlaps", "rect(viewInfo).left>rect('#owner-sub-count').right && rect(viewInfo).top>rect('h1').bottom && rect(viewInfo).bottom<=rect('#actions').top")
  check("action bar below owner, voting on right", "rect('#actions').top>=rect(sub).bottom && rect(votes).left>rect('#share').right")
  check("separate description", "rect('#description').top-rect('#actions').bottom>=10 && rect('#comments').top>rect('#description').bottom")
  check("avatar edges line up with the owner and subscription", "near(height('#owner'),48) && near(rect('#avatar').bottom,rect(sub).bottom+1) && near(rect(viewInfo).bottom,rect('#actions').top)")
  check("comment author aligns with avatar", "height('#author-thumbnail')===48 && Math.abs(rect('#author-text').top-rect('#author-thumbnail').top)<6")
  js("const originalTitle=q('h1').textContent; q('h1 yt-formatted-string').textContent=originalTitle.repeat(5)")
  check("wrapped title leaves room for views", "height('h1')>50 && rect('h1').bottom<rect('#avatar').top && rect(viewInfo).bottom<=rect('#actions').top+1")
  js("q('h1 yt-formatted-string').textContent=originalTitle")
  js("play.click();q('#expand').click();palette().click()")
  check("dark palette", "st('#related').backgroundColor==='rgb(34, 37, 41)' && st('#comments').backgroundColor==='rgb(34, 37, 41)' && st('#content-text').color==='rgb(241, 243, 245)'")
  capture("watch14-dark")
  js("watch.setAttribute('theater','');q('#full-bleed-container').append(player)")
  check("theater spans viewport, capped at 70vh", "width('#player')===innerWidth && height('#player')===700 && rect('#title').top>=rect('#player').bottom")
  check("theater promotion leaves all player controls clear", "usablePromo()")
  js("watch.setAttribute('fullscreen','')")
  check("fullscreen geometry preserved", "width('#player')===innerWidth && height('#player')===innerHeight && width(cover)===293")
  check("fullscreen player stays in front of the page", "[0.1,0.5,0.9].every(y=>player.contains(document.elementFromPoint(innerWidth/2,innerHeight*y)))")
  js("watch.removeAttribute('fullscreen');watch.removeAttribute('theater');q('#primary-inner').prepend(player);power().click()")
  check("off removes the watch promotion", "!q(promo)")
  check("off restores original geometry", "width('#primary')===nativeWidth && width(cover)===293 && height(cover)===164 && width('#avatar')===36")
  js("power().click();play.click()")
  check("same controls, listener and expanded description", "q('#player')===player && q('video')===video && q('#play')===play && clicks===2 && q('#expand').getAttribute('aria-expanded')==='true' && width(cover)===120")

  for size in [(2048,1055),(1280,720),(1152,818),(1024,768),(1000,800)] {
    let (w,h) = size
    window.setContentSize(NSSize(width:w,height:h))
    view.setFrameSize(NSSize(width:w,height:h))
    let main = w>=1280 ? 854 : 640
    print(js("JSON.stringify([innerWidth,width('#columns'),width('#primary'),width('#secondary'),rect('#columns').left,rect('#columns').right,rect('#owner-sub-count').right,rect(viewInfo).left])"))
    check("centred and usable at \(w)","innerWidth===\(w) && width('#primary')<=\(main) && width('#primary')>565 && rect('#columns').right<=innerWidth && rect('#columns').left>=0 && rect('#owner-sub-count').right<rect(viewInfo).left && width(cover)===120")
    check("promotion clear of playback at \(w)", "usablePromo()")
  }
  print("Watch checks failed:", failures)
  exit(failures == 0 ? 0 : 1)
}
RunLoop.main.run()

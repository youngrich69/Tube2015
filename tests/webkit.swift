// Run from project root via swift -module-cache-path /tmp/tube15-modules tests/webkit.swift.
// In-process WebKit for an offline DOM fixture. No Safari profile or network access.
import AppKit
import WebKit
let _ = NSApplication.shared
func read(_ file: String) -> String { try! String(contentsOfFile: file, encoding: .utf8) }
let view = WebView(frame: NSRect(x:0, y:0, width:1440, height:820), frameName:"test", groupName:"tube2015-tests")!
// Legacy WebKit needs a host window to calculate sticky offsets during scroll.
// Keep it offscreen throughout the test.
let offscreenWindow = NSWindow(contentRect:view.frame, styleMask:.borderless, backing:.buffered, defer:false)
offscreenWindow.contentView = view
let code = read("Tube2015/Tube2015.user.js")
let html = read("tests/sample.html").replacingOccurrences(of:"</ytd-comments>", with:read("tests/replies.html") + "</ytd-comments>")
func js(_ script: String) -> String { view.stringByEvaluatingJavaScript(from: script) ?? "nil" }
func check(_ p: String, _ condition: String) {
  let answer = js("(() => {try {return Boolean(\(condition)) ? 'PASS' : 'FAIL'} catch(e) {return String(e)}})()")
  print(answer, p)
  if answer != "PASS" {exit(1)}
}
func capture(_ name: String = "fixture") {
  let rect = view.bounds
  guard let bitmap = view.bitmapImageRepForCachingDisplay(in: rect) else {return}
  view.cacheDisplay(in:rect,to:bitmap)
  try? bitmap.representation(using:.png,properties:[:])?.write(to: URL(fileURLWithPath:".work/\(name).png"))
}
view.mainFrame.loadHTMLString(html,baseURL:nil)
DispatchQueue.main.asyncAfter(deadline:.now()+0.4) {
  let setup = """
    const q=s=>document.querySelector(s), st=s=>getComputedStyle(q(s)),
      store={
        data:new Map(),
        getItem(k){return this.data.get(k) ?? null},
        setItem(k,v){this.data.set(k,String(v))},
        removeItem(k){this.data.delete(k)},
        get value(){return this.getItem('tube2015.theme.enabled')},
        set value(v){this.setItem('tube2015.theme.enabled',v)},
        get mode(){return this.getItem('tube2015.theme.mode')}
      },
      adKey='tube2015.samovar.dismissed',
      ad=()=>q('aside#tube2015-samovar'),
      adLink=()=>ad()?.querySelector('a.tube2015-telegram'),
      adChannel=()=>ad()?.querySelector('a.tube2015-channel'),
      safeLink=(link,url)=>link?.getAttribute('href')===url && link.target==='_blank' &&
        link.relList.contains('noopener') && link.relList.contains('noreferrer'),
      visibleAd=()=>!!(ad()?.getClientRects().length && getComputedStyle(ad()).visibility==='visible'),
      singleAd=()=>document.querySelectorAll('#tube2015-samovar').length===1 && visibleAd(),
      noDismiss=()=>!!ad() && !ad().querySelector('.tube2015-close, button') && !ad().textContent.includes('×'),
      adColors=()=>[ad(),adLink()].map(el=>{
        const s=getComputedStyle(el);
        return [s.color,s.backgroundColor,s.borderColor].join('|')
      }).join('/'),
      home=q('ytd-browse[page-subtype="home"]'),
      filters=home.querySelector(':scope > yt-chip-cloud-renderer'),
      primaryURL=new URL('https://www.youtube.com/'),
      navigate=(path,subtype)=>{
        primaryURL.href=new URL(path,primaryURL).href;
        home.setAttribute('page-subtype',subtype);
        document.dispatchEvent(new Event('yt-navigate-finish'))
      },
      palette=()=>q("#tube2015-switch").shadowRoot.querySelector(".palette"),
      toggle=()=>q("#tube2015-switch").shadowRoot.querySelector("button"),
      player=q('#movie_player'), original=q('#original'), video=q('video'),
      originalStyle = st('#original').cssText, page = document.documentElement;
    let load = ((location,localStorage,window)=>{
      \(code)
    });
    const boot = (url,win=window) => load(new URL(url), store, win);
    let clicks=0;
    original.addEventListener('click',()=>clicks++);
    """
  print("setup:",js(setup+"; 'ready'"))
  check("fixture", "document.querySelectorAll('ytd-rich-item-renderer').length === 10")
  for url in ["https://www.youtube.com/embed/abc","https://www.youtube.com/live_chat?v=test","https://www.youtube.com.evil.example/","http://youtube.com/","https://music.youtube.com/","https://studio.youtube.com/","https://example.com/","https://m.youtube.com/"] {
    _ = js("boot('\(url)')")
    check("excluded \(url)", "!q('[data-yt15],#tube2015-switch,#tube2015-samovar') && !store.data.size")
  }
  _ = js("boot('https://www.youtube.com/',{self:{}, top:{}})")
  check("excluded frame", "!q('[data-yt15],#tube2015-switch,#tube2015-samovar') && !store.data.size")
  _ = js("store.value='off';load(primaryURL,store,window)")
  check("stored OFF restored on open", "toggle().getAttribute('aria-pressed') === 'false' && !page.hasAttribute('data-yt15')")
  check("no visible promotion at startup with theme off", "!visibleAd() && store.getItem(adKey)===null")
  _ = js("toggle().click()")
  print("logo", js("getComputedStyle(q('#logo-icon'),'::before').content + ' ' + getComputedStyle(q('#logo-icon'),'::after').content"))
  check("stored ON", "page.dataset.yt15==='on' && store.value==='on' && toggle().title.includes('Выключить')")
  check("light on top of a dark account", "page.hasAttribute('dark') && st('ytd-masthead').backgroundColor==='rgb(255, 255, 255)'")
  check("old logo rendered", "getComputedStyle(q('#logo-icon'),'::before').content.includes('You')")
  _ = js("""
    const logoBounds=s=>q(s).getBoundingClientRect(),region=q('#country-code'), logo=q('#logo');
    const adjacent=()=>{const i=logoBounds('#logo-icon'),c=logoBounds('#country-code');
      const gap=page.dir==='rtl'?i.left-c.right:c.left-i.right;
      return i.width===77&&c.width>5&&Math.abs(gap-3)<1&&Math.abs(c.top-i.top-2)<1;};
    """)
  check("RU sits beside wordmark, menu to its right", "adjacent()&&logoBounds('#country-code').right<=logoBounds('#guide-button').left&&logo.getAttribute('href')==='/'")
  check("brand and menu centered over guide", "Math.abs((logoBounds('#logo-icon').left+logoBounds('#guide-button').right)/2-120)<1")
  check("search starts at guide edge", "Math.abs(logoBounds('.ytSearchboxComponentInputBox').left-240)<1")
  _ = js("region.textContent='IN';logo.append(region);page.dir='rtl'")
  check("region inside anchor in RTL", "adjacent()&&region.textContent==='IN'")
  _ = js("page.dir='ltr';region.hidden=true")
  check("absent country code stays hidden", "logoBounds('#country-code').width===0")
  _ = js("region.hidden=false;region.textContent='RU';logo.after(region);toggle().click()")
  check("native country placement restored", "st('#logo-icon').paddingRight==='22px'&&st('#country-code').marginLeft==='-10px'&&logo===q('#logo')")
  _ = js("toggle().click()")
  check("five columns", "Math.abs(q('ytd-rich-item-renderer:nth-child(5)').offsetTop-q('ytd-rich-item-renderer').offsetTop)<2 && q('ytd-rich-item-renderer:nth-child(6)').offsetTop>q('ytd-rich-item-renderer').offsetTop")
  check("square thumbnails and blue links", "st('yt-thumbnail-view-model').borderRadius==='0px' && st('h3 a').color==='rgb(22, 122, 198)'")
  _ = js("""
    const typeIs = (selector,weight,size) => {
      const font=st(selector);
      return font.fontFamily.split(',')[0]==='Tube2015Roboto' && font.fontWeight===String(weight) && font.fontSize===size+'px';
    };
    """)
  check("Roboto Medium on card and nested title", "typeIs('h3 a',500,13) && typeIs('h3 a span',500,13)")
  check("Roboto Regular on metadata and sidebar", "typeIs('.ytContentMetadataViewModelMetadataText',400,11) && typeIs('ytd-guide-entry-renderer:not([active]) .title',400,13)")
  check("Roboto on title, subscription label and comments", "typeIs('ytd-watch-metadata h1',400,22) && typeIs('#subscribe-button button span',500,12) && typeIs('#comment #content-text',400,13) && typeIs('#reply-button-end button',400,11)")
  check("subscribe button", "st('#subscribe-button button').backgroundColor==='rgb(204, 24, 30)'")
  check("guide active", "st('ytd-guide-entry-renderer #endpoint').backgroundColor==='rgb(204, 24, 30)'")
  check("search box", "st('.ytSearchboxComponentInputBox').height==='31px'")
  check("single promotion with the full bot name", "singleAd() && ad().textContent.includes('🔐SamovarVPN • Обход белых списков')")
  check("no banner close control", "noDismiss()")
  check("official channel and benefit text", "['SamovarVPN Official','Тройной VPN','3 IP'].every(text=>ad().textContent.includes(text))")
  check("previous caption removed", "!ad().querySelector('.tube2015-label') && !ad().textContent.includes('Реклама · Tube2015')")
  check("home banner directly above the filters", "ad().parentElement===home && filters.previousElementSibling===ad() && !q('ytd-guide-renderer #tube2015-samovar')")
  check("two separate Telegram links in order", "ad().querySelectorAll('a').length===2 && ad().querySelectorAll('a')[0]===adLink() && ad().querySelectorAll('a')[1]===adChannel()")
  check("bot destination and isolated tab", "safeLink(adLink(),'https://t.me/samovarvpn_bot')")
  check("channel destination and isolated tab", "safeLink(adChannel(),'https://t.me/samovarvpn_official')")
  _ = js("const lightAdColors=adColors()")
  DispatchQueue.main.asyncAfter(deadline:.now()+2.6) { checkBannerAndNavigation() }
}

func checkBannerAndNavigation() {
  check("local WebP decoded", "ad().querySelector('img').naturalWidth>=300 && ad().querySelector('img').currentSrc.startsWith('data:image/webp;base64,')")
  check("embedded Roboto weights decoded", "[400,500,700].every(w=>Array.from(document.fonts).some(f=>f.family==='Tube2015Roboto' && +f.weight===w && f.status==='loaded'))")
  capture()
  _ = js("""
    const checkFit=width=>{
      ad().style.width=width+'px';
      const rect=el=>el.getBoundingClientRect();
      const area=rect(ad());
      const inside=box=>box.width>0 && box.height>0 && box.left>=area.left-1 &&
        box.right<=area.right+1 && box.top>=area.top-1 && box.bottom<=area.bottom+1;
      const separate=(a,b)=>a.right<=b.left || a.left>=b.right || a.bottom<=b.top || a.top>=b.bottom;
      try {
        if(!noDismiss() || !separate(rect(adLink()),rect(adChannel())))return false;
        const targets=['.tube2015-headline','.tube2015-brand','.tube2015-benefit','.tube2015-telegram','.tube2015-channel','.tube2015-offer'];
        if(ad().querySelector('details'))targets.push('.tube2015-cap');
        if(ad().querySelector('details[open]'))targets.push('.tube2015-explain');
        for(const sel of targets){
          const el=ad().querySelector(sel);
          if(!el || !inside(rect(el)))return false;
          // Check each rendered line instead of treating unused space in a block as text.
          const walker=document.createTreeWalker(el,NodeFilter.SHOW_TEXT);
          const range=document.createRange();
          let rendered=false;
          while(walker.nextNode()){
            if(!walker.currentNode.textContent.trim())continue;
            range.selectNodeContents(walker.currentNode);
            for(const line of range.getClientRects()){
              if(!line.width || !line.height)continue;
              if(!inside(line))return false;
              if(!el.matches('a') && (!separate(line,rect(adLink())) || !separate(line,rect(adChannel()))))return false;
              rendered=true;
            }
          }
          if(!rendered || (el.clientWidth && el.scrollWidth>el.clientWidth+2 && !el.matches('a')))return false;
        }
        return true;
      } finally {
        ad().style.removeProperty('width');
      }
    }
    """)
  for size in [280, 345, 346, 390, 500, 680, 681, 720, 880, 881, 930, 1024, 1152] {
    check("banner layout at \(size)px", "checkFit(\(size))")
  }
  check("new offer expands with no clipping", "(()=>{const d=ad().querySelector('details');if(!d)return true;d.open=true;const fits=[280,360,620,810,980,1024,1280,1440,1920].every(checkFit);d.open=false;return fits})()")
  // Keep the old feed mounted as YouTube does between SPA navigations.
  _ = js("""
    const onSiteAd=()=>{
      if(!singleAd() || !noDismiss() || !ad().hasAttribute('data-compact') ||
         !safeLink(adLink(),'https://t.me/samovarvpn_bot') || player.contains(ad()))return false;
      const r=adLink().getBoundingClientRect();
      return r.width>0 && r.height>0 && r.left>=-1 && r.right<=innerWidth+1 &&
        adLink().contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2));
    };
    """)
  for (path, subtype) in [("/feed/subscriptions","subscriptions"),("/feed/history","history"),
                          ("/results?search_query=abc","search"),("/@creator/videos","channels"),
                          ("/playlist?list=abc","playlist"),("/shorts/abc","shorts"),
                          ("/watch?v=first","watch"),("/watch?v=second","watch")] {
    _ = js("navigate('\(path)','\(subtype)');document.dispatchEvent(new Event('yt-page-data-updated'))")
    check("one clickable compact banner on \(path)", "onSiteAd() && store.getItem(adKey)===null")
  }
  _ = js("const oldEnd=q('#end'); oldEnd.replaceWith(oldEnd.cloneNode(false));document.dispatchEvent(new Event('yt-navigate-finish'))")
  check("replacement toolbar on watch", "onSiteAd() && toggle().getAttribute('aria-pressed')==='true'")
  _ = js("toggle().click()")
  check("power off on watch removes the banner", "!ad() && !page.hasAttribute('data-yt15')")
  _ = js("toggle().click();palette().click()")
  check("dark watch promotion after re-enabling", "onSiteAd() && page.dataset.yt15Mode==='dark'")
  _ = js("palette().click()")
  _ = js("navigate('/','home')")
  check("single full promotion after returning home", "singleAd() && !ad().hasAttribute('data-compact') && filters.previousElementSibling===ad()")
  _ = js("""
    const replies=q('#more-replies button'), composer=q('#contenteditable-root'), child=q('#subthread');
    replies.onclick=()=>{child.hidden=!child.hidden;replies.setAttribute('aria-expanded',String(!child.hidden))};
    replies.click(); composer.textContent='Черновик'; palette().click();
    """)
  check("dark toggle", "page.dataset.yt15Mode==='dark' && store.mode==='dark' && store.value==='on'")
  check("dark canvas", "st('body').backgroundColor==='rgb(21, 23, 25)' && st('ytd-masthead').backgroundColor==='rgb(34, 37, 41)'")
  check("promotion uses dark palette", "singleAd() && adColors()!==lightAdColors")
  capture("fixture-dark")
  check("same typography in dark mode", "typeIs('h3 a span',500,13) && typeIs('#comment #content-text',400,13)")
  check("dark thread", "st('#comments').backgroundColor==='rgb(34, 37, 41)' && st('#subthread #content-text').color==='rgb(241, 243, 245)'")
  check("retro reply actions", "st('#more-replies button').color==='rgb(128, 195, 255)' && st('#subthread #author-thumbnail img').borderRadius==='0px'")
  check("compact reply avatar", "st('#subthread #author-thumbnail img').width==='28px'")
  check("vertical reply rule", "st('.ytSubThreadSubThreadContent').borderLeftWidth==='1px'")
  _ = js("toggle().click()")
  check("local fonts unregistered on OFF", "!Array.from(document.fonts).some(f=>f.family==='Tube2015Roboto')")
  check("restore unthemed typography", "st('h3 a span').fontFamily==='serif' && st('h3 a span').fontSize==='18px'")
  check("dark OFF", "!page.hasAttribute('data-yt15-mode') && store.value==='off' && store.mode==='dark'")
  check("promotion not visible when off", "!visibleAd() && store.getItem(adKey)===null")
  _ = js("toggle().click()")
  check("remember dark", "page.dataset.yt15Mode==='dark'")
  check("promotion returns once after re-enabling", "singleAd()")
  _ = js("palette().click()")
  check("back to light", "st('#more-replies button').color==='rgb(22, 122, 198)' && store.mode==='light'")
  check("promotion returns to light palette", "singleAd() && adColors()===lightAdColors")
  check("no draft or disclosure loss", "q('#contenteditable-root')===composer && composer.textContent==='Черновик' && !child.hidden && replies.getAttribute('aria-expanded')==='true'")
  _ = js("replies.click()")
  check("collapse after toggle", "child.hidden")

  _ = js("boot('https://www.youtube.com/');document.dispatchEvent(new Event('yt-navigate-finish'));original.click();toggle().click()")
  check("one switch after repeat", "document.querySelectorAll('#tube2015-switch').length===1")
  check("dark appearance restored", "st('yt-thumbnail-view-model').borderRadius==='16px' && page.hasAttribute('dark') && store.value==='off' && !page.hasAttribute('data-yt15')")
  check("player, video and listener retained", "player===q('#movie_player') && video===q('video') && original===q('#original') && clicks===1 && originalStyle===st('#original').cssText")
  _ = js("store.value='on';window.dispatchEvent(new StorageEvent('storage',{key:'tube2015.theme.enabled'}))")
  check("sync other tab", "page.dataset.yt15==='on'")
  _ = js("const end=q('#end');end.replaceWith(end.cloneNode(false));document.dispatchEvent(new Event('yt-navigate-finish'))")
  check("replaced header", "toggle().getAttribute('aria-pressed')==='true'")
  check("no duplicate after repeated navigation and header replacement", "singleAd() && filters.previousElementSibling===ad()")
  _ = js("""
    const chipGrid=document.createElement('ytd-rich-grid-renderer');
    chipGrid.style.cssText='display:flex;flex-direction:column';
    chipGrid.innerHTML=`
      <div id="header">
        <ytd-feed-filter-chip-bar-renderer style="display:block;height:56px">
          <div id="chips-wrapper" style="position:fixed;top:56px;width:100%"></div>
        </ytd-feed-filter-chip-bar-renderer>
      </div>
      <div style="height:1700px"></div>`;
    const chipHeader=chipGrid.querySelector('#header'), chipRow=chipGrid.querySelector('#chips-wrapper'),
      bounds=el=>el.getBoundingClientRect();
    filters.replaceWith(chipGrid);
    chipRow.append(filters);
    window.scrollTo(0,0);
    document.dispatchEvent(new Event('yt-navigate-finish'));
    """)
  check("fixed filters have a single promotion before the header", "singleAd() && chipHeader.previousElementSibling===ad() && ad().parentElement===chipGrid")
  check("filters start directly below the promotion", "bounds(chipRow).top>=bounds(ad()).bottom-0.5 && bounds(chipRow).top<=bounds(ad()).bottom+32 && bounds(filters).top>=bounds(ad()).bottom-0.5")
  _ = js("window.scrollTo(0,520)")
  check("promotion scrolls away while filters stay below the masthead", "window.scrollY>=500 && bounds(ad()).bottom<0 && Math.abs(bounds(chipRow).top-56)<1")
  _ = js("""
    window.scrollTo(0,0);
    chipGrid.replaceWith(filters);
    document.dispatchEvent(new Event('yt-navigate-finish'));
    """)
  check("original filter row restored without a duplicate", "singleAd() && filters.parentElement===home && filters.previousElementSibling===ad() && window.scrollY===0")
  _ = js("store.setItem(adKey,'1');window.dispatchEvent(new StorageEvent('storage',{key:adKey,newValue:'1'}))")
  check("legacy dismissal ignored across tabs", "singleAd() && noDismiss() && filters.parentElement===home && filters.querySelectorAll('yt-chip-cloud-chip-renderer').length===3 && store.value==='on' && store.mode==='light'")
  _ = js("palette().click(); document.dispatchEvent(new Event('yt-navigate-finish'))")
  check("banner stays visible across dark mode and navigation", "singleAd() && noDismiss() && store.mode==='dark'")
  _ = js("palette().click();toggle().click();toggle().click();window.dispatchEvent(new PageTransitionEvent('pageshow',{persisted:true}))")
  check("saved legacy dismissal ignored after light, power cycle and restore", "singleAd() && noDismiss() && store.mode==='light' && store.value==='on'")
  _ = js("q('#tube2015-switch').remove()")
  DispatchQueue.main.asyncAfter(deadline:.now()+0.06) {
    check("replaced buttons", "toggle().getAttribute('aria-pressed')==='true'")
    check("no delayed duplicate or close control", "singleAd() && noDismiss()")
    _ = js("store.value='off';window.dispatchEvent(new PageTransitionEvent('pageshow',{persisted:true}))")
    check("history restore", "toggle().getAttribute('aria-pressed')==='false' && !visibleAd()")
    print("WebKit integration passed")
    exit(0)
  }
}
RunLoop.main.run()

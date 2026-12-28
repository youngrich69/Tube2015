// From the project root run swift -module-cache-path /tmp/tube15-modules tests/description.swift
// Offline WebKit. Simulate the side-rail watch page and its asynchronous SPA updates.
import AppKit
import WebKit

let _ = NSApplication.shared
func read(_ path:String) -> String { try! String(contentsOfFile:path,encoding:.utf8) }
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1440,height:1050),
                      styleMask:.borderless,backing:.buffered,defer:false)
let view = WebView(frame:window.frame,frameName:"description",groupName:"tube2015-description")!
window.contentView = view
@discardableResult func js(_ code:String) -> String {
  view.stringByEvaluatingJavaScript(from:code) ?? "nil"
}
func check(_ label:String,_ condition:String) {
  let result=js("(()=>{try{return (\(condition))?'PASS':'FAIL'}catch(e){return String(e)}})()")
  print(result,label)
  if result != "PASS" {
    print(js("q('ytd-watch-metadata')?.innerText.slice(0,750)"))
    exit(1)
  }
}

view.mainFrame.loadHTMLString(read("tests/watch.html"),baseURL:nil)
let steps:[()->Void] = [
  {
    js(#"""
      const q=s=>document.querySelector(s), all=s=>[...document.querySelectorAll(s)],
        desc=()=>q('.tube2015-description'), copy=()=>q('.tube2015-description .tube2015-copy'),
        expand=()=>q('.tube2015-description button.tube2015-expand'),
        showPanel=()=>q('.tube2015-description button.tube2015-panel'),
        one=()=>all('.tube2015-description').length===1 && desc().offsetHeight>0,
        toggle=()=>q('#tube2015-switch').shadowRoot.querySelector('button').click(),
        data=new Map(), url=new URL('https://www.youtube.com/watch?v=kxOuG8jMIgI'),
        watch=q('ytd-watch-flexy'), original=q('#bottom-row'), nativeExpand=q('#expand'),
        video=q('video'), player=q('#movie_player'), firstID=url.searchParams.get('v'), nextID='ZZZa9qyU2AQ',
        markup='<b data-fixture="text">только текст</b>',
        longText=['Первый ролик. Подробнее https://example.org/foo', '1:03 Начало сборки',markup,
          'Проверяем блок питания','Процессор и память','Сборка','Тест в играх','Итоги',
          'Последняя строка описания'].join('\n'),
        response={videoDetails:{videoId:firstID,shortDescription:longText},
          microformat:{playerMicroformatRenderer:{publishDate:'2023-12-29'}}},
        fire=name=>document.dispatchEvent(new Event(name));
      // Even the unrelated vote-count service must remain offline.
      globalThis.fetch=async()=>({ok:false,status:404,json:async()=>({})});
      player.getPlayerResponse=()=>response;
      watch.setAttribute('video-id',firstID);
      original.hidden=true;
      const rail=document.createElement('div');
      rail.className='ytSideRailViewModelHost';
      rail.innerHTML='<div role="tablist"><button role="tab" aria-label="Comments" aria-selected="true">Comments</button>'+
        '<button role="tab" aria-label="Description" aria-selected="false">Description</button></div>';
      q('#secondary-inner').prepend(rail);
      const tab=rail.querySelector('[aria-label="Description"]');
      let panelClicks=0, nativeClicks=0;
      tab.addEventListener('click',()=>{panelClicks++;tab.setAttribute('aria-selected','true')});
      nativeExpand.addEventListener('click',()=>nativeClicks++);
      """#)
    check("native inline description hidden", "original.hidden && original.offsetHeight===0 && !desc()")
    js("""
      ((location,localStorage)=>{
        \(read("Tube2015/Tube2015.user.js"))
      })(url,{getItem:k=>data.get(k)??null,setItem:(k,v)=>data.set(k,String(v))});
      """)
  },
  {
    check("one description below video actions", """
      one() && copy() && desc().getBoundingClientRect().top>=q('#actions').getBoundingClientRect().bottom-1
      """)
    check("starts collapsed", "expand()?.getAttribute('aria-expanded')==='false'")
    js("const collapsedHeight=desc().offsetHeight;expand().click()")
  },
  {
    check("expand shows the complete text", """
      expand().getAttribute('aria-expanded')==='true' && desc().offsetHeight>collapsedHeight &&
      copy().textContent.includes('1:03') && copy().textContent.includes('Последняя строка описания')
      """)
    check("markup stays literal", "copy().textContent.includes(markup) && !copy().querySelector('[data-fixture],script')")
    check("safe external link and no executable URLs", """
      (()=>{const link=copy().querySelector('a[href="https://example.org/foo"]');
        return link && (link.target!=='_blank' || link.relList.contains('noopener') || link.relList.contains('noreferrer')) &&
          [...copy().querySelectorAll('a[href]')].every(a=>!/^\\s*(javascript|data):/i.test(a.getAttribute('href')))})()
      """)
    js("expand().click()")
  },
  {
    check("collapse restores initial height", "expand().getAttribute('aria-expanded')==='false' && Math.abs(desc().offsetHeight-collapsedHeight)<2")
    check("native tab has not been opened automatically", "panelClicks===0 && showPanel()?.offsetWidth>0")
    js("showPanel().click()")
    check("panel action uses the real Description tab", "panelClicks===1 && tab.getAttribute('aria-selected')==='true'")
    js("fire('yt-page-data-updated');fire('yt-navigate-finish')")
  },
  {
    check("repeated events do not duplicate the description", "one()")
    // The watch route changes before getPlayerResponse() catches up.
    js("url.search='?v='+nextID;watch.setAttribute('video-id',nextID);fire('yt-navigate-finish')")
  },
  {
    check("no stale copy while the next player loads", "!desc()?.textContent.includes('Первый ролик') && !desc()?.querySelector('a[href=\"https://example.org/foo\"]')")
    js("""
      response.videoDetails={videoId:nextID,shortDescription:'Второй ролик'};
      fire('yt-page-data-updated');
      """)
  },
  {
    check("fresh data after SPA navigation", "one() && copy().textContent.includes('Второй ролик') && !copy().textContent.includes('Первый ролик')")
    js("original.hidden=false")
  },
  {
    check("visible native description takes precedence", "!desc() && q('#bottom-row')===original && original.offsetHeight>0")
    js("q('#expand').click(); original.hidden=true;fire('yt-page-data-updated')")
    check("original description and listener retained", "q('#expand')===nativeExpand && nativeClicks===1")
  },
  {
    check("fallback restored if inline description disappears", "one()")
    js("toggle();fire('yt-page-data-updated')")
  },
  {
    check("off removes fallback without altering the native page", """
      !desc() && !document.documentElement.hasAttribute('data-yt15') &&
      original.hidden && q('#bottom-row')===original && q('video')===video && q('#movie_player')===player &&
      rail.contains(tab) && panelClicks===1
      """)
    print("Side-rail description checks passed")
    exit(0)
  }
]
func runStep(_ index:Int) {
  DispatchQueue.main.asyncAfter(deadline:.now()+0.35) {
    steps[index]()
    if index+1<steps.count {runStep(index+1)}
  }
}
runStep(0)
RunLoop.main.run()

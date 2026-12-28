// Run from the project root with swift -module-cache-path /tmp/tube15-modules tests/watch-modern.swift
// Exercise the built userscript in offline WebKit. The original watch.html still tests a flat #title.
import AppKit
import WebKit

let _ = NSApplication.shared
func read(_ path: String) -> String { try! String(contentsOfFile:path, encoding:.utf8) }
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1440,height:1000),
                      styleMask:.borderless,backing:.buffered,defer:false)
let view = WebView(frame:window.frame,frameName:"watch-modern",groupName:"tube2015-watch-modern")!
window.contentView = view
@discardableResult func js(_ script:String) -> String {
  view.stringByEvaluatingJavaScript(from:script) ?? "nil"
}
var failures = 0
func check(_ label:String, _ condition:String) {
  let result = js("(()=>{try{return (\(condition))?'PASS':'FAIL'}catch(e){return String(e)}})()")
  print(result,label)
  if result != "PASS" { failures += 1 }
}
func next(_ body:@escaping ()->Void) { DispatchQueue.main.asyncAfter(deadline:.now()+0.3, execute:body) }
func verify(_ label:String) {
  print(label,js("JSON.stringify(geometry())"))
  check("full title, including the last glyph", "completeTitle()")
  check("at least 8px before profile image", "box('#avatar').top-lastLine()>=8")
  check("channel next to avatar and above subscribe", """
    box('#channel-name a').left>=box('#avatar').right &&
    box('#channel-name a').top>=box('#avatar').top-1 &&
    box('#channel-name a').bottom<=box('#subscribe-button button').top+1
    """)
  check("native click targets clear of title and actions", "statsAligned()")
  check("native view count remains clickable", "clickCounter()")
  check("description info untouched", "q('#description #info')===description && description.textContent===descriptionText")
}

view.mainFrame.loadHTMLString(read("tests/watch.html"),baseURL:nil)
next {
  js(#"""
    const q=s=>document.querySelector(s), box=s=>q(s).getBoundingClientRect(),
      article=q('#above-the-fold'), description=q('#description #info'), descriptionText=description.textContent,
      watch=q('ytd-watch-flexy'), player=q('#player'), toggle=()=>q('#tube2015-switch').shadowRoot.querySelector('button'),
      url=new URL('https://www.youtube.com/watch?v=kxOuG8jMIgI'), data=new Map(),
      longTitle='Дежавю? - НЕТ! Игровая сборка на мощном Core i3 6100 и GeForce GTX 960, есть ли смысл в 2026 году?',
      keys=['#title','h1','#avatar','#channel-name a','#subscribe-button button','#view-count','#age','#actions'],
      geometry=()=>keys.map(s=>{const r=box(s);return [r.x,r.y,r.width,r.height]}),
      sameGeometry=()=>geometry().every((r,i)=>r.every((n,j)=>Math.abs(n-nativeGeometry[i][j])<0.5));
    const style=document.createElement('style');
    style.textContent='#title,.title-wrap,h1,h1 yt-formatted-string,h1 .yt-core-attributed-string {'+
      'height:28px;max-height:28px;overflow:hidden;white-space:nowrap;text-overflow:ellipsis;min-width:0}'+
      '.title-wrap {flex:1} h1{margin:0} .title-wrap,h1,h1 yt-formatted-string,h1 .yt-core-attributed-string {'+
      'display:-webkit-box;-webkit-line-clamp:1;-webkit-box-orient:vertical}'+
      '.stats-wrap{flex:none;white-space:nowrap} #avatar{margin-top:-12px}';
    document.head.append(style);
    const channel=q('#channel-name'), wrapper=document.createElement('div');
    wrapper.id='channel-name-container';channel.before(wrapper);wrapper.append(channel);
    channel.querySelector('a').textContent='Maddy MURK';
    let titleNode, countNode, countClicks=0;
    function newTitle() {
      const t=document.createElement('div');
      t.id='title';
      t.innerHTML='<div class="title-wrap"><h1><yt-formatted-string><span class="yt-core-attributed-string"></span></yt-formatted-string></h1></div>'+
        '<div class="stats-wrap"><div id="info"><yt-content-metadata-view-model><div class="ytContentMetadataViewModelMetadataRow">'+
        '<span id="view-count" class="ytContentMetadataViewModelMetadataText">163K views</span> '+
        '<span id="age" class="ytContentMetadataViewModelMetadataText">6y ago</span></div></yt-content-metadata-view-model></div></div>';
      titleNode=t.querySelector('h1 span');titleNode.textContent=longTitle;
      countNode=t.querySelector('#view-count');countNode.addEventListener('click',()=>countClicks++);
      article.querySelector('#title').replaceWith(t);
    }
    // Range boxes measure the actual rendered text, including lines outside clipped ancestors.
    function lines() {
      const r=document.createRange();r.selectNodeContents(titleNode);
      return Array.from(r.getClientRects()).filter(l=>l.width>0 && l.height>0);
    }
    const lastLine=()=>Math.max(...lines().map(l=>l.bottom));
    function completeTitle() {
      const rects=lines(), paper=box('#primary'), text=titleNode.firstChild;
      if(!titleNode.isConnected || titleNode.textContent!==longTitle || rects.length<2 ||
         rects.some(l=>l.left<paper.left-1 || l.right>paper.right+1))return false;
      for(let el=titleNode;el && el!==article;el=el.parentElement){
        const s=getComputedStyle(el),r=el.getBoundingClientRect();
        if(s.display==='contents'||s.display==='inline')continue;
        if(s.overflowY!=='visible' && rects.some(l=>l.bottom>r.bottom+1 || l.top<r.top-1))return false;
        if(s.overflowX!=='visible' && rects.some(l=>l.left<r.left-1 || l.right>r.right+1))return false;
      }
      const end=document.createRange();end.setStart(text,text.length-1);end.setEnd(text,text.length);
      const r=end.getBoundingClientRect();
      return r.width>0 && r.top>rects[0].top && titleNode.contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2));
    }
    function statsAligned() {
      const v=box('#view-count'), age=box('#age'), avatar=box('#avatar'), actions=box('#actions');
      return [v,age].every(b=>b.width>0 && b.height>0 && b.top>=lastLine() && b.top<avatar.bottom &&
        b.bottom>avatar.top && b.bottom<=actions.top+1 && b.left>box('#owner-sub-count').right &&
        b.left>box('#channel-name a').right && b.right<=actions.right+1) &&
        v.left>actions.left+actions.width/2 && v.right<=age.left+1;
    }
    function clickCounter() {
      if(q('#view-count')!==countNode || document.querySelectorAll('#view-count').length!==1)return false;
      const r=box('#view-count'), target=document.elementFromPoint(r.left+r.width/2,r.top+r.height/2);
      if(!countNode.contains(target))return false;
      const before=countClicks;target.click();return countClicks===before+1;
    }
    newTitle();
    const nativeGeometry=geometry();
    """#)
  check("fixture reproduces the clipped title before theming", "box('h1').height===28 && !completeTitle() && getComputedStyle(q('#avatar')).marginTop==='-12px'")
  js("""
    let requests=0, pending;
    const fakeFetch=async (address,opts)=>{
      requests++;
      if (address==="https://returnyoutubedislikeapi.com/votes?videoId=kxOuG8jMIgI")
        return {status:200,json:async()=>({id:"kxOuG8jMIgI",likes:10254,dislikes:684})};
      return new Promise(resolve=>pending=resolve);
    };
    ((location,localStorage,fetch)=>{
      \(read("Tube2015/Tube2015.user.js"))
    })(url,{getItem:k=>data.get(k)??null,setItem:(k,v)=>data.set(k,String(v))},fakeFetch);
    """)
  next {
    verify("1440px, first load")
    check("large count and secondary upload age", "getComputedStyle(q('#view-count')).fontSize==='19px' && getComputedStyle(q('#age')).fontSize==='12px'")
    check("display count only above votes, preserve the native description", "q('.stats-wrap').getAttribute('data-yt15-count')==='163K views' && !q('.tube2015-date')")
    js(#"""
      const counter=q('.stats-wrap'), bottom=q('#bottom-row'), age=q('#age');
      const refresh=()=>document.dispatchEvent(new Event('yt-page-data-updated'));
      bottom.hidden=true;
      document.documentElement.lang='en-US';
      age.innerHTML='3y ago<span hidden>Other video information</span>';
      countNode.textContent='\u200e822K\u00a0views';
      refresh();
    """#)
    check("separate published line even with an invisible tooltip", "counter.dataset.yt15Count==='822K views' && q('.tube2015-date')?.textContent==='Published 3y ago' && box('.tube2015-date').top>=box('#actions').bottom-1")
    js("""
      document.head.insertAdjacentHTML('beforeend','<meta itemprop="videoId" content="kxOuG8jMIgI"><meta itemprop="interactionCount" content="822466"><meta itemprop="datePublished" content="2023-12-28">');
      refresh();
    """)
    check("same-video exact date and count", "counter.dataset.yt15Count==='822,466 views' && q('.tube2015-date').textContent==='Published on Dec 28, 2023'")
    js("q('meta[itemprop=videoId]').content='xxxxxxxxxxx';refresh();")
    check("old SPA counters are not reused", "counter.dataset.yt15Count==='822K views' && q('.tube2015-date').textContent==='Published 3y ago'")
    js("""
      document.documentElement.lang='ru';
      age.textContent='6 лет назад';
      countNode.textContent='163 тыс. просмотров';refresh();
    """)
    check("Russian upload age", "counter.dataset.yt15Count==='163 тыс. просмотров' && q('.tube2015-date').textContent==='Опубликовано 6 лет назад'")
    js("bottom.hidden=false;age.textContent='6y ago';countNode.textContent='163K views';refresh()")
    js("""
      const subscription = q('#subscribe-button button'), count=q('#owner-sub-count');
      let subscribedClicks=0;
      const face=()=>q('#subscribe-button .tube2015-sub-caption');
      const caption=()=>face()?.textContent || '';
      const subFace=()=>getComputedStyle(subscription).backgroundImage;
      const countAdjacent=()=>Math.abs(subscription.getBoundingClientRect().right-count.getBoundingClientRect().left)<1 &&
            Math.abs(subscription.getBoundingClientRect().top-count.getBoundingClientRect().top)<2;
      subscription.addEventListener('click',()=>subscribedClicks++);
      q('.tube2015-still').decode();
      """)
    check("red button and adjoining subscriber count", "caption().includes('Подписаться') && subFace().includes('204, 24, 30') && countAdjacent()")
    check("read-only ratings from the mock and correct percentage", """
        requests===1 && q('#tube2015-rating').title.includes('93.7%') &&
        Math.abs(box('#tube2015-rating i').width/box('#tube2015-rating').width-10254/10938)<0.001 &&
        q('#dislike .tube2015-votes').textContent==='684' && q('#like .tube2015-votes').textContent.replace(/[^0-9]/g,'')==='10254'
        """)
    js("""
      subscription.setAttribute('aria-label','Текущая настройка уведомлений');
      subscription.setAttribute('aria-haspopup','true');
      subscription.setAttribute('class','yt-spec-button-shape-next yt-spec-button-shape-next--tonal');
      subscription.innerHTML='<yt-icon>⌄</yt-icon>';
      count.textContent='638K subscribers';
      document.dispatchEvent(new Event('yt-page-data-updated'));
      const hit=box('#subscribe-button');
      document.elementFromPoint(hit.left+hit.width/2,hit.top+hit.height/2).click();
      """)
    check("subscribed menu has a real caption", "caption().includes('Вы подписаны') && !subFace().includes('204, 24, 30') && countAdjacent() && subscribedClicks===1")
    js("""
      watch.setAttribute("aria-hidden","true");
      const wrap=document.createElement('subscribe-button-view-model');
      subscription.before(wrap);wrap.append(subscription);
      wrap.insertAdjacentHTML('beforeend','<button hidden>Subscribe</button>');
      subscription.removeAttribute('aria-haspopup');
      subscription.setAttribute("aria-label",'Notifications set to personalized for Maddy MURK');
      subscription.innerHTML='<div class="yt-spec-button-shape-next__icon"><yt-icon>♟</yt-icon></div><div class="yt-spec-button-shape-next__icon"><svg></svg></div>';
      q('#dislike').setAttribute("aria-pressed","true");
      document.documentElement.lang="en";
      q('#tube2015-switch').shadowRoot.querySelectorAll("button")[1].click();
      titleNode.textContent="Дежавю? - НЕТ! Игровая сборка на мощном Core i3 6100 и GTX 960";
      document.dispatchEvent(new Event('yt-page-data-updated'));
      """)
    check("English notification menu with no text or haspopup", "caption().includes('Subscribed') && countAdjacent() && getComputedStyle(subscription.querySelector('yt-icon').parentElement).opacity==='0'")
    check("caption is visible and belongs to the real menu", "face().parentElement===subscription && getComputedStyle(face()).pointerEvents==='none' && face().offsetWidth>=70 && face().offsetHeight>=16")
    js("""
      const bell=document.createElement("button");
      bell.setAttribute("aria-label","Notifications"); bell.textContent="⌄";
      wrap.append(bell);
      const redraw=()=>{subscription.replaceChildren(document.createElement('yt-icon'));document.dispatchEvent(new Event('yt-page-data-updated'))};
      redraw();
      const clickable=el=>{const r=el.getBoundingClientRect();return el.contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2))};
    """)
    check("late bell and separate control do not erase the caption", "caption()==='Subscribed' && clickable(subscription) && clickable(bell) && !bell.querySelector('.tube2015-sub-caption')")
    js("bell.remove();redraw();redraw()")
    check("repeated hydration never duplicates the caption","document.querySelectorAll('.tube2015-sub-caption').length===1 && caption()==='Subscribed'")

    check("no orphaned 960 on the desktop and no overlapping avatar", "box('h1').height<=29 && box('#avatar').top-box('h1').bottom>=12")
    check("single rating after changing theme and voting", "requests===1 && q('#dislike .tube2015-votes').textContent==='685' && document.querySelectorAll('#tube2015-rating').length===1")
    if CommandLine.arguments.contains("--capture"), let bitmap=view.bitmapImageRepForCachingDisplay(in:view.bounds) {
      view.cacheDisplay(in:view.bounds,to:bitmap)
      try! bitmap.representation(using:.png,properties:[:])!.write(to: URL(fileURLWithPath:".work/v160/modern.png"))
    }
    js("""
      titleNode.textContent=longTitle;
      document.documentElement.lang="ru";
      subscription.setAttribute('aria-label','Подписаться на канал');
      subscription.removeAttribute('aria-haspopup');
      subscription.setAttribute('class','yt-spec-button-shape-next yt-spec-button-shape-next--filled');
      subscription.textContent='Подписаться';
      count.textContent='8,9 тыс. подписчиков';
      document.dispatchEvent(new Event('yt-page-data-updated'));
      """)
    check("unsubscribe restores the red caption", "caption().includes('Подписаться') && subFace().includes('204, 24, 30')")
    js("wrap.remove();document.dispatchEvent(new Event('yt-page-data-updated'))")
    check("no ghost label when there is no channel button","!face()")
    js("q('#subscribe-button').append(wrap);document.dispatchEvent(new Event('yt-page-data-updated'))")
    js("watch.setAttribute('theater','');q('#full-bleed-container').append(player)")
    window.setContentSize(NSSize(width:2048,height:1055))
    next {
      verify("2048px, theater")
      js("""
        watch.removeAttribute('theater');q('#primary-inner').prepend(player);
        const previous=countNode;
        url.search='?v=aaaaaaaaaaa';document.dispatchEvent(new Event('yt-navigate-finish'));
        newTitle();document.dispatchEvent(new Event('yt-page-data-updated'));
        """)
      window.setContentSize(NSSize(width:1024,height:900))
      next {
        check("YouTube supplied a fresh counter", "countNode!==previous && !previous.isConnected")
        verify("1024px, second video")
        window.setContentSize(NSSize(width:1440,height:1000))
        js("toggle().click();pending({status:200,json:async()=>({id:'aaaaaaaaaaa',likes:42,dislikes:1})})")
        next {
          check("late response after switch off ignored", "!q('#tube2015-rating') && !q('.tube2015-votes') && !face()")
          check("off restores native layout", "!document.documentElement.hasAttribute('data-yt15') && sameGeometry()")
          check("off retains the original event target", "clickCounter() && countClicks===4")
          print("Modern watch failures:", failures)
          exit(failures==0 ? 0 : 1)
        }
      }
    }
  }
}
RunLoop.main.run()

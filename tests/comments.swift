import AppKit
import WebKit
let _=NSApplication.shared
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:820,height:510), styleMask:.borderless, backing:.buffered, defer:false)
let view=WebView(frame:window.frame,frameName:"comments",groupName:"offline")!
window.contentView=view
func read(_ path:String) -> String { try! String(contentsOfFile:path, encoding:.utf8) }
@discardableResult func js(_ code:String)->String { view.stringByEvaluatingJavaScript(from:code) ?? "nil" }
var fails=0
func check(_ message:String,_ expr:String) {
 let val=js("(()=>{try{return ("+expr+")?'PASS':'FAIL'}catch(err){return ''+err}})()")
 print(message,val)
 if val != "PASS" { fails += 1 }
}
let style=["theme","watch","dark","classic-watch","comments","actions"].map{read("extension/"+$0+".css")}.joined(separator:"\n")
let icon = "<span class='yt-spec-button-shape-next__icon'><yt-icon><svg viewBox='0 0 24 24'><rect fill='red' width='24' height='24'></rect></svg></yt-icon></span>"
let thread="""
<ytd-comment-thread-renderer>
  <ytd-comment-view-model>
    <div id="body">
      <div id="author-thumbnail"><a href="#"><yt-img-shadow><img alt=""></yt-img-shadow></a></div>
      <div id="main">
        <div id="header-author"><a id="author-text" href="#"><span>SilverMind</span></a><span id="published-time-text"><a href="#">3 месяца назад</a></span></div>
        <div id="content-text">Тестовый комментарий из далекого 2015 года. <a href="#">Ссылка на видео</a> и время <a href="#">0:51</a>.</div>
        <div id="action-buttons">
          <ytd-comment-action-buttons-renderer>
            <div id="toolbar">
              <ytd-toggle-button-renderer id="like-button"><button aria-pressed="false">\(icon)</button></ytd-toggle-button-renderer>
              <span id="vote-count-middle">17</span>
              <ytd-toggle-button-renderer id="dislike-button"><button aria-pressed="false">\(icon)</button></ytd-toggle-button-renderer>
              <ytd-button-renderer id="reply-button-end"><button><span>Ответить</span></button></ytd-button-renderer>
            </div>
          </ytd-comment-action-buttons-renderer>
        </div>
      </div>
      <div id="action-menu"><yt-icon-button><button id="button" aria-label="Другие действия">\(icon)</button></yt-icon-button></div>
    </div>
  </ytd-comment-view-model>
  <div id="replies">
    <ytd-comment-replies-renderer>
      <div id="more-replies"><button aria-expanded="false"><span>Все ответы (3)</span></button></div>
      <ytd-comment-view-model is-reply>
        <div id="body">
          <div id="author-thumbnail"><img alt=""></div><div id="main">
          <div id="header-author"><a id="author-text" href="#">Владислав</a><span id="published-time-text"><a href="#">2 дня назад</a></span></div>
          <div id="content-text"><a href="#">+SilverMind</a> Можно ещё версию в тёмном оформлении?</div>
          <div id="reply-button-end"><button>Ответить</button></div>
          </div>
        </div>
      </ytd-comment-view-model>
    </ytd-comment-replies-renderer>
  </div>
</ytd-comment-thread-renderer>
"""
let html = """
<!doctype html><html lang="ru" data-yt15="on" data-yt15-mode="light"><meta charset="UTF-8"><style>
html,body {margin:0;font:16px Arial} body{padding:10px} h2{font-size:20px}
ytd-comments, ytd-comments-header-renderer, ytd-comment-replies-renderer, ytd-comment-view-model, ytd-comment-thread-renderer, ytd-comment-action-buttons-renderer, #header,yt-icon-button, img,yt-img-shadow {display:block}
#body, #simple-box, #title,#toolbar,#header-author,ytd-toggle-button-renderer,ytd-button-renderer,button {display:flex;align-items:center}
#main, #placeholder-area {flex:1} #body {align-items:flex-start} #header, #simple-box {margin-bottom:24px}
img {background:#3590af;width:40px;height:40px;border-radius:50%} #replies img{background:#a060a4} #header img{background:#395445}
button {background:#ddd;border:none;height:40px;padding:12px;cursor:pointer;border-radius:25px}
a {text-decoration:none} svg {width:24px;height:24px}
\(style)</style>
<body><ytd-app><ytd-watch-flexy><ytd-comments id="comments">
<ytd-comments-header-renderer><div id="header"><div id="title"><h2 id="count"><yt-formatted-string>Комментарии (144)</yt-formatted-string></h2><div id="sort-menu"><button id="trigger" aria-haspopup="true"><yt-icon id="label-icon">≡</yt-icon><span id="label">Сначала популярные</span></button></div></div>
<ytd-comment-simplebox-renderer id="simple-box"><div id="author-thumbnail"><img alt=""></div><div id="placeholder-area"><span id="placeholder">Оставьте комментарий</span></div></ytd-comment-simplebox-renderer></div></ytd-comments-header-renderer>
\(thread)\(thread)</ytd-comments></ytd-watch-flexy></ytd-app></body></html>
"""
view.mainFrame.loadHTMLString(html,baseURL:nil)
DispatchQueue.main.asyncAfter(deadline:.now()+0.25) {
 js("""
 const q=s=>document.querySelector(s),box=s=>q(s).getBoundingClientRect(),st=s=>getComputedStyle(q(s));
 const ids=['#reply-button-end button','#vote-count-middle','#like-button button','#dislike-button button'];
 const hits=s=>{let r=box(s);return q(s).contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2))};
 """)
 print(js("JSON.stringify(['#count','#placeholder-area','#sort-menu','#author-thumbnail',...ids].map(s=>[s,box(s).left,box(s).top,box(s).width,box(s).height]))"))
 check("sort below composer","box('#count').bottom<box('#simple-box').top && box('#simple-box').bottom<box('#sort-menu').top")
 check("action ordering","ids.every((s,i)=>!i || box(s).left>=box(ids[i-1]).right)")
 check("hit test","[...ids,'#action-menu button','#trigger','#more-replies button'].every(hits)")
 check("author and date","st('#author-text').color==='rgb(22, 122, 198)' && st('#published-time-text a').fontSize==='11px'")
 check("vote count","st('#vote-count-middle').color==='rgb(22, 122, 198)'")
 check("thumb","getComputedStyle(q('#like-button button'),'::before').clipPath.startsWith('polygon')")
 check("reply and profile alignment","Math.abs(box('#author-text').left-box('[is-reply] #author-thumbnail').left)<1")

 js("document.documentElement.dataset.yt15Mode='dark';q('#like-button button').setAttribute('aria-pressed','true')")
 check("dark vote","st('#like-button button').color==='rgb(128, 195, 255)'")

 window.setContentSize(NSSize(width:375,height:700))
 check("narrow","document.body.scrollWidth<=innerWidth")
 js("document.documentElement.dir='rtl'")
 check("rtl","document.body.scrollWidth<=innerWidth")
 js("document.documentElement.removeAttribute('data-yt15')")
 check("restore","st('#author-thumbnail img').borderRadius==='50%' && box('#like-button button').height===40")
 exit(fails==0 ? 0:1)
}
RunLoop.main.run()

// swift -suppress-warnings -module-cache-path /tmp/tube15-modules tests/overflow.swift
// Offline. Use --legacy for in-process WebKit when sandboxed WK workers cannot start.
import AppKit
import WebKit

let _ = NSApplication.shared
func read(_ path:String) -> String { try! String(contentsOfFile:path, encoding:.utf8) }
let manifest = try! JSONSerialization.jsonObject(with:Data(read("extension/manifest.json").utf8)) as! [String:Any]
let injection = (manifest["content_scripts"] as! [[String:Any]])[0]
let css = (injection["css"] as! [String]).map { read("extension/" + $0) }.joined(separator:"\n")
let fixture = """
<!doctype html><html lang="en" dark><meta charset="utf-8">
<style>
yt-sheet-view-model, yt-list-view-model, yt-contextual-sheet-layout, ytd-menu-popup-renderer, tp-yt-paper-listbox,
yt-list-item-view-model, tp-yt-paper-item {display:block}
button, tp-yt-paper-item {padding:8px; border:0; width:220px; box-sizing:border-box}
[dark] {--wrong:white} html:not([dark]) {--wrong:#111}
.ytListItemViewModelTitle, .yt-list-item-view-model-wiz__title, yt-formatted-string, .yt-core-attributed-string {
  color:var(--wrong); -webkit-text-fill-color:var(--wrong)
}
button {background:var(--wrong)}
[aria-disabled=true] {opacity:.4;pointer-events:none}
svg {width:14px;height:14px} svg path:not([fill=none]) {fill:var(--wrong)}
\(css)
</style>
<ytd-popup-container>
  <tp-yt-iron-dropdown>
    <yt-sheet-view-model><yt-contextual-sheet-layout>
      <div class="yt-contextual-sheet-layout-wiz__content-container"><yt-list-view-model id="sheet" role="menu">
        <yt-list-item-view-model><button id="save" role="menuitem" aria-label="Save"><svg><path d="M0 0H8V8H0Z"/><path fill="none"/></svg>
          <div class="yt-list-item-view-model-wiz__title"><span class="yt-core-attributed-string">Save</span></div></button>
        </yt-list-item-view-model>
        <yt-list-item-view-model id="report" tabindex="0" role="menuitem">
          <div class="ytListItemViewModelTitle">Report</div>
        </yt-list-item-view-model>
        <yt-list-item-view-model aria-disabled="true" id="blocked"><span>Blocked</span></yt-list-item-view-model>
        <yt-list-item-view-model><button disabled id="disabled"><span>Disabled</span></button></yt-list-item-view-model>
      </yt-list-view-model></div>
    </yt-contextual-sheet-layout></yt-sheet-view-model>
  </tp-yt-iron-dropdown>
  <ytd-menu-popup-renderer><tp-yt-paper-listbox id="legacy">
    <ytd-menu-service-item-renderer><tp-yt-paper-item id="store" role="menuitem" tabindex="0">
      <yt-formatted-string>Сохранить</yt-formatted-string></tp-yt-paper-item></ytd-menu-service-item-renderer>
    <ytd-menu-navigation-item-renderer><tp-yt-paper-item id="flag" role="menuitem" tabindex="0">
      <yt-formatted-string>Пожаловаться</yt-formatted-string></tp-yt-paper-item></ytd-menu-navigation-item-renderer>
  </tp-yt-paper-listbox></ytd-menu-popup-renderer>
</ytd-popup-container>
<yt-list-item-view-model><span class="ytListItemViewModelTitle" id="other">Outside the popup</span></yt-list-item-view-model>
</html>
"""
let checks = #"""
(() => {
  const root=document.documentElement, q=s=>document.querySelector(s), css=s=>getComputedStyle(q(s));
  const tests=[], check=(label,ok)=>{if(!ok)throw Error(label);tests.push(label)};
  const targets=['#save','#report','#store','#flag'];
  let clicks=0;
  for(const id of [...targets,'#disabled'])q(id).addEventListener('click',()=>clicks++);
  check('native light-on-light fixture',css('#save span').webkitTextFillColor==='rgb(255, 255, 255)');
  for(const dark of [false,true]){
    root.dataset.yt15='on';
    root.dataset.yt15Mode=dark?'dark':'light';
    root.toggleAttribute('dark',!dark);
    const text=dark?'rgb(241, 243, 245)':'rgb(34, 34, 34)', panel=dark?'rgb(34, 37, 41)':'rgb(255, 255, 255)';
    const labels=['#save span','#report div','#store yt-formatted-string','#flag yt-formatted-string'];
    check('both menu surfaces',css('#sheet').backgroundColor===panel && css('#legacy').backgroundColor===panel);
    check('active text and WebKit fill',labels.every(s=>css(s).color===text && css(s).webkitTextFillColor===text));
    check('monochrome SVG',css('#save path').fill===text && css('#save [fill=none]').fill==='none');
    check('outside list untouched',css('#other').color===(dark?'rgb(17, 17, 17)':'rgb(255, 255, 255)'));
    check('disabled controls',q('#disabled').disabled && q('#blocked').getAttribute('aria-disabled')==='true' &&
      css('#blocked').pointerEvents==='none' && css('#blocked').opacity==='0.4' && css('#blocked span').color!==text);
    check('keyboard and ARIA',targets.every(s=>q(s).tabIndex===0 && q(s).role==='menuitem') &&
      q('#save').getAttribute('aria-label')==='Save');
    const start=clicks;
    for(const id of targets){
      const node=q(id), r=node.getBoundingClientRect();
      check(id+' hit target',node.contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2)));
      node.focus();
      check(id+' focus',document.activeElement===node);
      node.click();
    }
    q('#disabled').click();
    check('native click count',clicks===start+4);
  }
  root.removeAttribute('data-yt15');
  check('native palette restored',css('#save span').color==='rgb(17, 17, 17)');
  return 'PASS '+tests.length+' overflow checks';
})()
"""#
let frame = NSRect(x:0,y:0,width:560,height:540)
let window = NSWindow(contentRect:frame, styleMask:.borderless, backing:.buffered, defer:false)
func finish(_ result:String) -> Never {
    print(result)
    exit(result.hasPrefix("PASS ") ? 0 : 1)
}
if CommandLine.arguments.contains("--legacy") {
    let view = WebView(frame:frame,frameName:"overflow",groupName:"tube2015-tests")!
    window.contentView = view
    view.mainFrame.loadHTMLString(fixture, baseURL:nil)
    DispatchQueue.main.asyncAfter(deadline:.now()+0.4) {
        finish(view.stringByEvaluatingJavaScript(from:"try { " + checks + " } catch(e) {String(e)}") ?? "No result")
    }
} else {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    let view = WKWebView(frame:frame,configuration:config)
    window.contentView = view
    view.loadHTMLString(fixture,baseURL:nil)
    DispatchQueue.main.asyncAfter(deadline:.now()+1) {
        view.evaluateJavaScript(checks) { value, error in finish(value as? String ?? String(describing:error)) }
    }
}
DispatchQueue.main.asyncAfter(deadline:.now()+10) {finish("Timeout loading the fixture")}
RunLoop.main.run()

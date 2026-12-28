// One rating per desktop watch page. Leave native buttons, event handlers,
// ARIA state and changing YouTube text in place. No votes are ever submitted.
const tube2015Ratings = (() => {
  let current;
  function clean(item) {
    item?.bar?.remove();
    item?.up?.remove();
    item?.down?.remove();
  }
  function videoId(url) {
    const id = url.pathname === "/watch" ? new URLSearchParams(url.search).get("v")
      : url.pathname.match(/^\/live\/([\w-]{11})\/?$/)?.[1];
    return id && /^[\w-]{11}$/.test(id) ? id : null;
  }
  function pair(header) {
    const buttons = header.querySelector("#actions");
    if (!buttons || buttons.querySelector("#ryd-bar-container, #return-youtube-dislike")) return [];
    const group = buttons.querySelector("segmented-like-dislike-button-view-model,yt-segmented-like-dislike-button-view-model,"+
      "ytd-segmented-like-dislike-button-renderer,ytd-segmented-like-dislike-button-view-model");
    const find = kind => buttons.querySelector([kind+"-button-view-model","yt-"+kind+"-button-view-model",
      "#segmented-"+kind+"-button"].map(sel=>sel+" button:not([hidden])").join(","));
    const both = group?.querySelectorAll("button:not([hidden])");
    return [find("like") || both?.[0],find("dislike") || both?.[1]];
  }
  function state(like,dislike) {
    const active = el => el.getAttribute("aria-pressed")==="true" || el.getAttribute("aria-checked")==="true";
    return active(like) ? 1 : active(dislike) ? -1 : 0;
  }
  function count(button,node,value,label) {
    if (!node) {
      node = document.createElement("span");
      node.className = "tube2015-votes";
      node.setAttribute("aria-hidden","true");
    }
    if (node.textContent !== value) node.textContent = value;
    if (node.title !== label) node.title = label;
    if (node.parentNode !== button) button.append(node);
    return node;
  }
  function paint(item) {
    const {header, votes} = item;
    if (current !== item || !votes || !header.isConnected || item.id !== videoId(location)) return;
    const [like,dislike] = pair(header);
    if (!like || !dislike || like===dislike) { clean(item); return; }
    const now = state(like,dislike);
    const amount = (n,vote) => Math.max(0,n + Number(now===vote) - Number(item.initial===vote));
    const likes = amount(votes.likes,1), dislikes = amount(votes.dislikes,-1);
    const ru = document.documentElement.lang.toLowerCase().startsWith("ru");
    const format = new Intl.NumberFormat(ru?"ru-RU":"en-US");
    const a = format.format(likes), b = format.format(dislikes);
    const total = likes+dislikes;
    const ratio = total ? 100*likes/total : 0;
    const pct = n => +(n.toFixed(1))+"%";
    const source = (ru?"Оценка":"Estimate")+" · Return YouTube Dislike";
    const tip = "👍 "+a+(total?" ("+pct(ratio)+")":"")+"   👎 "+b+
      (total?" ("+pct(100-ratio)+")":"")+" · "+source;
    item.up = count(like,item.up,a,tip);
    item.down = count(dislike,item.down,b,tip);
    if (!total) { item.bar?.remove(); return; }
    if (!item.bar) {
      const bar = item.bar = document.createElement("a");
      bar.id = "tube2015-rating";
      bar.href = "https://returnyoutubedislike.com/";
      bar.target = "_blank";
      bar.rel = "noopener noreferrer";
      bar.append(document.createElement("i"));
    }
    const bar = item.bar;
    if (bar.title !== tip) {
      bar.title = tip;
      bar.setAttribute("aria-label",tip);
      bar.firstElementChild.style.width = ratio+"%";
    }
    const views = header.querySelector('[data-yt15-watch="views"]:not([hidden])');
    const target = views && !views.closest("button,a") ? views : header.querySelector("#actions");
    if (target && target !== bar.parentNode) target.append(bar);
  }
  return (header,userscript) => {
    const id = header && videoId(location);
    if (current && (current.id !== id || current.header !== header)) {
      clean(current);
      current = null;
    }
    if (!id) return;
    if (current) { paint(current); return; }
    const [like,dislike] = pair(header);
    if (!like || !dislike) return;
    const item = current = {id,header,initial:state(like,dislike)};
    const load = async () => userscript ? tube2015LoadVotes(id) :
      (globalThis.browser ?? globalThis.chrome).runtime.sendMessage({type:"tube2015.votes",videoId:id});
    load().then(votes => {
      if (item !== current || !votes) return;
      item.votes = votes;
      paint(item);
    }).catch(()=>{ /* An unavailable extension worker leaves YouTube unchanged. */ });
  };
})();

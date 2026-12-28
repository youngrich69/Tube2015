// Shared by the MV3 service worker and the generated userscript. All calls
// are read-only. Never accept a URL, headers, cookies or votes from a page.
const tube2015LoadVotes = (() => {
  const cache = new Map();
  let backoff = 0;
  const number = n => Number.isSafeInteger(n) && n >= 0;
  async function request(id) {
    const url = "https://returnyoutubedislikeapi.com/votes?videoId=" + id;
    let status, data;
    if (globalThis.webkit?.messageHandlers?.tube2015Votes) {
      const res = await globalThis.webkit.messageHandlers.tube2015Votes.postMessage(id);
      status = res.status;
      if (status === 200) data = JSON.parse(res.responseText);
    } else if (typeof GM !== "undefined" && typeof GM.xmlHttpRequest === "function") {
      const res = await GM.xmlHttpRequest({method:"GET",url,anonymous:true,timeout:7500,responseType:"text"});
      status = res.status;
      if (status === 200) data = JSON.parse(res.responseText);
    } else {
      const res = await fetch(url, {credentials:"omit",referrerPolicy:"no-referrer",
        redirect:"error",signal:AbortSignal.timeout(7500)});
      status = res.status;
      if (status === 200 || (status === undefined && res.ok)) data = await res.json();
    }
    if (status === 429) backoff = Date.now() + 120000;
    if (!data || data.id !== id || data.deleted || data.likesDisabled ||
        !number(data.likes) || !number(data.dislikes)) return null;
    return {likes:data.likes,dislikes:data.dislikes};
  }
  return id => {
    if (typeof id !== "string" || !/^[\w-]{11}$/.test(id)) return Promise.resolve(null);
    const entry = cache.get(id);
    if (entry && entry.expires > Date.now()) return entry.result;
    if (Date.now() < backoff) return Promise.resolve(null);
    if (cache.size >= 80) cache.delete(cache.keys().next().value);
    const next = {expires:Date.now()+300000};
    next.result = request(id).catch(()=>null).then(result=>{
      if (!result) next.expires = Date.now()+30000;
      return result;
    });
    cache.set(id,next);
    return next.result;
  };
})();

if (typeof document === "undefined") {
  const runtime = (globalThis.browser ?? globalThis.chrome).runtime;
  runtime.onMessage.addListener((message, sender, reply) => {
    if (sender.id !== runtime.id || sender.frameId !== 0 || message?.type !== "tube2015.votes" ||
        !/^https:\/\/(www\.)?youtube\.com\//.test(sender.url || "")) return false;
    tube2015LoadVotes(message.videoId).then(reply);
    return true;
  });
}

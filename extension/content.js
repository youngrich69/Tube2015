// The userscript build inserts the same stylesheet bundle here. The Web
// Extension instead lets the browser inject it at document_start.
(() => {
  "use strict";
  if (window.self !== window.top || location.protocol !== "https:" ||
      !["www.youtube.com", "youtube.com"].includes(location.host) ||
      /^\/(embed|live_chat|live_chat_replay|iframe_api|player_api)(\/|$)/.test(location.pathname)) return;

  const userCSS = null;
  const storage = userCSS ? null : (globalThis.browser ?? globalThis.chrome).storage;
  const key = "tube2015.theme.enabled";
  const modeKey = "tube2015.theme.mode";
  const id = "tube2015-switch";
  let enabled = true, dark = false, canSave = true, revision = 0;
  let host, power, palette, style, sheet, waiting, parentWatch;
  const endBar = "ytd-masthead #end, #masthead-container #end.ytd-masthead";
  let banner, bannerWatch, bannerTimer, homeIntersection, shortcut, startHero, stopHero;

  // One shared clock for the 3D pose, the paper plane and the button. No
  // animated-image frame delays, page-wide observers or changes to the player.
  function playIntro(ad, stage, panel, plane) {
    const motion = window.matchMedia?.("(prefers-reduced-motion: no-preference)");
    if (!motion?.matches || !window.requestAnimationFrame || !window.Image) return;
    const canvas = document.createElement("canvas");
    canvas.width = 480;
    canvas.height = 246;
    const ctx = canvas.getContext?.("2d");
    if (!ctx) return;
    const flyer = plane.cloneNode(true);
    flyer.setAttribute("class", "tube2015-flight");
    const frames = new Map();
    let task, previous, last = -1, stopped = false, path;
    let steady = 0, elapsed = -150, launched = false, landed = false;
    const decoded = new Set();
    const peek = document.createElement("img");
    peek.src = tube2015SamovarArt.peek;
    peek.alt = "";
    peek.draggable = false;
    stage.append(peek);
    function finish() {
      if (stopped) return;
      stopped = true;
      clearTimeout(timeout);
      window.cancelAnimationFrame(task);
      ad.removeAttribute("data-intro");
      ad.removeAttribute("data-landed");
      peek.remove();
      canvas.remove();
      flyer.remove();
      frames.clear();
      motion.removeEventListener?.("change", finish);
      document.removeEventListener("visibilitychange", finish);
    }
    function preload(index) {
      if (stopped || index >= tube2015SamovarArt.sheets.length || frames.has(index)) return;
      const image = new window.Image();
      image.src = tube2015SamovarArt.sheets[index];
      frames.set(index, image);
      return image.decode().then(() => decoded.add(index)).catch(finish);
    }
    function launch() {
      // Measure just once, at release. Fly over the headline on wide layouts.
      const box = panel.getBoundingClientRect();
      if (box.width < 980) { path = false; return; }
      const hand = stage.getBoundingClientRect(), target = plane.getBoundingClientRect();
      path = { x: hand.left - box.left + hand.width * .81,
               y: hand.top - box.top + hand.height * .584,
               endX: target.left - box.left + target.width / 2,
               endY: target.top - box.top + target.height / 2 };
      panel.append(flyer);
    }
    function fly(t) {
      if (t < 1440 || t > 2170) { if (path) flyer.remove(); return; }
      if (path === undefined) launch();
      if (!path) return;
      const p = (t - 1440) / 730;
      const ramp = n => Math.min(1, Math.max(0, n));
      const ease = n => n * n * (3 - 2 * n);
      const x = path.x + (path.endX - path.x) * ease(ramp((p - .09) / .91));
      const y = 11 + (path.y - 11) * (1 - ease(ramp(p / .34))) +
        (path.endY - 11) * ease(ramp((p - .69) / .31));
      flyer.style.opacity = String(Math.min(1, p * 10, (1 - p) * 14));
      flyer.style.transform = 'translate3d(' + x + 'px,' + y + 'px,0) translate(-50%,-50%) rotate(' +
        (-34 + ease(ramp(p / .36)) * 65 + ease(ramp((p - .7) / .3)) * 42) + 'deg)';
    }
    function draw(now) {
      if (stopped || !ad.isConnected || !motion.matches || document.hidden) return finish();
      const delta = previous === undefined ? 0 : Math.max(0, now - previous);
      previous = now;
      // Wait through the burst of layout work on a cold YouTube tab.
      // Keep the peeking pose and all copy readable while waiting.
      if (!launched) {
        steady = delta > 0 && delta <= 38 ? steady + 1 : 0;
        if (steady < 3) {
          task = window.requestAnimationFrame(draw);
          return;
        }
        launched = true;
        stage.append(canvas);
        ad.setAttribute("data-intro", "");
      }
      // A long task must not teleport the character or release the plane
      // early. Allow at most two 60 Hz poses per paint, including at 30 Hz.
      const next = elapsed + Math.min(delta, 1000 / 30);
      if (next >= 2600) return finish();
      const f = next < 0 ? Math.round(8 * Math.sin(-next / 150 * Math.PI / 2)) :
        Math.min(143, Math.round(next * .06));
      const index = Math.floor(f / 12);
      if (last !== f) {
        const frame = frames.get(index);
        if (!decoded.has(index) || !frame?.complete || !frame.naturalWidth) {
          task = window.requestAnimationFrame(draw);
          return;
        }
        ctx.clearRect(0, 0, 480, 246);
        ctx.drawImage(frame, (f % 4) * 480, (Math.floor(f / 4) % 3) * 246,
          480, 246, 0, 0, 480, 246);
        if (last < 0) peek.remove();
        last = f;
        for (const key of frames.keys()) if (key < index) frames.delete(key);
        preload(index + 2);
      }
      elapsed = next;
      fly(elapsed);
      if (elapsed >= 2120 && !landed) {
        landed = true;
        ad.setAttribute("data-landed", "");
      }
      task = window.requestAnimationFrame(draw);
    }
    if (typeof window.Image.prototype.decode !== "function" || document.hidden) {
      peek.remove();
      return;
    }
    motion.addEventListener?.("change", finish);
    document.addEventListener("visibilitychange", finish);
    ad.setAttribute("data-intro", "loading");
    const timeout = setTimeout(finish, 6500);
    Promise.all([preload(0), preload(1), preload(2)]).then(() => {
      if (!stopped) task = window.requestAnimationFrame(draw);
    });
    return finish;
  }

  function makeBanner() {
    function element(tag, name, text) {
      const node = document.createElement(tag);
      node.className = "tube2015-" + name;
      if (text) node.textContent = text;
      return node;
    }
    const ad = element("aside", "samovar");
    ad.id = "tube2015-samovar";
    ad.setAttribute("lang", "ru");
    ad.setAttribute("dir", "ltr");
    ad.setAttribute("aria-label", "SamovarVPN");
    const panel = element("div", "panel");
    const stage = element("div", "art");
    stage.setAttribute("aria-hidden", "true");
    const art = element("img", "still");
    art.alt = "";
    art.draggable = false;
    art.src = tube2015SamovarArt.still;
    art.decode?.().catch(() => {});
    stage.append(art);
    const copy = element("div", "copy");
    const title = element("div", "headline");
    title.append(element("span", "brand", "🔐SamovarVPN • "),
      element("span", "whitelist", "Обход белых списков"));
    const benefit = element("div", "benefit");
    benefit.append(element("strong", "triple", "Тройной VPN"),
      element("span", "ips", "3 IP в каждой локации"));
    copy.append(title, benefit);

    // The 50 GB campaign ends at local midnight. The base offer remains.
    const offer = element("span", "offer", "Трафик бесплатный и безлимитный");
    if (new Date().getFullYear() < 2027) {
      const info = element("details", "limit");
      const summary = element("summary", "question");
      const cap = element("span", "cap", "Лимит ");
      cap.append(element("strong", "gb", "50 ГБ"), element("span", "unused", " не расходуется"));
      summary.append(offer, element("span", "space", ". "), cap);
      info.append(summary, element("div", "explain",
        "С первого байта трафик идёт через российский сервер и не учитывается как зарубежный. SamovarVPN гарантирует доступ ко всем сервисам без доплат за зарубежный трафик в 2027 году."));
      copy.append(info);
    } else {
      copy.append(offer);
    }

    function telegramLink(name, url) {
      const anchor = element("a", name);
      anchor.href = url;
      anchor.target = "_blank";
      anchor.rel = "noopener noreferrer";
      anchor.addEventListener("click", event => event.stopPropagation());
      return anchor;
    }
    const action = element("div", "action");
    const link = telegramLink("telegram", "https://t.me/samovarvpn_bot");
    link.title = "@samovarvpn_bot";
    const plane = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    plane.setAttribute("viewBox", "0 0 24 24");
    plane.setAttribute("aria-hidden", "true");
    const shape = document.createElementNS(plane.namespaceURI, "path");
    shape.setAttribute("d", "M2 10.4 20.9 3c1.2-.4 1.7.1 1.4 1.4l-3.1 15.2c-.2 1.1-.9 1.4-1.9.7L12 16.4l-2.5 2.4c-.3.3-.6.6-1 .6l.4-5.5L18.8 5.9c.4-.4 0-.6-.5-.3L6.1 12.9 1.6 11.5c-.7-.2-.6-.7.4-1.1Z");
    plane.append(shape);
    link.append(plane, element("span", "cta", "Перейти на SamovarVPN"));
    const channel = telegramLink("channel", "https://t.me/samovarvpn_official");
    channel.textContent = "SamovarVPN Official";
    channel.title = "Канал @samovarvpn_official";
    action.append(link, channel);
    panel.append(stage, copy, action);
    ad.append(panel);
    startHero = () => { stopHero = playIntro(ad, stage, panel, plane); };
    link.setAttribute("aria-label", "Перейти на SamovarVPN в Telegram");
    return ad;
  }

  // The desktop masthead stays mounted across watch, theater, Shorts and
  // search. Keep its compact promotion out of the player and the search form.
  function syncBanner(attempt = 0) {
    clearTimeout(bannerTimer);
    bannerWatch?.disconnect();
    if (!enabled || /^\/(embed|live_chat|live_chat_replay|iframe_api|player_api)(\/|$)/.test(location.pathname)) {
      homeIntersection?.disconnect();
      shortcut?.remove();
      stopHero?.();
      banner?.remove();
      return;
    }
    const onHome = location.pathname === "/";
    const home = onHome && document.querySelector('ytd-browse[page-subtype="home"]:not([hidden])');
    const filters = home && home.querySelector("ytd-feed-filter-chip-bar-renderer, :scope > yt-chip-cloud-renderer, ytd-rich-grid-renderer > #header yt-chip-cloud-renderer");
    const row = filters && (filters.closest("ytd-rich-grid-renderer > #header") || filters);
    const bar = document.querySelector(endBar);
    if ((!bar || (onHome && !row)) && attempt < 18) {
      bannerTimer = setTimeout(() => syncBanner(attempt + 1), Math.min(80 * 2 ** attempt, 1000));
    }
    if (!row && !bar) { banner?.remove(); shortcut?.remove(); return; }
    banner ||= makeBanner();
    bannerWatch ||= new MutationObserver(() => syncBanner());
    if (row) {
      banner.removeAttribute("data-compact");
      if (row.previousElementSibling !== banner) row.before(banner);
      if (startHero) { startHero(); startHero = null; }
      // When the large creative scrolls above the viewport, the header gets a
      // small link. The original card remains in flow so the page never jumps.
      if (window.IntersectionObserver) {
        homeIntersection ||= new window.IntersectionObserver(([entry]) => {
          if (!enabled || location.pathname !== "/" || banner.hasAttribute("data-compact")) return;
          const end = document.querySelector(endBar);
          if (!entry.isIntersecting && entry.boundingClientRect.bottom <= 56 && end) {
            if (!shortcut) {
              shortcut = banner.querySelector(".tube2015-telegram").cloneNode(true);
              shortcut.id = "tube2015-samovar-shortcut";
              shortcut.addEventListener("click", event => event.stopPropagation());
            }
            if (shortcut.parentNode !== end) end.prepend(shortcut);
          } else shortcut?.remove();
        }, {rootMargin: "-56px 0px 0px 0px"});
        homeIntersection.observe(banner);
      }
      bannerWatch.observe(row.parentNode, {childList:true});
    } else {
      homeIntersection?.disconnect();
      shortcut?.remove();
      stopHero?.();
      banner.setAttribute("data-compact", "");
      if (banner.parentNode !== bar) bar.prepend(banner);
      bannerWatch.observe(bar, {childList:true});
    }
    // YouTube occasionally replaces the whole masthead instead of its buttons.
    for (const node of [bar?.parentNode, bar?.closest?.("ytd-masthead")?.parentNode,
                        row?.parentNode?.parentNode]) {
      if (node && node !== document.body) bannerWatch.observe(node, {childList:true});
    }
  }

  // Load the same static Roboto outlines on Windows and macOS. Binary font
  // sources need no remote URL, system installation or changes to site fonts.
  let localFaces;
  function useFonts(active) {
    if (!window.FontFace || !document.fonts) return;
    if (!active) {
      for (const face of localFaces || []) document.fonts.delete(face);
      return;
    }
    if (!localFaces) {
      localFaces = [];
      for (const [weight, base64] of Object.entries(tube2015Fonts)) {
        try {
          const raw = window.atob(base64);
          const bytes = new Uint8Array(raw.length);
          for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
          const face = new window.FontFace("Tube2015Roboto", bytes, { weight, display: "swap" });
          face.loaded.catch(() => document.fonts.delete(face));
          localFaces.push(face);
        } catch { /* Leave YouTube's Roboto fallback in place. */ }
      }
    }
    for (const face of localFaces) {
      if (face.status !== "error" && !document.fonts.has(face)) document.fonts.add(face);
    }
  }

  // YouTube inserts full-width shelves between arbitrary runs of videos.
  // Give each run its own last row. Never move a recommendation across a
  // shelf: reading order, tab order and the lazy loader must stay in sync.
  let feed, feedChanges, feedSize, feedTimer, filterChanges;
  const shortRows = new Set();
  const sections = new Map();
  const names = {
    en: ["Recommended", "More videos"],
    ru: ["Рекомендованные", "Другие видео"],
    hi: ["सुझाए गए वीडियो", "और वीडियो"],
    de: ["Empfohlen", "Weitere Videos"],
    fr: ["Vidéos recommandées", "Autres vidéos"],
    es: ["Recomendados", "Más vídeos"],
    pt: ["Recomendados", "Mais vídeos"],
    uk: ["Рекомендовані", "Інші відео"]
  };
  function selectedTopic() {
    const bar = feed.closest("ytd-browse")?.querySelector('yt-chip-cloud-renderer');
    if (!bar) return "";
    const chips = bar.querySelectorAll("yt-chip-cloud-chip-renderer");
    const selected = [...chips].find(item => item.hasAttribute("selected") ||
      item.querySelector('[aria-selected="true"], [aria-pressed="true"]'));
    // The first selectable chip is the unfiltered list. Skip "Custom feed".
    if (!selected || selected === [...chips].find(item => !item.querySelector("yt-icon, svg"))) return "";
    return (selected.querySelector("#text") || selected).textContent.trim().slice(0, 80);
  }
  function updateSections(next) {
    for (const [card, title] of sections) {
      if (!next.has(card)) card.removeAttribute("data-yt15-section");
      if (!next.get(card)) title?.remove();
    }
    for (const [card, label] of next) {
      if (!card.hasAttribute("data-yt15-section")) card.setAttribute("data-yt15-section", "");
      if (!label) { sections.set(card, null); continue; }
      const title = sections.get(card) || document.createElement("h2");
      title.className = "tube2015-section-name";
      if (title.textContent !== label) title.textContent = label;
      if (title.parentNode !== card) card.prepend(title);
      sections.set(card, title);
    }
    for (const card of sections.keys()) if (!next.has(card)) sections.delete(card);
  }
  function balanceRows() {
    if (!feed?.isConnected) return;
    const style = getComputedStyle(feed);
    const width = feed.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
    if (!(width > 0)) return;
    const columns = Math.max(1, Math.min(6, Math.floor(width / 192)));
    const lead = width >= 768 && style.containerName === "yt15-lead";
    const layout = new Map();
    const headings = new Map();
    const lang = document.documentElement.lang.toLowerCase().split("-")[0];
    const labels = names[lang] || names.en;
    const topic = selectedTopic();
    const run = [];
    function endRow() {
      if (!run.length) return;
      let count = run.length % columns;
      // Avoid stranding one video on its own after a complete line.
      if (count === 1 && run.length > columns && columns >= 3) {
        const left = Math.ceil((columns + 1) / 2);
        for (const item of run.slice(-columns - 1, -columns - 1 + left)) layout.set(item, left);
        count = columns + 1 - left;
      }
      if (count) for (const item of run.slice(-count)) layout.set(item, count);
      // Only label the first line of a contiguous block. No invented
      // channel names or Subscribe controls on mixed recommendations.
      const label = headings.size ? labels[1] : topic || labels[0];
      const firstLine = layout.get(run[0]) || columns;
      for (let i = 0; i < firstLine; i++) headings.set(run[i], i === 0 ? label : "");
      run.length = 0;
    }
    for (let i = lead ? 4 : 0; i < feed.children.length; i++) {
      const item = feed.children[i];
      if (item.hidden || item.matches("template,script,style")) continue;
      if (item.matches("ytd-rich-item-renderer:not([is-post],[is-slim-media])")) run.push(item);
      else endRow();
    }
    endRow();
    updateSections(headings);
    if (feed.dataset.yt15Columns !== String(columns)) feed.dataset.yt15Columns = columns;
    for (const item of shortRows) {
      if (!layout.has(item)) item.removeAttribute("data-yt15-row");
    }
    shortRows.clear();
    for (const [item, size] of layout) {
      if (item.dataset.yt15Row !== String(size)) item.dataset.yt15Row = size;
      shortRows.add(item);
    }
  }
  function syncFeed(attempt = 0) {
    if (!window.ResizeObserver) return;
    clearTimeout(feedTimer);
    const active = enabled && location.pathname === "/";
    const grid = active && document.querySelector(
      'ytd-browse[page-subtype="home"]:not([hidden]) ytd-rich-grid-renderer > #contents');
    if (grid && grid === feed) return balanceRows();
    feedChanges?.disconnect();
    feedSize?.disconnect();
    filterChanges?.disconnect();
    updateSections(new Map());
    feed?.removeAttribute("data-yt15-columns");
    for (const item of shortRows) item.removeAttribute("data-yt15-row");
    shortRows.clear();
    feed = grid || null;
    if (!feed) {
      if (active && attempt < 12) feedTimer = setTimeout(() => syncFeed(attempt + 1),
        Math.min(80 * 2 ** attempt, 1000));
      return;
    }
    // Observe direct siblings only. The first four renderers may receive
    // their links later, which changes the CSS lead and the grid's height.
    feedChanges ||= new MutationObserver(balanceRows);
    feedSize ||= new ResizeObserver(balanceRows);
    feedChanges.observe(feed, { childList: true });
    feedSize.observe(feed);
    const filters = feed.closest("ytd-browse")?.querySelector("yt-chip-cloud-renderer");
    if (filters) {
      filterChanges ||= new MutationObserver(balanceRows);
      filterChanges.observe(filters, { subtree: true, childList: true,
        attributeFilter: ["selected", "aria-pressed", "aria-selected"] });
    }
    balanceRows();
  }

  // Desktop YouTube sometimes puts its view count inside the title row and
  // sometimes wraps both in extra divs. Annotate the real nodes, never copy a
  // title from document.title or replace YouTube's controls.
  let watchHeader, watchObserver, watchTimer;
  const headerMarkers = new Map();
  // Keep the real YouTube button (including its accessible name, menu and
  // keyboard handler). The caption must survive a late bell/dropdown repaint.
  let subCaption;
  function markSubscribe(next) {
    const owner = watchHeader?.querySelector("#top-row #owner:not([hidden]),#owner:not([hidden])");
    const area = owner?.querySelector(":scope > #subscribe-button:not([hidden])") ||
      owner?.querySelector("#subscribe-button:not([hidden]),subscribe-button-view-model:not([hidden]),ytd-subscribe-button-renderer:not([hidden])");
    const buttons = !area ? [] : area.matches("button") ? [area] : Array.from(area.querySelectorAll('button,[role="button"]'));
    const choices = buttons.filter(el =>
      !el.closest('[hidden],ytd-menu-popup-renderer,[role=menu],tp-yt-paper-listbox,[role=menuitem]') &&
      !el.parentElement.closest("button") && (el.matches("button") || !el.querySelector("button")) &&
      el.getClientRects().length && getComputedStyle(el).visibility !== "hidden");
    if (!choices.length) { subCaption?.remove(); return; }
    const lang = document.documentElement.lang.toLowerCase().split("-")[0];
    const labels = {
      en: ["Subscribe","Subscribed"], ru: ["Подписаться","Вы подписаны"],
      uk: ["Підписатися","Ви підписані"], hi: ["सदस्यता लें","सदस्यता ली"],
      de: ["Abonnieren","Abonniert"], es: ["Suscribirme","Suscrito"],
      fr: ["S’abonner","Abonné"], pt: ["Inscrever-se","Inscrito"]
    }[lang];
    const nativeText = el => Array.from(el.childNodes).filter(child => child!==subCaption)
      .map(child=>child.textContent).join(" ").trim().replace(/\s+/g," ");
    const main = /^(?:subscribe\b|subscribed\b|unsubscribe|подписаться|вы подписаны|отписаться|подписка оформлена)/i;
    // Some renderers have both the notification preference and a separate
    // unsubscribe control. Only the primary control gets a caption.
    const btn = choices.find(el => main.test(nativeText(el)) || main.test(el.getAttribute("aria-label"))) ||
      choices.find(el => el.matches("button")) || choices[0];
    const visible = nativeText(btn);
    const name = btn.getAttribute("aria-label") || btn.title || visible;
    const known = labels?.findIndex(word => word.toLocaleLowerCase() === visible.toLocaleLowerCase()) ?? -1;
    const available = known===0 || /^(subscribe\b|подписаться|подпишитесь|підписатися|abonnieren\b)/i.test(name);
    const active = known===1 || btn.getAttribute("aria-pressed")==="true" ||
      btn.closest('[subscribed]:not([subscribed="false"]),[is-subscribed]:not([is-subscribed="false"])') ||
      /unsubscrib|subscribed|отписаться|вы подписаны|подписка оформлена|уведомлен|current setting|notifications?\b/i.test(name);
    const following = !!active || (!available && !!(
      btn.matches('[aria-haspopup=true],[aria-haspopup=menu],[class*="--tonal"],[class*="NextTonal"]') ||
      btn.closest('notification-preference-button-view-model,yt-subscription-notification-toggle-button-renderer') ||
      btn.querySelector('[class*="Dropdown"],[class*="dropdown"],[class*="railing-icon"],[class*="railingIcon"]') ||
      (!visible && btn.querySelector('svg,yt-icon'))));
    const text = labels?.[following ? 1 : 0] || (visible && visible.length < 30 ? visible : following ? "Subscribed" : "Subscribe");
    if (!subCaption) {
      subCaption = document.createElement("span");
      subCaption.className = "tube2015-sub-caption";
      subCaption.setAttribute("aria-hidden","true");
    }
    if (subCaption.textContent !== text) subCaption.textContent = text;
    if (subCaption.parentNode !== btn) btn.append(subCaption);
    next.set(btn,following ? "subscribed" : "subscribe");
  }
  // Some desktop accounts get a side panel instead of #bottom-row. Use the
  // video ID, never the title, to guard against stale data on SPA transitions.
  let descriptionCard, descriptionState;
  const videoKey = () => (new URLSearchParams(location.search).get("v") || location.pathname.split("/")[2] || "");
  function detailsOf(response) {
    const d = response?.videoDetails, m = response?.microformat?.playerMicroformatRenderer;
    if (!d?.videoId || typeof d.shortDescription !== "string") return;
    return {id:d.videoId, text:d.shortDescription.trim(), date:m?.publishDate || m?.uploadDate,
      views:d.isLive ? null : d.viewCount, category:m?.category};
  }
  // Read the JSON already supplied by YouTube without executing page code.
  function initialResponse(source) {
    const found = /\bytInitialPlayerResponse\s*=\s*(?=\{)/.exec(source);
    if (!found) return;
    const start = found.index + found[0].length;
    let depth=0, quoted=false;
    for (let i=start;i<source.length && i-start<6000000;i++) {
      const ch=source[i];
      if (quoted && ch==="\\") { i++; continue; }
      if (ch==='"') quoted=!quoted;
      if (quoted) continue;
      if (ch==="{") depth++;
      if (ch==="}" && !--depth) {
        try { return detailsOf(JSON.parse(source.slice(start,i+1))); }
        catch { return; }
      }
    }
  }
  function playerDetails(id) {
    let current;
    try { current=detailsOf(document.querySelector("#movie_player")?.getPlayerResponse?.()); } catch {}
    if (current?.id===id) return current;
    if (!document.scripts) return;
    for (const script of document.scripts) {
      if (script.hasAttribute("src")) continue;
      const source=script.textContent;
      if (!source.includes("ytInitialPlayerResponse") || !source.includes(id)) continue;
      const parsed=initialResponse(source);
      if (parsed?.id===id) return parsed;
    }
  }
  // Isolated content scripts cannot see the page-world player after a
  // client-side navigation. Request only the current public watch page,
  // once, without cookies, referrer, redirects, extra hosts or HTML insertion.
  async function loadDescription(state) {
    if (state!==descriptionState || state.request || state.details ||
        !/^[\w-]{11}$/.test(state.id) || videoKey()!==state.id ||
        location.pathname!=="/watch" || document.location?.origin!==location.origin) return;
    state.request=new AbortController();
    const expire=setTimeout(()=>state.request.abort(),6500);
    try {
      const res=await fetch(location.origin+"/watch?v="+state.id,{
        credentials:"omit",mode:"same-origin",redirect:"error",referrerPolicy:"no-referrer",
        signal:state.request.signal
      });
      if (!res.ok || !res.headers.get("content-type")?.includes("text/html") ||
          Number(res.headers.get("content-length"))>8000000) return;
      const html=await res.text();
      if (html.length>8000000 || state!==descriptionState || state.details ||
          videoKey()!==state.id || state.request.signal.aborted) return;
      const data=initialResponse(html);
      if (data?.id!==state.id) return;
      state.details=data;
      markWatchHeader();
    } catch { /* The native description tab remains available offline. */ }
    finally { clearTimeout(expire); }
  }
  function descriptionTab() {
    const watch = watchHeader?.closest("ytd-watch-flexy,ytd-watch-fixie");
    const railSelector=".ytSideRailViewModelHost,yt-side-rail-view-model,#fixed-side-menu";
    const rail=watch?.querySelector(railSelector) || document.querySelector(railSelector);
    const tabs = Array.from(rail ? rail.querySelectorAll('[role="tab"],button') :
      document.querySelectorAll('[role="tab"][aria-label],[role="tab"][aria-keyshortcuts]'));
    return tabs.find(el=>/^(?:description|описание|опис|descripci[oó]n|beschreibung|descrição|विवरण)(?:\s|$)/iu
      .test((el.getAttribute("aria-label") || el.textContent).trim()) ||
      /shift\s*\+\s*2\b/i.test(el.getAttribute("aria-keyshortcuts") || ""));
  }
  function linkify(node, text, id) {
    node.replaceChildren();
    let cursor=0;
    for (const found of text.matchAll(/https?:\/\/[^\s<>"\u0000-\u001f]+|\b(?:\d{1,2}:)?\d{1,3}:[0-5]\d\b/giu)) {
      const value=found[0].replace(/[.,;!?)\]}]+$/u,"");
      const a=document.createElement("a");
      if (/^https?:/i.test(value)) {
        let url;
        try { url=new URL(value); } catch { continue; }
        if (url.username || url.password || !/^https?:$/.test(url.protocol)) continue;
        a.href=url.href;
        a.target="_blank";
        a.rel="noopener noreferrer nofollow ugc";
      } else {
        const seconds=value.split(":").reduce((n,c)=>n*60+Number(c),0);
        a.href="/watch?v="+id+"&t="+seconds+"s";
        a.addEventListener("click",e=>{
          const player=document.querySelector("#movie_player");
          const video=player?.querySelector("video");
          if (e.ctrlKey||e.metaKey||e.altKey||e.shiftKey||videoKey()!==id||!video||
              player.classList.contains("ad-showing")||!Number.isFinite(video.duration)||seconds>video.duration) return;
          e.preventDefault();
          video.currentTime=seconds;
        });
      }
      node.append(text.slice(cursor,found.index));
      a.textContent=value;
      node.append(a);
      cursor=found.index+value.length;
    }
    node.append(text.slice(cursor));
  }
  function renderDescription(state, row, tab, ru) {
    const details=state.details;
    const text=details?.text || "";
    if (!text && !tab) { descriptionCard?.remove(); return; }
    const labels=ru ? ["Показать ещё","Свернуть","Описание","Категория"] :
      ["Show more","Show less","Description","Category"];
    if (!descriptionCard || descriptionCard.state!==state || descriptionCard.details!==details ||
        descriptionCard.ru!==ru || descriptionCard.hasTab!==!!tab) {
      descriptionCard?.remove();
      const card=descriptionCard=document.createElement("section");
      Object.assign(card,{state,details,ru,hasTab:!!tab,className:"tube2015-description"});
      card.setAttribute("aria-label",labels[2]);
      const copy=document.createElement("div");
      copy.className="tube2015-copy";
      copy.id="tube2015-description-text";
      copy.dir="auto";
      const panel=document.createElement("button");
      panel.type="button";
      panel.className="tube2015-panel";
      panel.textContent=labels[2];
      panel.addEventListener("click",()=>{
        const target=descriptionTab();
        if (target && target.getAttribute("aria-selected")!=="true") target.click();
      });
      if (tab) card.append(panel);
      if (text) {
        card.append(copy);
        const preview=text.split(/\r?\n/).slice(0,3).join("\n").trimEnd();
        const button=document.createElement("button");
        button.type="button";
        button.className="tube2015-expand";
        button.setAttribute("aria-controls",copy.id);
        const redraw=()=>{
          const short=preview.length>185 ? preview.slice(0,180).replace(/(?:^|\s)\S*$/u,"")+"…" : preview;
          linkify(copy,state.open ? text : short,state.id);
          if (state.open && details.category) {
            const category=document.createElement("div");
            category.className="tube2015-category";
            category.textContent=labels[3]+"  "+details.category;
            copy.append(category);
          }
          button.textContent=labels[Number(state.open)];
          button.setAttribute("aria-expanded",String(state.open));
        };
        redraw();
        if (details.category || preview!==text || text.length>185) {
          button.addEventListener("click",()=>{
            state.open=!state.open;
            redraw();
            if (!state.open && button.getBoundingClientRect().top<52) card.scrollIntoView({block:"center"});
          });
          card.append(button);
        }
      }
    }
    if (descriptionCard.parentNode!==row) row.append(descriptionCard);
  }
  function syncDescription() {
    const id=videoKey(), row=watchHeader?.querySelector("#top-row");
    const native=watchHeader?.querySelector("#bottom-row #description, #description-inline-expander");
    const inline=native?.offsetHeight && native.textContent.trim();
    if (!row || id!==descriptionState?.id || descriptionState?.header!==watchHeader || inline) {
      clearTimeout(descriptionState?.timer);
      descriptionState?.request?.abort();
      descriptionCard?.remove();
      descriptionCard=null;
      descriptionState=null;
      if (!row || !/^[\w-]{11}$/.test(id) || inline) return;
    }
    const state=descriptionState ||= {header:watchHeader,id,attempts:0,open:false};
    const tab=descriptionTab();
    if (!state.details && (!state.checked || state.checked!==document.scripts?.length || !state.timer)) {
      state.checked=document.scripts?.length;
      state.details=playerDetails(id);
    }
    if (!state.details && state.attempts>=2) loadDescription(state);
    if ((!state.details || !tab) && !state.timer && state.attempts<5) {
      state.timer=setTimeout(()=>{
        state.timer=null;
        if (state===descriptionState) markWatchHeader();
      },150*2**state.attempts++);
    }
    renderDescription(state,row,tab,document.documentElement.lang.toLowerCase().startsWith("ru"));
    return state.details;
  }
  // Keep the live view counter clickable. YouTube can put the view count
  // and relative publication time in a single text node or in separate rows.
  let dateLine;
  function updatePublication(stats,details) {
    const row = watchHeader?.querySelector("#top-row");
    // The watch experiment appends tooltip text, bidi control characters and
    // sometimes a second (hidden) timestamp. Parse the two visible fields
    // independently, so a badge or a line break cannot swallow either one.
    const clean = text => (text || "").replace(/[\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g,"")
      .replace(/\s+/gu," ").trim();
    const text = clean(stats?.innerText) || clean(stats?.textContent);
    const parts = /(\d[\d\s.,]*(?:(?:[KMB]|тыс\.?|млн\.?|млрд\.?)\s*)?(?:views?|просмотр(?:а|ов)?))/iu.exec(text);
    const rest = parts && text.slice(parts.index + parts[0].length);
    const relative = rest?.match(/\d+\s*[\p{L}.]{1,14}\s*(?:ago|назад)/iu)?.[0];
    const lang = document.documentElement.lang.toLowerCase().split("-")[0];
    if (!parts || !row || !["ru","en"].includes(lang) ||
        /(?:watching now|сейчас смотрят|в эфире)/iu.test(text)) {
      stats?.removeAttribute("data-yt15-count");
      dateLine?.remove();
      return;
    }
    // Structured data may still belong to the previous video during SPA
    // navigation. Only use exact numbers or a date bound to this video ID.
    const video = new URLSearchParams(location.search).get("v") || location.pathname.split("/")[2];
    const meta = key => document.querySelector('meta[itemprop="'+key+'"]')?.content;
    const sameVideo = video && meta("videoId") === video;
    const exact = details?.views || (sameVideo && meta("interactionCount"));
    const date = details?.date || (sameVideo && (meta("datePublished") || meta("uploadDate")));
    const iso = date && /^\d{4}-\d{2}-\d{2}/.exec(date)?.[0];
    const published = iso && new Date(iso+"T00:00:00Z");
    const ru = lang==="ru";
    let count = parts[1].trim(), when = relative;
    if (/^\d{1,15}$/.test(exact) && +exact > 0) {
      const word = ru ? ({one:"просмотр",few:"просмотра",many:"просмотров"})[new Intl.PluralRules("ru").select(+exact)] :
        +exact===1 ? "view" : "views";
      count = new Intl.NumberFormat(ru?"ru-RU":"en-US").format(+exact)+" "+word;
    }
    if (published && Number.isFinite(published.getTime()))
      when = published.toLocaleDateString(ru?"ru-RU":"en-US",{year:"numeric",month:"short",day:"numeric",timeZone:"UTC"});
    const info = watchHeader.querySelector("#description #info:not([hidden]), #description #info-strings:not([hidden])");
    const nativeDate = info?.textContent.trim() && info.getClientRects().length && info.offsetHeight > 0;
    if (!when && !nativeDate && rest.replace(/[\s•·,|–-]/gu,"")) {
      stats.removeAttribute("data-yt15-count");
      dateLine?.remove();
      return;
    }
    if (!when || nativeDate) {
      dateLine?.remove();
    } else {
      if (!dateLine) {
        dateLine = document.createElement("div");
        dateLine.className = "tube2015-date";
        dateLine.setAttribute("aria-hidden","true");
      }
      const caption = (ru ? "Опубликовано " : when===relative ? "Published " : "Published on ")+when;
      if (dateLine.textContent!==caption) dateLine.textContent=caption;
      if (dateLine.parentNode!==row) row.insertBefore(dateLine,descriptionCard?.parentNode===row ? descriptionCard : null);
    }
    if (stats.getAttribute("data-yt15-count")!==count) stats.setAttribute("data-yt15-count",count);
  }
  let alignFrame;
  function alignWatchAvatar() {
    alignFrame = null;
    const owner = watchHeader?.querySelector("#top-row #owner");
    const anchor = owner?.querySelector("#avatar");
    const image = anchor?.querySelector("img");
    if (!image || !anchor.offsetWidth) return;
    // Some avatar frames are translated upwards by the site's live badge.
    // Compare actual positions; don't move a correctly aligned avatar.
    const target = owner.getBoundingClientRect(), actual = image.getBoundingClientRect();
    if (target.height < 46 || Math.abs(actual.height-48)>2) return;
    const prior = parseFloat(anchor.style.getPropertyValue("--tube2015-avatar-offset")) || 0;
    const offset = Math.round((owner.querySelector("#channel-name")?.getBoundingClientRect().top ?? target.top) - actual.top + prior - 1);
    if (Math.abs(offset) <= 22 && offset !== prior) anchor.style.setProperty("--tube2015-avatar-offset",offset+"px");
  }
  function markWatchHeader() {
    const next = new Map();
    let stats;
    const h1 = watchHeader?.querySelector("h1");
    if (h1) {
      const title = h1.closest("#title") || h1;
      const infoSelector = "#info,#info-container,#view-count,#metadata-line,yt-view-count-renderer," +
        "yt-content-metadata-view-model,[class*='MetadataRow'],[class*='metadata-row']";
      const hasCount = el => el.matches(infoSelector) || el.querySelector(infoSelector) ||
        /[0-9].{0,20}(?:views?\b|просмотр|बार देखा|Aufrufe|vues|visualizaciones|visualizações|перегляд|再生|조회)/iu.test(el.textContent);
      let item = h1, root = title;
      // Stop at the heading row. Never treat the description, action menu
      // or a badge attached to the channel as a view count.
      for (let i = 0; i < 7 && item.parentElement; i++) {
        const group = item.parentElement;
        if (group === watchHeader || group.querySelector("#owner,#actions,#bottom-row")) break;
        stats = Array.from(group.children).find(s => s !== item &&
          !s.matches("[hidden],script,style,template,button,yt-icon") && hasCount(s));
        if (stats) { root = group; break; }
        item = group;
      }
      for (let node = h1; node && node !== watchHeader; node = node.parentElement) {
        next.set(node, "title");
        if (node === root || (node === title && !stats)) break;
      }
      next.set(root,"heading");
      if (stats) {
        next.set(stats, "views");
        for (const el of stats.querySelectorAll("span,yt-formatted-string,yt-attributed-string,div")) {
          if (el.childElementCount || el.closest("#tube2015-rating")) continue;
          const line = el.textContent.trim();
          if (line.length < 42 && /(?:\bago$|назад$|पहले$|^vor\s|^il y a\s)/iu.test(line) &&
              !/views?|просмотр/iu.test(line)) next.set(el,"age");
        }
      }
    }
    updatePublication(stats,syncDescription());
    markSubscribe(next);
    if (watchHeader && !alignFrame && typeof requestAnimationFrame==="function")
      alignFrame=requestAnimationFrame(alignWatchAvatar);
    for (const [node] of headerMarkers) {
      if (!next.has(node)) {
        node.removeAttribute("data-yt15-watch");
        node.removeAttribute("data-yt15-count");
      }
    }
    headerMarkers.clear();
    for (const [node, kind] of next) {
      if (node.getAttribute("data-yt15-watch") !== kind) node.setAttribute("data-yt15-watch",kind);
      headerMarkers.set(node,kind);
    }
  }
  function syncWatchMetadata(attempt = 0) {
    clearTimeout(watchTimer);
    const active = enabled && /^\/(watch|live|clip)(\/|$)/.test(location.pathname);
    const header = active && document.querySelector(
      ':is(ytd-watch-flexy,ytd-watch-fixie):not([hidden]) ytd-watch-metadata:not([hidden])');
    if (watchHeader !== header) {
      watchObserver?.disconnect();
      watchHeader?.querySelector("#owner #avatar")?.style.removeProperty("--tube2015-avatar-offset");
      watchHeader = header || null;
      if (header) {
        watchObserver ||= new MutationObserver(records => {
          if (records.some(({target,attributeName}) => {
            const node = target.nodeType === 1 ? target : target.parentElement;
            if (attributeName === "class") return node?.closest("#subscribe-button,subscribe-button-view-model");
            if (node?.closest("#actions")) return false;
            if (node?.closest("#description,#bottom-row"))
              return node.matches("#bottom-row,#description") || node.closest("#info,#info-strings");
            return true;
          })) markWatchHeader();
          tube2015Ratings(watchHeader,!!userCSS);
        });
        watchObserver.observe(header,{childList:true,subtree:true,characterData:true,
          attributeFilter:["hidden","class","subscribed","is-subscribed","aria-pressed","aria-checked","aria-label","aria-haspopup"]});
      }
    }
    if (descriptionState && !descriptionState.details) descriptionState.checked=null;
    if (header || headerMarkers.size || descriptionState) markWatchHeader();
    tube2015Ratings(header,!!userCSS);
    if (active && !header && attempt < 10 && document.body) {
      watchTimer = setTimeout(() => syncWatchMetadata(attempt + 1), Math.min(80 * 2 ** attempt,1000));
    }
  }

  function applyTheme() {
    const root = document.documentElement;
    if (enabled) {
      root.setAttribute("data-yt15-mode", dark ? "dark" : "light");
      root.setAttribute("data-yt15", "on");
    } else {
      root.removeAttribute("data-yt15");
      root.removeAttribute("data-yt15-mode");
    }
    useFonts(enabled);
    syncFeed();
    syncBanner();
    syncWatchMetadata();
    if (!power) return;
    const note = canSave ? "" : " · Не удалось сохранить настройку";
    power.setAttribute("aria-pressed", String(enabled));
    power.title = (enabled ? "Выключить тему 2015" : "Включить тему 2015") + " · Tube2015 1.6.1" + note;
    palette.title = (dark ? "Включить светлую тему 2015" : "Включить тёмную тему 2015") + " · Tube2015 1.6.1" + note;
    palette.setAttribute("aria-label", palette.title);
    palette.setAttribute("data-dark", String(dark));
    host.setAttribute("data-dark", String(dark && enabled));
  }

  async function loadPreference() {
    const current = ++revision;
    try {
      if (userCSS) {
        enabled = localStorage.getItem(key) !== "off";
        dark = localStorage.getItem(modeKey) === "dark";
      } else {
        const saved = await storage.local.get(["enabled", "mode"]);
        if (current !== revision) return;
        enabled = saved.enabled !== false;
        dark = saved.mode === "dark";
      }
      canSave = true;
    } catch {
      if (current !== revision) return;
      canSave = false;
    }
    applyTheme();
  }

  async function change(event) {
    event.stopPropagation();
    const current = ++revision;
    if (event.currentTarget === power) enabled = !enabled;
    else { dark = !dark; enabled = true; }
    applyTheme();
    const mode = dark ? "dark" : "light";
    try {
      if (userCSS) {
        localStorage.setItem(modeKey, mode);
        localStorage.setItem(key, enabled ? "on" : "off");
      } else {
        await storage.local.set({enabled, mode});
      }
      if (current === revision) canSave = true;
    } catch {
      if (current === revision) canSave = false;
    }
    applyTheme();
  }

  function installStyles() {
    if (!userCSS || (sheet && document.adoptedStyleSheets.includes(sheet))) return;
    if (style?.isConnected && style.sheet) return;
    if ("adoptedStyleSheets" in document && "replaceSync" in CSSStyleSheet.prototype) {
      try {
        sheet ||= new CSSStyleSheet();
        sheet.replaceSync(userCSS);
        document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
        return;
      } catch { sheet = null; }
    }
    style ||= document.createElement("style");
    style.id = "tube2015-css";
    style.textContent = userCSS;
    (document.head || document.documentElement).append(style);
  }

  function makeSwitch() {
    host = document.createElement("span");
    host.id = id;
    const shadow = host.attachShadow({ mode: "open" });
    const rules = document.createElement("style");
    rules.textContent = `
      :host { all: initial !important; display: inline-flex !important; flex: 0 0 auto !important;
        align-items: center !important; margin-inline-end: 12px !important; }
      button { appearance: none; cursor: pointer; border: 1px solid #bbb; border-radius: 2px 0 0 2px;
        box-sizing: border-box; user-select: none; font: 500 12px/1 var(--yt15-font, Roboto, Arial, sans-serif); display: grid;
        place-items: center; background: linear-gradient(#fff,#ededed); color: #444; min-width: 49px;
        height: 28px; padding: 0 10px; box-shadow: 0 1px 1px #0001; }
      button[aria-pressed="true"] { border-color: #b0181e; color: white;
        background: linear-gradient(#dc2429,#c31920); text-shadow: 0 -1px #981515; }
      .palette { min-width: 30px; padding: 0 6px; border-inline-start: 0; border-radius: 0 2px 2px 0; }
      :host([data-dark="true"]) .palette { color: #ffc76a; background: #35373b; border-color: #52555b; }
      svg { width: 14px; height: 14px; fill: currentColor; }
      .palette[data-dark="true"] .moon, .palette[data-dark="false"] .sun { display: none; }
      button:hover { filter: brightness(.91); }
      button:active { box-shadow: inset 0 1px 4px #0004; }
      button:focus-visible { position: relative; outline: 2px solid #167ac6; outline-offset: 2px; }
      @media(max-width: 850px) {
        :host { margin-inline-end: 4px !important; }
        button { min-width: 37px; padding: 0 4px; font-size: 11px; height: 27px; }
        .palette { min-width: 26px; padding: 0 4px; }
      }`;
    power = document.createElement("button");
    power.type = "button";
    power.textContent = "2015";
    power.setAttribute("aria-label", "Тема YouTube 2015 года");
    palette = document.createElement("button");
    palette.type = "button";
    palette.className = "palette";
    // Construct nodes directly: no inline JS, HTML strings or remote assets.
    const ns = "http://www.w3.org/2000/svg";
    const svg = document.createElementNS(ns, "svg");
    svg.setAttribute("viewBox", "0 0 24 24");
    svg.setAttribute("aria-hidden", "true");
    for (const [name, path] of [
      ["moon", "M21.7 14.3A10 10 0 0 1 9.7 2.3a10 10 0 1 0 12 12Z"],
      ["sun", "M12 6a6 6 0 1 0 .01 0ZM11 0h2v4h-2zM11 20h2v4h-2zM0 11h4v2H0zM20 11h4v2h-4zM2.8 4.2l1.4-1.4L7 5.6 5.6 7zM17 18.4l1.4-1.4 2.8 2.8-1.4 1.4zM17 5.6l2.8-2.8 1.4 1.4L18.4 7zM2.8 19.8 5.6 17 7 18.4l-2.8 2.8z"]
    ]) {
      const shape = document.createElementNS(ns, "path");
      shape.setAttribute("class", name);
      shape.setAttribute("d", path);
      svg.append(shape);
    }
    palette.append(svg);
    power.addEventListener("click", change);
    palette.addEventListener("click", change);
    shadow.append(rules, power, palette);
    applyTheme();
  }

  function attach() {
    if (host?.isConnected) return true;
    const bar = document.querySelector(endBar);
    if (!bar) return false;
    if (!host) makeSwitch();
    bar.prepend(host);
    parentWatch?.disconnect();
    parentWatch = new MutationObserver(() => {
      if (bar.isConnected && !host.isConnected) bar.prepend(host);
    });
    parentWatch.observe(bar, { childList: true });
    return true;
  }

  function sync() {
    installStyles();
    applyTheme();
    if (attach() || waiting) return;
    // Only observe page hydration until the masthead exists.
    const watcher = waiting = new MutationObserver(() => {
      if (attach()) { watcher.disconnect(); waiting = null; }
    });
    watcher.observe(document.documentElement, { subtree: true, childList: true });
    setTimeout(() => {
      watcher.disconnect();
      if (waiting === watcher) waiting = null;
    }, 15000);
  }

  function start() {
    if (document.getElementById(id) || document.documentElement.hasAttribute("data-tube2015-loaded")) return;
    document.documentElement.setAttribute("data-tube2015-loaded", "");
    if (userCSS) {
      window.addEventListener("storage", event => {
        if (event.key === key || event.key === modeKey || event.key === null) loadPreference();
      });
    } else {
      enabled = false;
      storage.onChanged.addListener((changes, area) => {
        if (area === "local" && (changes.enabled || changes.mode)) loadPreference();
      });
    }
    loadPreference();
    sync();
    document.addEventListener("yt-navigate-finish", sync);
    document.addEventListener("load",e=>{
      if (watchHeader && e.target.matches?.("#owner #avatar img") && watchHeader.contains(e.target))
        alignWatchAvatar();
    },true);
    document.addEventListener("yt-page-type-changed", sync);
    window.addEventListener("popstate", sync);
    document.addEventListener("yt-page-data-updated", sync);
    document.addEventListener("DOMContentLoaded", sync, { once: true });
    window.addEventListener("pageshow", event => {
      if (event.persisted) { loadPreference(); sync(); }
    });
  }

  if (document.documentElement) start();
  else {
    const ready = new MutationObserver(() => {
      if (!document.documentElement) return;
      ready.disconnect();
      start();
    });
    ready.observe(document, { childList: true });
  }
})();

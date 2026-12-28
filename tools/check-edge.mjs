// Run after tools/pack.mjs. The resulting file runs locally in a browser.
// It uses the ZIP's exact content scripts and CSS, with synthetic responses.
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {readFileSync, mkdirSync, writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';

process.chdir(fileURLToPath(new URL('..', import.meta.url)));
const archive = 'dist/Tube2015-Chrome-Opera.zip';
const digest = createHash('sha256').update(readFileSync(archive)).digest('hex');
execFileSync('unzip', ['-tq', archive]);
function unpack(name) {
  assert.match(name, /^[\w.-]+\.(?:json|js|css)$/);
  return execFileSync('unzip', ['-p', archive, name], {encoding:'utf8', maxBuffer:8*1024*1024});
}
const manifest = JSON.parse(unpack('manifest.json'));
assert.equal(manifest.manifest_version, 3);
assert.match(manifest.version, /^\d+(?:\.\d+){1,3}$/);
assert.equal(manifest.content_scripts.length, 1);
const [files] = manifest.content_scripts;
const js = files.js.map(unpack).join('\n');
const css = files.css.map(unpack).join('\n');
assert.doesNotMatch(js, /<\/script/i);
assert.doesNotMatch(css, /<\/style|@import|url\s*\(/i);
const watch = readFileSync('tests/watch.html', 'utf8');
const fixtureCSS = watch.match(/<style>([\s\S]*?)<\/style>/)[1];
const fixtureHTML = watch.match(/<body>([\s\S]*?)<script>/)[1];
assert.doesNotMatch(fixtureHTML, /<(script|iframe)|\bsrc\s*=/i);

async function verify(boot) {
  const q = css => document.querySelector(css);
  const root = document.documentElement;
  const live = q('#edge-state'), summary = q('#edge-note'), progress = q('#edge-progress');
  const badges = [...document.querySelectorAll('#edge-list li')];
  let index = 0;
  const refresh = () => {
    progress.value = index;
    live.textContent = 'Проверено ' + index + ' из ' + badges.length;
    if (badges[index]) badges[index].dataset.state = 'running';
  };
  const pass = ok => {
    if (!ok) throw new Error('check');
    badges[index++].dataset.state = 'pass';
    refresh();
  };
  const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
  const until = async check => {
    for (let n = 0; n < 100; n++) {
      if (check()) return;
      await wait(35);
    }
    throw new Error('timeout');
  };

  // No browser profile, cookies, real video IDs or extension storage.
  const store = {enabled:true, mode:'light'};
  const mock = {chrome:{
    storage:{local:{get:async () => ({...store}), set:async v => Object.assign(store,v)},
      onChanged:{addListener(){}}},
    runtime:{sendMessage:async message => message.type === 'tube2015.votes' ? {likes:750, dislikes:250} : null}
  }};
  const ids = ['Offline0001','Offline0002','Offline0003'];
  const origin = 'https://www.youtube.com';
  const url = new URL('/watch?v=' + ids[0], origin);
  // The file stays on file://. Supply the document origin used by the
  // extension's same-origin guard and bind real DOM methods to the document.
  const page = new Proxy({}, {get(_,name) {
    if (name === 'location') return url;
    const value = document[name];
    return typeof value === 'function' ? value.bind(document) : value;
  }});
  const requests = [];
  const response = (id, text) => 'var ytInitialPlayerResponse = ' + JSON.stringify({
    videoDetails:{videoId:id, shortDescription:text, viewCount:'98135'},
    microformat:{playerMicroformatRenderer:{publishDate:'2023-12-29'}}
  }) + ';';
  const fetchFixture = async (target,options) => {
    requests.push({target, options});
    return {ok:true, headers:{get:key => key === 'content-type' ? 'text/html' : null},
      text:async () => response(ids[2], 'Третий пример') + 'window.executedFixture = true;'};
  };
  const original = q('#bottom-row'), expand = q('#expand'), player = q('#movie_player');
  const video = q('video'), watch = q('ytd-watch-flexy'), metadata = q('#edge-data');
  const card = () => q('.tube2015-description');
  const copy = () => card()?.querySelector('.tube2015-copy');
  const button = () => card()?.querySelector('.tube2015-expand');
  const fire = name => document.dispatchEvent(new Event(name));
  const navigate = id => {
    url.search = '?v=' + id;
    watch.setAttribute('video-id', id);
    fire('yt-navigate-finish');
  };

  try {
    refresh();
    boot(new URL('https://example.invalid/'), page, mock, fetchFixture);
    pass(!root.hasAttribute('data-tube2015-loaded') && !q('#tube2015-switch'));

    const plain = '<b data-fixture>Только текст</b>';
    const long = ['Первый пример. https://example.org/foo','1:03 Глава',plain,
      'Проверка ссылок','javascript:alert(1)','Ещё одна строка','Последняя строка'].join('\n');
    metadata.textContent = response(ids[0], long);
    watch.setAttribute('video-id',ids[0]);
    let clicks = 0, panels = 0;
    expand.addEventListener('click', () => clicks++);
    boot(url, page, mock, fetchFixture);
    await until(() => q('#tube2015-rating i') && q('#tube2015-switch'));
    const controls = q('#tube2015-switch').shadowRoot;
    pass(root.dataset.yt15 === 'on' && q('#tube2015-samovar[data-compact]')?.offsetHeight > 0 &&
      q('#tube2015-rating i').style.width === '75%' && q('#like .tube2015-votes')?.textContent === '750' &&
      q('#dislike .tube2015-votes')?.textContent === '250');

    expand.click();
    pass(!card() && original.offsetHeight > 0 && clicks === 1 && q('#expand') === expand);
    const rail = document.createElement('div'), tab = document.createElement('button');
    rail.className = 'ytSideRailViewModelHost';
    tab.setAttribute('role', 'tab');
    tab.textContent = 'Описание';
    tab.addEventListener('click', () => { panels++; tab.setAttribute('aria-selected','true'); });
    rail.append(tab);
    q('#secondary-inner').prepend(rail);
    original.hidden = true;
    fire('yt-page-data-updated');
    await until(() => button());
    const collapsed = card().offsetHeight;
    pass(collapsed > 0 && card().getBoundingClientRect().top >= q('#actions').getBoundingClientRect().bottom - 1 &&
      button().getAttribute('aria-expanded') === 'false' && panels === 0);
    button().click();
    const open = card().offsetHeight > collapsed && button().getAttribute('aria-expanded') === 'true' &&
      copy().textContent.includes('Последняя строка');
    const link = copy().querySelector('a[href="https://example.org/foo"]');
    const safe = copy().textContent.includes(plain) && !copy().querySelector('[data-fixture],script') &&
      link?.relList.contains('noopener') && link.relList.contains('noreferrer') &&
      copy().querySelector('a[href="/watch?v='+ids[0]+'&t=63s"]') && copy().querySelectorAll('a').length === 2;
    button().click();
    pass(open && Math.abs(card().offsetHeight - collapsed) < 2 && button().getAttribute('aria-expanded') === 'false');
    pass(safe);
    card().querySelector('button.tube2015-panel').click();
    fire('yt-navigate-finish');
    fire('yt-page-data-updated');
    pass(panels === 1 && tab.getAttribute('aria-selected') === 'true' &&
      document.querySelectorAll('.tube2015-description').length === 1);

    navigate(ids[1]);
    const clean = !card()?.textContent.includes('Первый пример');
    metadata.textContent = response(ids[1], 'Второй пример');
    fire('yt-page-data-updated');
    await until(() => copy()?.textContent.includes('Второй пример'));
    pass(clean && !card().textContent.includes('Первый пример'));
    navigate(ids[2]);
    fire('yt-page-data-updated');
    await until(() => copy()?.textContent.includes('Третий пример'));
    const req = requests[0];
    pass(requests.length === 1 && req.target === origin+'/watch?v='+ids[2] &&
      req.options.credentials === 'omit' && req.options.mode === 'same-origin' &&
      req.options.redirect === 'error' && req.options.referrerPolicy === 'no-referrer' && !window.executedFixture);

    original.hidden = false;
    await until(() => !card());
    controls.querySelector('.palette').click();
    await until(() => root.dataset.yt15Mode === 'dark');
    pass(q('#bottom-row') === original && original.offsetHeight > 0 && store.mode === 'dark');
    controls.querySelector('button').click();
    await until(() => !root.hasAttribute('data-yt15'));
    pass(!card() && !q('#tube2015-rating') && !q('#tube2015-samovar') &&
      q('video') === video && q('#movie_player') === player && q('#expand') === expand);
    if (index !== badges.length) throw new Error('count');
    root.dataset.result = 'pass';
    live.textContent = 'Все ' + index + ' проверок пройдены';
    summary.textContent = 'На тестовой странице описание и кнопки работают.';
  } catch {
    root.dataset.result = 'fail';
    if (badges[index]) badges[index].dataset.state = 'fail';
    live.textContent = 'Проверка остановилась';
    summary.textContent = 'Пункт ' + (index + 1) + ' не пройден. Сохраните снимок экрана для отчёта.';
  }
}

const tests = [
  'Тема не включается на постороннем сайте',
  'Баннер в шапке и соотношение оценок 750 к 250',
  'Штатная кнопка под видео открывает описание',
  'При боковой панели описание появляется под видео',
  '«Показать ещё» раскрывает текст, «Свернуть» скрывает',
  'Безопасные ссылки и переход к отметке 1:03',
  'Кнопка «Описание» открывает родную панель один раз',
  'Следующий ролик получает своё описание',
  'Резервное описание загружается из локального примера',
  'В тёмной теме сохраняется штатное описание',
  'Выключение темы сохраняет плеер и кнопки'
];

const report = `<!doctype html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:; font-src data:; connect-src 'none'; form-action 'none'; base-uri 'none'">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Проверка Tube2015 ${manifest.version}</title>
<style>
${fixtureCSS}
${css}
html,body { overflow:hidden }
#edge-page { position:absolute; left:-3000px; width:1440px; height:1050px; overflow:hidden; pointer-events:none; }
#edge-report {
  position:fixed; inset:0; overflow:auto; color-scheme:light;
  background:#f1f1f1; color:#222; font:15px/1.4 'Segoe UI',Arial,sans-serif;
}
#edge-report main { max-width:690px; margin:0 auto; padding:24px 14px 40px }
#edge-report article { padding:22px 26px; background:white; box-shadow:0 1px 3px #0002; border-top:3px solid #cc181e }
#edge-report header { display:flex; flex-wrap:wrap; align-items:center; justify-content:space-between; gap:8px; margin-bottom:20px }
#edge-report b { display:inline-block; border-radius:3px; background:#cc181e; color:white; padding:3px 7px; margin-right:5px }
#edge-report h1 { font:600 24px/1.18 'Segoe UI',Arial,sans-serif; margin:0 0 5px }
#edge-report p { margin:0; color:#565656 }
#edge-report progress { appearance:none; display:block; width:100%; height:4px; margin:18px 0 8px; background:#e6e6e6; accent-color:#167ac6; border:0 }
#edge-report progress::-webkit-progress-bar { background:#e6e6e6 }
#edge-report progress::-webkit-progress-value { background:#167ac6 }
#edge-report ol { padding:0; margin:0; list-style:none; counter-reset:test }
#edge-report li { display:flex; align-items:center; padding:7px 0; gap:11px; border-bottom:1px solid #eee; counter-increment:test; font-size:14px }
#edge-report li::before { content:counter(test); flex:none; text-align:center; width:20px; height:20px; font:bold 12px/20px Arial; color:#666; background:#eee; border-radius:50% }
#edge-report li[data-state=running]::before { background:#167ac6; color:white }
#edge-report li[data-state=pass]::before { content:"✓"; background:#dff1e6; color:#126032 }
#edge-report li[data-state=fail]::before { content:"×"; background:#cc181e; color:white }
[data-result=pass] #edge-report h1 { color:#146837 }
[data-result=fail] #edge-report h1, #edge-report li[data-state=fail] { color:#b41219 }
#edge-report footer { margin-top:17px; font-size:13px; line-height:1.45; color:#565656 }
#edge-report small { display:block; font-size:12px; margin-top:12px; color:#666; overflow-wrap:anywhere }
#edge-report button { padding:6px 11px; color:#333; background:linear-gradient(#fff,#f0f0f0); border:1px solid #ccc; border-radius:2px; font-size:13px }
@media(max-width:560px){ #edge-report main { padding:10px } #edge-report article { padding:14px } }
</style>
</head>
<body>
<div id="edge-report"><main><article>
<header><div><b>Tube2015</b> ${manifest.version} · Проверка без сети</div><button type="button" onclick="location.reload()">Повторить</button></header>
<h1 id="edge-state" aria-live="polite">Подготовка страницы…</h1>
<p id="edge-note">Проверяем описание, кнопки и переходы между роликами.</p>
<noscript>Откройте этот файл в Microsoft Edge с включённым JavaScript.</noscript>
<progress id="edge-progress" aria-label="Пройдено" max="${tests.length}" value="0"></progress>
<ol id="edge-list">${tests.map(label=>'<li>'+label+'</li>').join('')}</ol>
<footer>Используются скрипты и стили из ZIP. Страница YouTube, оценки и функции расширений браузера имитируются локально. Для проверки установки и работы на самом YouTube нужен отдельный запуск расширения. Этот файл ничего не устанавливает и не отправляет данные.
<small>Tube2015-Chrome-Opera.zip · SHA-256<br>${digest}</small></footer>
</article></main></div>
<div id="edge-page" inert aria-hidden="true">${fixtureHTML}</div>
<script id="edge-data" type="text/plain"></script>
<script>
function runExtension(location, document, globalThis, fetch) {
${js}
}
(${verify.toString()})(runExtension);
</script>
</body></html>`;
const out = '.work/v161/Test-Tube2015-Edge.html';
mkdirSync('.work/v161', {recursive:true});
writeFileSync(out, report);
console.log(out, '· Tube2015', manifest.version, '· SHA-256 ZIP', digest);


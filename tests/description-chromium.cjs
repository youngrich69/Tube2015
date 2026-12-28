// node tests/description-chromium.cjs [unpacked-extension-folder]
// Requires Playwright and its full Chromium build (npx playwright install chromium).
// The isolated MV3 content script runs unchanged. Only the watch page is a fixture.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { chromium } = require(process.env.PLAYWRIGHT_PATH || 'playwright');

const extension = fs.realpathSync(process.argv[2] || path.join(__dirname, '..', 'extension'));
const manifest = JSON.parse(fs.readFileSync(path.join(extension, 'manifest.json'), 'utf8'));
assert.equal(manifest.manifest_version, 3);
for (const script of manifest.content_scripts) {
  for (const file of [...script.css, ...script.js]) assert.ok(fs.existsSync(path.join(extension, file)), file);
}
const watch = fs.readFileSync(path.join(__dirname, 'watch.html'), 'utf8');
const video = 'kxOuG8jMIgI', next = 'ZZZa9qyU2AQ';
const url = 'https://www.youtube.com/watch?v=' + video;
const plain = '<b data-fixture="text">только текст</b>';
const long = [
  'Первый ролик. Подробнее https://example.org/foo', '1:03 Начало сборки', plain,
  'Проверяем блок питания', 'Процессор и память', 'Сборка', 'Тест в играх',
  'javascript:alert(1)', 'Итоги', 'Последняя строка описания'
].join('\n');
const response = {
  videoDetails: {videoId: video, shortDescription: long},
  microformat: {playerMicroformatRenderer: {publishDate: '2023-12-29'}}
};
function fixture(side) {
  // Page-world data must not be injected directly into the extension's world.
  const data = JSON.stringify(response).replaceAll('<', '\\u003c');
  const panel = '<div class="ytSideRailViewModelHost"><div role="tablist">' +
    '<button role="tab" aria-label="Comments" aria-selected="true">Comments</button>' +
    '<button role="tab" aria-label="Description" aria-selected="false">Description</button></div></div>';
  const setup = `<script>
    const native = document.querySelector('#bottom-row'), video = document.querySelector('video'),
      player = document.querySelector('#movie_player'), expand = document.querySelector('#expand'),
      tab = document.querySelector('[role="tab"][aria-label="Description"]');
    let panelClicks = 0, nativeClicks = 0;
    player.getPlayerResponse = () => window.ytInitialPlayerResponse;
    expand.addEventListener('click', () => { ++nativeClicks; expand.setAttribute('aria-expanded','true'); });
    tab?.addEventListener('click', () => { ++panelClicks; tab.setAttribute('aria-selected','true'); });
  </script>`;
  return watch.replace('<body>', `<script id="initial">var ytInitialPlayerResponse = ${data};</script><body>`)
    .replace('<ytd-watch-flexy ', `<ytd-watch-flexy video-id="${video}" `)
    .replace('<div id="bottom-row">', side ? '<div id="bottom-row" hidden>' : '<div id="bottom-row">')
    .replace('<div id="secondary-inner">', '<div id="secondary-inner">' + (side ? panel : ''))
    .replace('</body>', setup + '</body>');
}

async function check(page) {
  page.setDefaultTimeout(5000);
  const card = page.locator('.tube2015-description');
  const copy = card.locator('.tube2015-copy');
  const expand = card.locator('button.tube2015-expand');
  const native = page.locator('#bottom-row');
  const start = async rail => {
    await page.goto(url + (rail ? '&rail=1' : ''));
    await page.locator('html[data-yt15="on"] #tube2015-switch').waitFor();
    await page.locator('#tube2015-samovar[data-compact]').waitFor();
  };

  await start(false);
  await native.waitFor();
  await page.locator('#expand').click();
  assert.equal(await card.count(), 0, 'visible inline copy must win');
  assert.ok(await page.evaluate(() => nativeClicks === 1 && native === document.querySelector('#bottom-row')));
  console.log('PASS original inline description, native button and event listener');

  await start(true);
  assert.equal(await native.isVisible(), false);
  await copy.filter({hasText:'Первый ролик'}).waitFor();
  assert.equal(await card.count(), 1);
  const actions = await page.locator('#actions').boundingBox();
  const collapsed = await card.boundingBox();
  assert.ok(collapsed.y >= actions.y + actions.height - 1, 'description after actions');
  assert.equal(await expand.getAttribute('aria-expanded'), 'false');
  await expand.click();
  assert.equal(await expand.getAttribute('aria-expanded'), 'true');
  assert.ok((await card.boundingBox()).height > collapsed.height);
  const text = await copy.textContent();
  for (const token of [plain, '1:03', 'Последняя строка описания']) assert.ok(text.includes(token), token);
  assert.equal(await copy.getByText('1:03', {exact:true}).getAttribute('href'), '/watch?v=' + video + '&t=63s');
  assert.equal(await copy.locator('[data-fixture], script').count(), 0);
  assert.equal(await copy.locator('a[href="https://example.org/foo"]').count(), 1);
  assert.ok(await copy.locator('a[href]').evaluateAll(links => links.every(a =>
    !/^(?:javascript|data):/i.test(a.protocol) &&
    (a.target !== '_blank' || a.relList.contains('noopener') || a.relList.contains('noreferrer')))));
  await expand.click();
  assert.equal(await expand.getAttribute('aria-expanded'), 'false');
  assert.ok(Math.abs((await card.boundingBox()).height - collapsed.height) < 2);
  assert.equal(await page.evaluate(() => panelClicks), 0);
  await card.locator('button.tube2015-panel').click();
  assert.ok(await page.evaluate(() => panelClicks === 1 && tab.getAttribute('aria-selected') === 'true'));
  console.log('PASS side panel, disclosure, plain text, safe URLs and original tab');

  await page.evaluate(id => {
    document.dispatchEvent(new Event('yt-page-data-updated'));
    document.dispatchEvent(new Event('yt-navigate-finish'));
    history.pushState(null, '', '/watch?v=' + id);
    document.querySelector('ytd-watch-flexy').setAttribute('video-id', id);
    document.dispatchEvent(new Event('yt-navigate-finish'));
  }, next);
  await card.filter({hasText:'Первый ролик'}).waitFor({state:'detached'});
  assert.equal(await card.locator('a[href="https://example.org/foo"]').count(), 0);
  await page.evaluate(id => {
    window.ytInitialPlayerResponse = {videoDetails: {videoId: id, shortDescription:'Второй ролик'}};
    document.querySelector('#initial').textContent =
      'var ytInitialPlayerResponse = ' + JSON.stringify(window.ytInitialPlayerResponse) + ';';
    document.dispatchEvent(new Event('yt-page-data-updated'));
  }, next);
  await copy.filter({hasText:'Второй ролик'}).waitFor();
  assert.equal(await card.count(), 1);
  assert.ok(!(await card.textContent()).includes('Первый ролик'));
  console.log('PASS SPA replacement with updated in-page JSON');

  // On some YouTube navigations the original script is never refreshed.
  // Serve a synthetic, same-origin watch response. It must not execute.
  const third = 'xVW9rd1Z_3A';
  const requests = [];
  await page.context().addCookies([{name:'fixture', value:'only', url}]);
  await page.route('https://www.youtube.com/watch?v=' + third, async route => {
    const req = route.request();
    requests.push([req.method(), req.resourceType(), await req.headerValue('cookie'), await req.headerValue('referer')]);
    const payload = {videoDetails:{videoId:third,shortDescription:'Третий ролик'}};
    return route.fulfill({status:200,contentType:'text/html; charset=utf-8',
      body:'<script>var ytInitialPlayerResponse = '+JSON.stringify(payload)+';window.unexpectedCode=true;</script>'});
  });
  await page.evaluate(id => {
    history.pushState(null, '', '/watch?v=' + id);
    document.querySelector('ytd-watch-flexy').setAttribute('video-id', id);
    for (const event of ['yt-navigate-finish','yt-page-data-updated','yt-page-data-updated'])
      document.dispatchEvent(new Event(event));
  }, third);
  await copy.filter({hasText:'Третий ролик'}).waitFor();
  assert.deepEqual(requests, [['GET','fetch',null,null]]);
  assert.equal(await page.evaluate(() => window.unexpectedCode), undefined);
  assert.equal(await card.count(), 1);
  console.log('PASS one anonymous watch fetch, no script execution');
  await page.evaluate(() => { native.hidden = false; });
  await card.waitFor({state:'detached'});
  await page.locator('#expand').click();
  assert.equal(await page.evaluate(() => nativeClicks), 1);
  await page.evaluate(() => { native.hidden = true; document.dispatchEvent(new Event('yt-page-data-updated')); });
  await card.waitFor();
  await page.locator('#tube2015-switch button').first().click();
  await card.waitFor({state:'detached'});
  assert.ok(await page.evaluate(() =>
    !document.documentElement.hasAttribute('data-yt15') && native.hidden &&
    native === document.querySelector('#bottom-row') && video === document.querySelector('video') &&
    player === document.querySelector('#movie_player') && tab.isConnected && panelClicks === 1));
  console.log('PASS stale data, second video, native priority, theme off and retained player');
}

(async () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'tube2015-description-'));
  let context;
  try {
    context = await chromium.launchPersistentContext(profile, {
      channel:'chromium', executablePath:process.env.CHROMIUM_PATH, headless:true,
      offline:true, chromiumSandbox:true, viewport:{width:1440,height:1050},
      timeout:15000, ignoreDefaultArgs:['--disable-extensions'],
      args:['--disable-extensions-except=' + extension, '--load-extension=' + extension,
        '--host-resolver-rules=MAP * ~NOTFOUND']
    });
    await context.route('**/*', route => {
      const req = route.request();
      if (req.isNavigationRequest() && [url, url + '&rail=1'].includes(req.url())) {
        return route.fulfill({status:200, body:fixture(req.url() !== url), contentType:'text/html; charset=utf-8'});
      }
      return route.abort();
    });
    const page = await context.newPage();
    const errors = [];
    page.on('pageerror', err => errors.push(err.message));
    console.log(process.platform, process.arch, await page.evaluate(() => navigator.userAgent), manifest.version);
    await check(page);
    assert.deepEqual(errors, []);
  } finally {
    await context?.close();
    fs.rmSync(profile, {recursive:true, force:true, maxRetries:3});
  }
})().catch(err => {console.error(err); process.exitCode = 1;});

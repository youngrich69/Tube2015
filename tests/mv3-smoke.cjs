// node mv3-smoke.cjs /path/to/extension /path/to/tests/sample.html
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const assert = require('node:assert/strict');
const { chromium } = require(process.env.PLAYWRIGHT_PATH || 'playwright');
const ext = fs.realpathSync(process.argv[2]);
const body = fs.readFileSync(process.argv[3], 'utf8');
const dir = fs.mkdtempSync(path.join(os.tmpdir(),'tube2015-test-'));
const manifest = JSON.parse(fs.readFileSync(path.join(ext,'manifest.json'),'utf8'));
assert.equal(manifest.manifest_version,3);
(async () => {
  const context = await chromium.launchPersistentContext(dir, {
    executablePath:process.env.CHROMIUM_PATH, channel:'chromium',
    chromiumSandbox:true, headless:true, offline:true, timeout:15000,
    args:['--disable-extensions-except='+ext,'--load-extension='+ext]
  });
  try {
    await context.route('**/*', route => route.request().isNavigationRequest()
      ? route.fulfill({ status: 200, body, contentType:'text/html' })
      : route.abort());
    const tab = await context.newPage();
    for (const url of ['https://example.com/', 'https://music.youtube.com/', 'https://studio.youtube.com/', 'https://www.youtube.com/embed/abc', 'https://www.youtube.com/watch?v=test']) {
      await tab.goto(url);
      const allowed = url.startsWith('https://www.youtube.com/watch');
      if (allowed) await tab.waitForSelector('html[data-yt15="on"]',{timeout:3000});
      const state = await tab.evaluate(() => ({
        enabled: document.documentElement.getAttribute('data-yt15'),
        color:getComputedStyle(document.querySelector('h3 a')).color,
        browser:navigator.userAgent
      }));
      assert.equal(state.enabled,allowed?'on':null);
      console.log('PASS',url,state);
    }
  } finally { await context.close(); }
})().catch(e=>{ console.error(e);process.exitCode=1 })
  .finally(()=>fs.rmSync(dir,{recursive:true,force:true}));

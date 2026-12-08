#!/usr/bin/env node
// Renders docs/record.html in Chromium at iPhone width for a few locales and
// checks the text, the two buttons and the Android note. Local proof only:
// Playwright is not part of CI.
//
//   node Pillie/scripts/record-page/check-page.js [screenshot-dir]
const fs = require('fs');
const http = require('http');
const path = require('path');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '../../..');
const PAGE = path.join(ROOT, 'docs/record.html');
const CATALOG = path.join(ROOT, 'Pillie/Pillie/Localizable.xcstrings');
const OUT = process.argv[2];
const IPHONE_UA = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';
const ANDROID_UA = 'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36';

const strings = JSON.parse(fs.readFileSync(CATALOG, 'utf8')).strings;
const web = (field, locale) => strings[`reminder_sound.recorder.web.${field}`].localizations[locale].stringUnit.value;

// Pages copies a file with no front matter as is; strip any anyway, as Jekyll would.
const body = fs.readFileSync(PAGE, 'utf8').replace(/^---\n[\s\S]*?\n---\n/, '');
const server = http.createServer((req, res) => {
  res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
  res.end(body);
});

const CASES = [
  { locale: 'en', languages: 'en-US', ua: IPHONE_UA, dir: 'ltr', android: false, tapOpen: true },
  { locale: 'de', languages: 'de-DE', ua: IPHONE_UA, dir: 'ltr', android: false },
  { locale: 'ar', languages: 'ar-SA', ua: IPHONE_UA, dir: 'rtl', android: false },
  { locale: 'ja', languages: 'ja-JP', ua: IPHONE_UA, dir: 'ltr', android: false },
  { locale: 'zh-Hant', languages: 'zh-TW', ua: IPHONE_UA, dir: 'ltr', android: false, noShot: true },
  { locale: 'pt-PT', languages: 'pt-PT', ua: IPHONE_UA, dir: 'ltr', android: false, noShot: true },
  { locale: 'fr', languages: 'fr-CA', ua: ANDROID_UA, dir: 'ltr', android: true, noShot: true },
  { locale: 'en', languages: 'xx-XX', ua: IPHONE_UA, dir: 'ltr', android: false, noShot: true },
];

function check(ok, what) {
  if (!ok) throw new Error(what);
}

(async () => {
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}/record`;
  const browser = await chromium.launch();
  let failed = 0;
  for (const c of CASES) {
    const context = await browser.newContext({
      locale: c.languages,
      userAgent: c.ua,
      viewport: { width: 393, height: 852 },
      deviceScaleFactor: 3,
      isMobile: true,
      hasTouch: true,
    });
    const page = await context.newPage();
    const requests = [];
    page.on('request', (r) => requests.push(r.url()));
    try {
      await page.goto(url);
      const got = await page.evaluate(() => ({
        lang: document.documentElement.lang,
        dir: document.documentElement.dir,
        title: document.querySelector('h1').textContent,
        subtitle: document.querySelector('.lead').textContent,
        get: document.getElementById('get').textContent,
        getHref: document.getElementById('get').getAttribute('href'),
        open: document.getElementById('open').textContent,
        openHref: document.getElementById('open').getAttribute('href'),
        hint: document.querySelector('.hint').textContent,
        android: !document.getElementById('android').hidden,
        androidText: document.getElementById('android').textContent,
        banner: document.querySelector('meta[name="apple-itunes-app"]').content,
        ogTitle: document.querySelector('meta[property="og:title"]').content,
      }));
      check(got.lang === c.locale, `${c.languages}: lang ${got.lang}, want ${c.locale}`);
      check(got.dir === c.dir, `${c.languages}: dir ${got.dir}`);
      for (const [field, key] of [['title', 'title'], ['subtitle', 'subtitle'], ['get', 'get'], ['open', 'open'], ['hint', 'open_hint'], ['androidText', 'android']]) {
        check(got[field] === web(key, c.locale), `${c.languages}: ${field} is "${got[field]}"`);
      }
      check(got.getHref === 'https://apps.apple.com/app/id6759352439', `${c.languages}: Get href ${got.getHref}`);
      check(got.openHref === 'pillie://record', `${c.languages}: Open href ${got.openHref}`);
      check(got.android === c.android, `${c.languages}: Android note shown=${got.android}`);
      check(got.banner === 'app-id=6759352439, app-argument=pillie://record', `banner ${got.banner}`);
      check(got.ogTitle === web('title', 'en'), `og:title ${got.ogTitle}`);
      check(requests.every((r) => r.startsWith(url)), `${c.languages}: external request ${requests.join(' ')}`);
      if (c.tapOpen) {
        check(await page.isHidden('#nothing'), 'nothing-happened hint shows before a tap');
        await page.click('#open');
        await page.waitForSelector('#nothing', { state: 'visible', timeout: 4000 });
        check((await page.textContent('#nothing')) === web('nothing_happened', 'en'), 'nothing-happened text');
        await page.evaluate(() => { document.getElementById('nothing').hidden = true; });
      }
      if (OUT && !c.noShot) {
        await page.screenshot({ path: path.join(OUT, `invite-page-${c.locale}.png`), fullPage: true });
      }
      console.log(`ok: ${c.languages} -> ${got.lang} ${got.dir}${c.android ? ' (Android note)' : ''}`);
    } catch (error) {
      failed += 1;
      console.log(`FAIL: ${error.message}`);
    }
    await context.close();
  }
  await browser.close();
  server.close();
  process.exit(failed ? 1 : 0);
})();

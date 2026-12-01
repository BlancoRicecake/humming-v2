// The Windows download page reads the same file as the program's updater
// (ops-002) and holds it to the same rules.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const context = { window: {}, URL };
vm.runInNewContext(fs.readFileSync(path.join(__dirname, '../assets/download-common.js'), 'utf8'), context);
const D = context.window.HumDownload;

const HASH = 'a3f1c2d4'.repeat(8);
const good = {
  schema: 1, version: '1.1.0', build: 50,
  url: 'https://download.hum-track.com/windows/HumTrack-1.1.0-50-setup.exe',
  sha256: HASH.toUpperCase(), size: 88 * 1024 * 1024,
  notes_ko: '첫 Windows 버전이에요.', notes_en: 'The first Windows version.',
};

test('a well-formed feed is taken as it is (hash lower-cased)', () => {
  const f = D.parseFeed(good);
  assert.equal(f.version, '1.1.0');
  assert.equal(f.build, 50);
  assert.equal(f.url, good.url);
  assert.equal(f.sha256, HASH.toLowerCase());
  assert.equal(f.size, good.size);
  assert.equal(f.notes.ko, '첫 Windows 버전이에요.');
  assert.equal(f.notes.en, 'The first Windows version.');
});

test('the feed the packaging tool writes (no notes, no min_build) is enough', () => {
  const { notes_ko, notes_en, ...bare } = good;
  const f = D.parseFeed(bare);
  assert.equal(f.notes.ko, null);
  assert.equal(f.notes.en, null);
});

test('anything that is not as it must be gives no download at all', () => {
  for (const [name, feed] of Object.entries({
    'not an object': 'x', 'null': null, 'a list': [good],
    'another schema': { ...good, schema: 2 },
    'version with a suffix': { ...good, version: '1.1.0-beta' },
    'build as text': { ...good, build: '50' },
    'build zero': { ...good, build: 0 },
    'min_build above build': { ...good, min_build: 51 },
    'short hash': { ...good, sha256: HASH.slice(1) },
    'hash with other characters': { ...good, sha256: 'z' + HASH.slice(1) },
    'no size': { ...good, size: undefined },
    'size with a fraction': { ...good, size: 1.5 },
    'size beyond the limit': { ...good, size: 600 * 1024 * 1024 + 1 },
  })) assert.equal(D.parseFeed(feed), null, name);
});

test('the installer comes only from hum-track.com over https, and is an .exe', () => {
  for (const url of [
    good.url, 'https://hum-track.com/download/windows/HumTrack-setup.EXE',
    'https://download.hum-track.com/windows/HumTrack%201.1.0-setup.exe',
  ]) assert.equal(D.safeInstallerUrl(url), url, url);
  for (const url of [
    null, 42, {}, '',
    'http://download.hum-track.com/windows/a.exe',
    'https://evil.example/windows/a.exe',
    'https://hum-track.com.evil.io/a.exe',
    'https://evilhum-track.com/a.exe',
    'https://user@download.hum-track.com/a.exe',
    'https://user:pw@download.hum-track.com/a.exe',
    'https://download.hum-track.com:443/a.exe',
    'https://download.hum-track.com:8443/a.exe',
    'https://download.hum-track.com/a.zip',
    'https://download.hum-track.com/a.msi',
    'https://download.hum-track.com/a.exe\n',
    'https://download.hum-track.com\\@evil.example/a.exe',
    'javascript:alert(1)//.exe', 'data:text/html,a.exe',
    'https://download.hum-track.com/' + 'a'.repeat(300) + '.exe',
  ]) assert.equal(D.safeInstallerUrl(url), null, String(url));
});

test('notes: blank or too long means none; the other language stands in', () => {
  const f = D.parseFeed({ ...good, notes_ko: '   ', notes_en: 'x'.repeat(301) });
  assert.equal(f.notes.ko, null);
  assert.equal(f.notes.en, null);
  const html = D.markup({ state: 'ready', feed: D.parseFeed({ ...good, notes_ko: undefined }), lang: 'ko', windowsPc: true });
  assert.ok(html.includes('The first Windows version.'));
});

test('sizes read the way a file manager shows them', () => {
  assert.equal(D.fmtSize(88 * 1024 * 1024), '88 MB');
  assert.equal(D.fmtSize(9.44 * 1024 * 1024), '9.4 MB');
  assert.equal(D.fmtSize(1.25 * 1024 * 1024 * 1024), '1.3 GB');
});

test('the hash is shown whole, in groups of eight', () => {
  const shown = D.groupHash(HASH.toLowerCase());
  assert.equal(shown.split(' ').length, 8);
  assert.equal(shown.replace(/ /g, ''), HASH.toLowerCase());
});

test('ready: one download link to the feed address, version, size, system, hash', () => {
  for (const lang of ['ko', 'en']) {
    const html = D.markup({ state: 'ready', feed: D.parseFeed(good), lang, windowsPc: true });
    assert.equal(html.match(/<a class="get"/g).length, 1);
    assert.ok(html.includes(`href="${good.url}"`));
    assert.ok(html.includes(lang === 'ko' ? '버전 1.1.0 (50) · 88 MB · Windows 10 · 11 (64비트)' : 'Version 1.1.0 (50) · 88 MB · Windows 10 · 11 (64-bit)'));
    assert.ok(html.includes(`data-copy="${HASH.toLowerCase()}"`));
    assert.ok(!html.includes(D.T[lang].notPc), 'a Windows PC is not told to use one');
  }
});

test('a phone is told to open the page on a PC; an unknown browser is not', () => {
  const feed = D.parseFeed(good);
  assert.ok(D.markup({ state: 'ready', feed, lang: 'ko', windowsPc: false }).includes('Windows PC에서 이 쪽을 열어 내려받아 주세요.'));
  assert.ok(!D.markup({ state: 'ready', feed, lang: 'ko', windowsPc: null }).includes('Windows PC에서'));
  assert.equal(D.isWindowsPc('Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36'), true);
  assert.equal(D.isWindowsPc('Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148'), false);
  assert.equal(D.isWindowsPc('Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 Chrome/131.0 Mobile Safari/537.36'), false);
  assert.equal(D.isWindowsPc('Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Safari/605.1.15'), false);
  assert.equal(D.isWindowsPc(''), null);
  assert.equal(D.isWindowsPc(undefined), null);
});

test('what changed is text, never markup', () => {
  const html = D.markup({
    state: 'ready', lang: 'en', windowsPc: true,
    feed: D.parseFeed({ ...good, notes_en: '<img src=x onerror=alert(1)> "quoted" & more' }),
  });
  assert.ok(!html.includes('<img'));
  assert.ok(html.includes('&lt;img src=x onerror=alert(1)&gt; &quot;quoted&quot; &amp; more'));
});

test('before the first installer: no download link, a way to the phone apps', () => {
  for (const lang of ['ko', 'en']) {
    const html = D.markup({ state: 'soon', feed: null, lang, windowsPc: true });
    assert.ok(!html.includes('class="get"'));
    assert.ok(html.includes(D.T[lang].soon));
    assert.ok(html.includes('href="/#download"'));
  }
});

test('a feed that could not be read or trusted: no link, said aloud, a retry', () => {
  for (const state of ['error', 'ready']) {
    const html = D.markup({ state, feed: null, lang: 'ko', windowsPc: true });
    assert.ok(!html.includes('class="get"'));
    assert.ok(html.includes('role="alert"'));
    assert.ok(html.includes('data-act="retry"'));
  }
});

test('the page loads the shared script and reads the address the program reads', () => {
  const page = fs.readFileSync(path.join(__dirname, '../download/index.html'), 'utf8');
  assert.ok(page.includes('<script src="/assets/download-common.js"></script>'));
  assert.equal(D.FEED, '/download/windows/latest.json');
  const dart = fs.readFileSync(path.join(__dirname, '../../mobile/lib/services/app_update.dart'), 'utf8');
  assert.ok(dart.includes("'https://hum-track.com/download/windows/latest.json'"));
  assert.ok(dart.includes('https://hum-track.com/download'));
});

test('the feed and its signature are never served from a long cache', () => {
  const vercel = JSON.parse(fs.readFileSync(path.join(__dirname, '../vercel.json'), 'utf8'));
  // a new feed with an old signature (or the other way round) is refused by the program
  for (const source of ['/download/windows/latest.json', '/download/windows/latest.json.sig']) {
    const rule = vercel.headers.find((h) => h.source === source);
    assert.ok(rule, 'a header rule for ' + source);
    const cache = rule.headers.find((h) => h.key === 'Cache-Control').value;
    assert.ok(/no-cache/.test(cache) && /must-revalidate/.test(cache), source);
  }
});

test('a published feed always has its signature beside it', () => {
  const dir = path.join(__dirname, '../download/windows');
  const feed = fs.existsSync(path.join(dir, 'latest.json'));
  const sig = fs.existsSync(path.join(dir, 'latest.json.sig'));
  assert.equal(sig, feed, 'latest.json and latest.json.sig are published together or not at all');
});

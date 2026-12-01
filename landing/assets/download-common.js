// The Windows download page (/download) and its tests share this.
//
// The page shows what /download/windows/latest.json says: the same file the
// program reads to learn of a new version (docs/specs/ops/ops-002-update-notice.md),
// held to the same rules as the program holds it to (mobile/lib/services/app_update.dart),
// so the page can never offer a file the program itself would refuse.
(() => {
  const MAX_INSTALLER_BYTES = 600 * 1024 * 1024;
  const MAX_NOTES = 300;

  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => (
    { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  // https, no user, no port, hum-track.com or one of its subdomains, an .exe
  function safeInstallerUrl(raw) {
    if (typeof raw !== 'string' || raw.length > 300 || /[\s\\]/.test(raw)) return null;
    let url;
    try { url = new URL(raw); } catch (_) { return null; }
    if (url.protocol !== 'https:' || url.username || url.password || url.port) return null;
    // "https://host:443/" parses with an empty port: the text itself must not name one
    if (/^https:\/\/[^/]*:/i.test(raw)) return null;
    const host = url.hostname.toLowerCase();
    if (!(host === 'hum-track.com' || host.endsWith('.hum-track.com'))) return null;
    if (!url.pathname.toLowerCase().endsWith('.exe')) return null;
    return url.href;
  }

  const wholeNumber = (v) => typeof v === 'number' && Number.isInteger(v);

  // The feed as the page uses it, or null when anything is not as it must be.
  function parseFeed(json) {
    if (!json || typeof json !== 'object' || Array.isArray(json) || json.schema !== 1) return null;
    const { version, build, min_build: minBuild, sha256, size } = json;
    if (typeof version !== 'string' || !/^\d{1,4}\.\d{1,4}\.\d{1,4}$/.test(version)) return null;
    if (!wholeNumber(build) || build < 1) return null;
    if (minBuild != null && (!wholeNumber(minBuild) || minBuild < 1 || minBuild > build)) return null;
    const url = safeInstallerUrl(json.url);
    if (!url) return null;
    if (typeof sha256 !== 'string' || !/^[0-9a-fA-F]{64}$/.test(sha256)) return null;
    if (!wholeNumber(size) || size < 1 || size > MAX_INSTALLER_BYTES) return null;
    const notes = (key) => {
      const v = json[key];
      if (typeof v !== 'string') return null;
      const t = v.trim();
      return !t || t.length > MAX_NOTES ? null : t;
    };
    return {
      version, build, url, size,
      sha256: sha256.toLowerCase(),
      notes: { ko: notes('notes_ko'), en: notes('notes_en') },
    };
  }

  // "84 MB" / "1.2 GB": what a person compares with the file they got
  function fmtSize(bytes) {
    const mb = bytes / (1024 * 1024);
    if (mb >= 1024) return `${(mb / 1024).toFixed(1)} GB`;
    return mb >= 10 ? `${Math.round(mb)} MB` : `${mb.toFixed(1)} MB`;
  }

  // 64 hex characters in groups of 8: easier to compare by eye
  const groupHash = (hash) => hash.replace(/(.{8})(?=.)/g, '$1 ');

  // null: unknown. Phones and tablets cannot run the installer.
  function isWindowsPc(userAgent) {
    if (typeof userAgent !== 'string' || !userAgent) return null;
    if (/Android|iPhone|iPad|iPod|Windows Phone/i.test(userAgent)) return false;
    return /Windows NT/i.test(userAgent);
  }

  const T = {
    ko: {
      doc: 'Windows용 HumTrack 내려받기', title: 'Windows용 HumTrack',
      get: '내려받기', version: '버전', system: 'Windows 10 · 11 (64비트)',
      notPc: 'Windows PC에서 이 쪽을 열어 내려받아 주세요.',
      notes: '바뀐 점', hash: 'SHA-256', copy: '복사', copied: '복사했어요',
      loading: '불러오는 중이에요.',
      soon: 'Windows용 프로그램을 준비하고 있어요.', soonLink: '폰 앱 보기',
      error: '내려받기 정보를 불러오지 못했어요.', retry: '다시 시도',
    },
    en: {
      doc: 'Download HumTrack for Windows', title: 'HumTrack for Windows',
      get: 'Download', version: 'Version', system: 'Windows 10 · 11 (64-bit)',
      notPc: 'Open this page on a Windows PC to download.',
      notes: "What's new", hash: 'SHA-256', copy: 'Copy', copied: 'Copied',
      loading: 'Loading.',
      soon: 'The Windows program is on its way.', soonLink: 'See the phone apps',
      error: "Couldn't load the download details.", retry: 'Try again',
    },
  };

  // state: 'loading' | 'ready' (with feed) | 'soon' (no file published yet) | 'error'
  function markup({ state, feed, lang, windowsPc }) {
    const t = T[lang] || T.ko;
    if (state === 'loading') return `<p class="quiet">${t.loading}</p>`;
    if (state === 'soon') {
      return `<p class="quiet">${t.soon}</p><p><a class="plain" href="/#download">${t.soonLink}</a></p>`;
    }
    if (state !== 'ready' || !feed) {
      return `<p class="quiet" role="alert">${t.error}</p><p><button type="button" class="plain" data-act="retry">${t.retry}</button></p>`;
    }
    const notes = feed.notes[lang] || feed.notes[lang === 'ko' ? 'en' : 'ko'];
    return [
      `<a class="get" href="${esc(feed.url)}" rel="noopener">${t.get}</a>`,
      `<p class="meta">${t.version} ${esc(feed.version)} (${feed.build}) · ${fmtSize(feed.size)} · ${t.system}</p>`,
      windowsPc === false ? `<p class="quiet">${t.notPc}</p>` : '',
      notes ? `<section><h2>${t.notes}</h2><p class="notes">${esc(notes)}</p></section>` : '',
      `<section><h2>${t.hash}</h2><div class="hash"><code>${groupHash(feed.sha256)}</code>`
        + `<button type="button" class="plain" data-act="copy" data-copy="${feed.sha256}">${t.copy}</button></div></section>`,
    ].join('');
  }

  window.HumDownload = { esc, safeInstallerUrl, parseFeed, fmtSize, groupHash, isWindowsPc, T, markup,
    FEED: '/download/windows/latest.json' };
})();

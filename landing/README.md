# HumTrack homepage — October 2026

Static bilingual Korean/English site for https://hum-track.com.

- Entry: index.html (semantic HTML, bilingual data-ko/data-en text), home.css, home.js.
- Language selection: KO/EN buttons, persistent preference and shareable ?lang=ko|en URLs.
- Structure: introduction → creative flow → Studio preview → Free/Pro → FAQ → downloads/contact.
- Existing mobile demonstration assets are retained but are no longer loaded by the homepage.
- Desktop image: assets/studio-editor-20261030.webp, from the current UI-005 Windows QA capture.
- Updates cover arrangement/edit views, playback and section/loop controls, collapsible inspector, note/track controls and in-key filter. These describe the development version, not the public mobile release.
- Platform status distinguishes store apps, locally validated Windows development preview and unverified macOS work. No desktop binary is published by this update.
- Legal pages and store download links are preserved.

Preview: python -m http.server 5501 --bind 127.0.0.1 --directory landing
Deployment: .github/workflows/deploy-landing.yml deploys landing changes on main to the existing Vercel project. Keep the existing domain and hosting; no migration is required.

When publishing a desktop build in future, verify its public download URL and distribution readiness before adding an install button. Update platform status and FAQ together.

## Windows download page (2026-12-02, not published yet)

- `/download` (download/index.html + assets/download-common.js) shows what `/download/windows/latest.json` says: the download button, version, size, required Windows, what changed and the SHA-256. It is the same file the program's updater reads (docs/specs/ops/ops-002-update-notice.md) and the page holds it to the same rules: https, hum-track.com or a subdomain, an .exe, a 64-character hash, at most 600 MB. A file that fails any of them gives no download link.
- **There is no `latest.json` yet.** Until there is, the page says only that the Windows program is on its way, has no button, and carries `noindex`. So this folder can reach main (which deploys it) before the first installer exists.
- On the day the first installer is published, in one change:
  1. upload the installer to `https://download.hum-track.com/windows/` and open that address once in a browser;
  2. copy the `latest.json` that `infra/scripts/package_windows.py` wrote next to the installer to `landing/download/windows/latest.json`, and add `notes_ko` / `notes_en` (what changed, at most 300 characters each) by hand;
  3. **sign it**, after the last edit: from `mobile/`, `dart run tool/update_feed.dart sign <key file> ../landing/download/windows/latest.json`. It writes `latest.json.sig` beside the feed and says "checked: the program accepts it." Commit both files together. The key file is not in this repository (see docs/specs/ops/ops-002-update-notice.md, "서명");
  4. remove the `noindex` line from download/index.html and add `https://hum-track.com/download` to sitemap.xml;
  5. add the download link to the homepage's platform status / download section, and update its FAQ (see the paragraph above about publishing a desktop build).
- For every later version only steps 1 to 3 are needed. The program tells its users within six hours, or at their next start.
- Never edit `url`, `sha256` or `size` by hand: they must describe the file that is actually at the address, or the program refuses the update as damaged.
- **A feed without a good signature is ignored by the program**: no notice, no update, nobody locked out. Any edit after signing (a typo in the notes, a reformat) needs signing again. The download page itself does not check the signature.
- Tests: `node --test landing/tests/` (download-feed.test.cjs). Preview with a sample feed: copy landing/ somewhere under artifacts/, add download/windows/latest.json there, and serve that copy.

## Contacts and verification (2026-10-30)

- Contact: mailto:humtrack@gmail.com on both languages and existing policy pages.
- X: https://x.com/Humtrack in the homepage header on both languages, with an X icon and outlined button; also linked from the vision page.
- Ko-fi: https://ko-fi.com/humtrack in the homepage header as a lime-tinted coffee button, English only. On narrow screens the social buttons form a second header row. Its profile, amount entry and Tip button loaded in a browser. No payment was submitted; settlement is unverified.
- Store URLs loaded. Public store descriptions still show heobusy@gmail.com; changing store listings is separate from the homepage update. A mailto link does not verify mailbox delivery.
- Prices and trial availability are confirmed in the app purchase screen instead of hardcoded. Free saves four songs; Pro adds unlimited saves and WAV/MIDI/stem exports.
- FAQ uses native details/summary for keyboard access. Reduced motion and visible focus styles are supported.

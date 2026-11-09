# Rehearsal — HumTrack trial (2026-11-04)

Gold: StageShow `dark-hero`, inspected at `evidence/gold-wide.png`. Retained the dark stepped surfaces, 760 × 440 stage and cropped window composition. Replaced deployment data with HumTrack humming, melody, accompaniment and song saving. Narrow composition is 358 × 358 with a short source waveform.

Beats: convert → melody → accompaniment → saved → visible new-song reset. Cursor returns to its opening position. The demonstration does not analyze audio or save product files.

Captured: desktop 1280px host, phone 390px host, direct scene 960px/390px, all authored state marks, reduced-motion phone, Skullet loading and phone states.

## Results

- TypeScript and Vite production build: passed after final edits.
- Chrome interaction checks: passed. Loading aria-busy, loading appearance after 600ms, success, failure, retry, animation choice, no phone horizontal overflow, compact layout and reduced-motion completed poster. No uncaught page errors.
- Wide and phone StageShow automated reports both end `rehearsal passed` for their never-intentional layout findings.
- **The overall film results remain inconclusive, exit 1**, because sampling gaps exceeded the tool's approximately 21ms coverage threshold (wide largest gap 48.3ms; phone 35.9ms). The missing intervals were not judged. This is not an all-frame motion or runtime-performance pass.

## Visual review

StageShow's required fresh-eye review was performed separately, read-only. Addressed: retained the humming waveform on compact views; reduced save-button emphasis until accompaniment is selected; sequenced outgoing/incoming save text and icons; delayed incoming melody until the empty message fades; corrected title and primary-button text contrast.

The reviewer suggested a larger demo in the desktop host. Current experiment intentionally displays the 760px scene at 1:1, with a 24px top/left inset and the window cropped past the right/bottom edges. A future landing integration should decide its final hero width and recheck that composition in context.

A later reviewer said the reduced phone lacked a waveform; direct inspection of the final `reduced-phone.png` shows the `내 허밍` waveform present. No change was needed for that observation.

## Not checked

- Every 40–80ms transition frame, all-frame glyph rendering, and continuous human playback review; the recordings have coverage gaps.
- Physical phones, touch input, Safari, Firefox, screen-reader traversal or OS audio behavior.
- Real conversion accuracy, latency, recording, persistence, export or Flutter integration. These are outside this illustrative web trial.
- UI Craft CLI/MCP. Only the official website and source documentation were reviewed; no installation or account change was made.

Evidence stays under `evidence/`. Start/stop the local demo with `npm run dev` and Ctrl+C; the currently running URL is http://127.0.0.1:5188/.

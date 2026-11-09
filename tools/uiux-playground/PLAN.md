# HumTrack: Skullet + Stageshow trial

This is an isolated, local-only experiment. Product source, hosting and Flutter dependencies stay in their current state.

- Medium: animated desktop feature demo, 760 × 440; a separate 358 × 440 composition for narrow screens.
- Story: a recorded humming phrase becomes melody notes, a backing is selected, the song is saved. This is authored demonstration data, not a recording or analysis service.
- Focal object: the melody lane. Payoff: the preserved melody plus bass/drums and a saved state.
- Gold: copy the `dark-hero` composition, surface steps, stage and window structure; borrow loading geometry from `loading`.
- Tokens: current `mobile/lib/looptap/theme/tokens.dart`: #0E0E0E background, #161616 surface, #1E1E1E raised, #A3E635 accent, #FAFAFA / #A1A1AA text, #2A2A2A borders.
- Motion: four cause-and-effect beats, a two-second result hold, and a visible new-song action to explain the loop reset. Reduced motion shows the completed song.
- Skullet: a separate hands-on song-list loading example using the actual package, with load / error / retry states. No real song data or network requests.
- UI Craft: review `educlopez/ui-craft` (skills.smoothui.dev); inspect its role and fit, without changing global agent configuration or installing its CLI/MCP during this trial.
- Verification: typecheck, build, StageShow gold/still/loop/state/phone/reduced captures and browser interactions. Record unverified conditions honestly.

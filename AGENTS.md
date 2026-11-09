# Workspace location

- Keep all HumTrack and HumTrack Studio project work inside `C:/src/humming-v2`: source copies, worktrees, builds, runnable packages, temporary files, and analysis output.
- The current, possibly uncommitted files under this root are authoritative. Never copy an older staged `app/lib` or archived source tree over them.
- Build the current Flutter app directly from `mobile/`; reuse `mobile/build/` instead of creating a new staging project for every version.
- Keep runnable releases in `artifacts/releases/`, historical build snapshots in `artifacts/build-history/`, and any additional Git worktrees in `.worktrees/` under this root.

# HumTrack UI/UX workflow

- For HumTrack UI/UX design, implementation, review, motion, copy, accessibility or responsive work, read `.agents/skills/ui-craft/SKILL.md`, `.ui-craft/brief.md` and `.ui-craft/tokens.md` first. UI Craft is installed locally for this project at the user's request (2026-11-04).
- Read only the UI Craft reference files relevant to the current task. Use the user's existing direction and the current source before skill defaults; preserve the distinctions between `landing/`, SoundLab (`frontend/` + `backend/`) and the Flutter product (`mobile/`).
- Use UI Craft directly for web design and review. Its web-specific recipes and CSS checks do not validate native Flutter UI: use native platform conventions, Flutter semantics, keyboard/touch behavior and actual-device/audio checks for the product app.
- Preserve the current product tokens unless the user requests a visual change. New visual directions and automated scores are proposals/evidence, not proof of usability or permission to redesign or deploy.
- Use StageShow (`tools/uiux-playground/skills/stageshow/SKILL.md`) for authored product-demo illustrations and motion. That third-party kit is git-ignored and exists only in the root checkout `C:/src/humming-v2`, not in other worktrees. Skullet is the web loading-state library; neither is a native Flutter dependency.
- UI Craft's skill is installed; its optional CLI, hooks and MCP quality gates are not configured. Do not claim those tools ran or that slash commands are registered without verifying them.

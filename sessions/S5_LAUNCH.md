# Session S5 · LAUNCH: iPad build, front end, polish, stress, release candidates
Covers original **M7**, plus everything needed to put the game on Netlify and in Xcode for iPad.
**Turn cap: 55** · Requires: S4 done · Gates required: **G0–G9** (G9 iPad build is new and is introduced by S5.1)
**Before starting, John puts his 10-character Apple Team ID in `.apple-team-id`** (repo root, gitignored) or exports `NEON_APPLE_TEAM_ID`.

## Paste into Claude Code (fresh session, auto mode on)
```
/goal Complete Session S5 of NEON INTERCEPT by following sessions/S5_LAUNCH.md together with CLAUDE.md, STATE.md and MILESTONES.json. The goal is met only when the latest turn contains the raw tool output of these commands, run in this order after the final commit: (1) `bash tools/verify.sh --session S5`, whose last line starts with `NEON_VERIFY PASS session=S5`; (2) `python3 tools/milestones.py all`, which prints `ALL 30/30 done`; (3) `git status --porcelain`, which prints nothing; and the turn's final line is `<PROMISE_COMPLETE>`. A summary or claim without that raw output does not count. Constraints throughout: no production deploy and no App Store/TestFlight upload (those are John's), no git push, no hand-edited .tscn files, no image/audio/font/model files or addons added outside generated/. If a turn prints `NEON_BLOCKED:` the goal is impossible. Alternatively the goal ends when the Turn Report shows Turn 55/55.
```

## Before you start
Confirm S4 is done. Read DESIGN §1, §13, §14, §16 and §17. This session runs on **macOS with Xcode** (G9). Check `xcodebuild -version`, `xcrun simctl list devices available` (an iPad simulator runtime must exist) and the iOS export template (`ios.zip`). If any is missing, or there's no Team ID, print `NEON_BLOCKED:`.

---

### S5.1 · iPad build pipeline (introduces G9)
- Write the Team ID into the iOS preset (`application/app_store_team_id`). Set bundle id `com.ncstatepack16.neonintercept` (keep it unless STATE.md says John changed it), display name "Neon Intercept", version 1.0.0 / build 1, **iPad-only** device family, landscape preferred.
- Icons: an `IconFactory` (Image API, headless-safe; no files authored by hand) generates every icon size the 4.7 iOS exporter and the web PWA ask for → `generated/icons/`. Called from build_scenes.gd (G2).
- `tools/ios_build.sh`: export the iOS Xcode project (`--export-debug "iOS"`, project only) → discover project and scheme (`xcodebuild -list -json`) → pick an available iPad simulator → `xcodebuild … -sdk iphonesimulator -destination id=<udid> CODE_SIGNING_ALLOWED=NO build` → boot, install, launch → wait ~12 s → `xcrun simctl io <udid> screenshot build/qa/ipad_sim.png` → assert the app is still running and the runtime log (`log show`/`log stream` for the process) contains no SCRIPT ERROR → assert pbxproj `TARGETED_DEVICE_FAMILY = 2` → print `IOS PASS`.
- If the 4.7 templates can't link for the simulator, fall back to `-destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build`, print `IOS PASS (device-build only: <reason>)`, and add a STATE.md note so John tests on the iPad.
- **Accept:** session verify PASS with G9. Open `ipad_sim.png` and describe it.

### S5.2 · Front end
Title with **attract mode** (AutoPilot plays behind the vector logo) and the audio bake progress; **DEPLOY / DAILY STRIKE / ENDLESS** (locked until victory) / RECORDS / SETTINGS; pause overlay; Game Over and Victory with the command review and a NEW RECORD flare; first-run 3-panel how-to; **ENLARGE WINDOW** overlay below a 640×480-point window. Touch targets ≥ 88 logical px, keyboard equivalents, nothing interactive in the top-left 120×80. Keep the smoke flow working: the smoke's start tap lands at the centre (55 % height), so put DEPLOY there or update `smoke.mjs`. `?autotest=1` in the URL skips first-run panels and other one-time interstitials (the smoke always loads with it).
- **Acceptance test:** title → DEPLOY → pause → resume → forced game over → Retry → Title → DAILY STRIKE starts with the daily seed → settings change persists across a SaveStore reload. WebHooks states match at each step.

### S5.3 · iPad + web polish
- Safe-area mapping, live window resizing (iPadOS 26 windows), lifecycle auto-pause, 4-finger multitouch (3 fire, the 4th gets a graceful dry click), first-tap audio unlock.
- **Tests:** a resize matrix of 8 sizes (incl. 900×1200 portrait-ish and 600×400 tiny → ENLARGE WINDOW) with the layout invariants from S1.4 · multitouch stress · pause on the focus-out notification.
- Web: PWA on (installable, landscape, generated icons, background colour), `html/head_include` with viewport-fit=cover, no user scaling, apple-mobile-web-app tags, theme-color, `overscroll-behavior:none`, `touch-action:none` on the canvas. Smoke runs **two contexts**: 1180×820 touch (iPad-like) and 1920×1080 mouse. The **debug** export additionally runs title → play → `window.__NEON_TEST.forceGameOver()` → GAME_OVER (this hook exists only in debug builds).

### S5.4 · Gauntlet, endurance, balance pass 2
- G8 at full size: **50 seeds × 3 skills** full runs + **5 seeds × 30 endless waves**. Zero errors, leaks and orphans, replay determinism on every seed, sim step p99 within the DESIGN §16 budget (print it).
- Tune to the DESIGN §17 targets. Final `docs/BALANCE.md` with tables, plus DECISIONS entries for changed numbers.

### S5.5 · Release candidates
- Web: release export → smoke → `netlify deploy --dir build/web --message "RC1"` (**draft**) → URL in STATE.md and README. `docs/RELEASE_WEB.md`: the one command John runs to promote (`netlify deploy --prod --dir build/web`) and what to check first.
- Store metadata draft `docs/STORE_LISTING.md`: name **Neon Intercept**, subtitle **Arcade Missile Defense**, 100-character keyword list (no "Missile Command"), description, What's New, age-rating answers, and a screenshot shot list captured from the QA scenarios.
- iPad: **release** iOS export to `build/ios-release/`, then a script check of Info.plist/pbxproj (bundle id, versions, iPad-only, icon set complete, display name). `docs/RELEASE_IOS.md`: John's exact steps (open the project → Signing & Capabilities team → run on his iPad → Product › Archive → Distribute App → TestFlight), with known pitfalls.

### S5.6 · Final review & handoff
- Capture the full screen set (title, HUD mid-wave, draft, pause, settings, game over, victory, finale zoom, CRT on/off). **Read every frame** and fix anything that looks unintentional.
- README (play link, controls, features, dev setup, how the loop and verify work), `CHANGELOG.md`, credits ("100 % procedural: no external assets").
- Final turn: the ritual commands from the /goal, then `<PROMISE_COMPLETE>`.

---

## After S5 (John)
1. Play the RC draft URL on desktop and iPad Safari. If happy: `netlify deploy --prod --dir build/web`.
2. Open `build/ios-release/*.xcodeproj` in Xcode, follow `docs/RELEASE_IOS.md`, run on your iPad, then Archive → TestFlight.
3. Bring anything that didn't impress you back to the planning chat for a polish session.

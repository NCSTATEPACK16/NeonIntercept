# Session S5 · LAUNCH: iPad + iPhone build, front end, polish, stress, release candidates
Covers original **M7**, plus everything needed to hand the game to Bradner Team for the Netlify deploy and Xcode as a universal (iPad + iPhone) app.
**Turn cap: 62** · Requires: S4 done · Gates required: **G0–G9** (G9 iOS build is new and is introduced by S5.1)
**Runs on the MacBook** (D015). The Apple Team ID `Q82SM8NY2Y` is already committed in the iOS preset (D017); nothing to provide.

## Paste into Claude Code (fresh session, auto mode on)
```
/goal Complete Session S5 of NEON INTERCEPT by following sessions/S5_LAUNCH.md together with CLAUDE.md, STATE.md and MILESTONES.json. The goal is met only when the latest turn contains the raw tool output of these four commands, run in this order after the final commit: (1) `bash tools/verify.sh --session S5`, whose last line starts with `NEON_VERIFY PASS session=S5`; (2) `python3 tools/milestones.py all`, which prints `ALL 32/32 done`; (3) `git status --porcelain`, which prints nothing; (4) `git log @{u}..HEAD`, which prints nothing (everything is pushed); and the turn's final line is `<PROMISE_COMPLETE>`. A summary or claim without that raw output does not count. Constraints throughout: no production deploy and no App Store/TestFlight upload (those are Bradner Team's), push green commits only to this session's branch `s5-launch` (never main, never force), no hand-edited .tscn files, no image/audio/font/model files or addons added outside generated/. If a turn prints `NEON_BLOCKED:` the goal is impossible. Alternatively the goal ends when the Turn Report shows Turn 62/62.
```

## Before you start
Confirm S4 is done. Read DESIGN §1, §13, §14, §16 and §17. This session runs on **macOS with Xcode** (G9). **Branch:** `git fetch origin && git checkout -B s5-launch origin/main`, then `git push -u origin s5-launch`; push after every green commit. Check that `godot --version` is the same exact 4.7.x patch the cloud sessions used (STATE.md › Machine), `xcodebuild -version`, `xcrun simctl list devices available` (iPad **and** iPhone simulator runtimes must exist), the iOS export template (`ios.zip`) and `cd tools/web && npm install && npx playwright install chromium`. If any is missing, print `NEON_BLOCKED:`.

---

### S5.1 · iOS build pipeline (introduces G9)
- Confirm the iOS preset has Team ID `Q82SM8NY2Y` (`application/app_store_team_id`, D017). Set bundle id `com.ncstatepack16.neonintercept`, display name "Neon Intercept", version 1.0.0 / build 1, **iPhone + iPad** device family (D019), landscape (locked on iPhone, preferred on iPad).
- Icons: an `IconFactory` (Image API, headless-safe; no files authored by hand) generates every icon size the 4.7 iOS exporter and the web PWA ask for → `generated/icons/`. Called from build_scenes.gd (G2).
- `tools/ios_build.sh`: export the iOS Xcode project (`--export-debug "iOS"`, project only) → discover project and scheme (`xcodebuild -list -json`) → pick an available iPad simulator → `xcodebuild … -sdk iphonesimulator -destination id=<udid> CODE_SIGNING_ALLOWED=NO build` → boot, install, launch → wait ~12 s → `xcrun simctl io <udid> screenshot build/qa/ipad_sim.png` → assert the app is still running and the runtime log (`log show`/`log stream` for the process) contains no SCRIPT ERROR → assert pbxproj `TARGETED_DEVICE_FAMILY = "1,2"` → print `IOS PASS`. (S5.4 extends the same script to an iPhone simulator.)
- If the 4.7 templates can't link for the simulator, fall back to `-destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build`, print `IOS PASS (device-build only: <reason>)`, and add a STATE.md note so Bradner Team tests on the iPad.
- **Accept:** session verify PASS with G9. Open `ipad_sim.png` and describe it.

### S5.2 · Front end
Title with **attract mode** (AutoPilot plays behind the vector logo) and the audio bake progress; **DEPLOY / DAILY STRIKE / ENDLESS** (locked until victory) / RECORDS / SETTINGS; pause overlay; Game Over and Victory with the command review and a NEW RECORD flare; first-run 3-panel how-to; **ENLARGE WINDOW** overlay below a 568×320-point window (D019). Touch targets ≥ 88 logical px and ≥ 44 pt physical on every device, keyboard equivalents, nothing interactive in the top-left 120×80. Keep the smoke flow working: the smoke's start tap lands at the centre (55 % height), so put DEPLOY there or update `smoke.mjs`. `?autotest=1` in the URL skips first-run panels and other one-time interstitials (the smoke always loads with it).
- **Acceptance test:** title → DEPLOY → pause → resume → forced game over → Retry → Title → DAILY STRIKE starts with the daily seed → settings change persists across a SaveStore reload. WebHooks states match at each step.

### S5.3 · iPad + web polish
- Safe-area mapping, live window resizing (iPadOS 26 windows), lifecycle auto-pause, 4-finger multitouch (3 fire, the 4th gets a graceful dry click), first-tap audio unlock.
- **Tests:** a resize matrix of 8 sizes (incl. 900×1200 portrait-ish and 500×300 tiny → ENLARGE WINDOW) with the layout invariants from S1.4 · multitouch stress · pause on the focus-out notification.
- Web: PWA on (installable, landscape, generated icons, background colour), `html/head_include` with viewport-fit=cover, no user scaling, apple-mobile-web-app tags, theme-color, `overscroll-behavior:none`, `touch-action:none` on the canvas. Smoke runs **two contexts**: 1180×820 touch (iPad-like) and 1920×1080 mouse. The **debug** export additionally runs title → play → `window.__NEON_TEST.forceGameOver()` → GAME_OVER (this hook exists only in debug builds).

### S5.4 · iPhone universal
- Phone scaling: the playfield stays fit-and-centred (DESIGN §1). HUD, cards, menus and the pause button scale by physical size so every touch target is ≥ 44 pt on a phone, and the draft cards stay readable at 844×390 pt. Safe areas on notch/Dynamic Island phones in both landscape directions.
- `tools/ios_build.sh`: after the iPad run, also install and launch on an available iPhone simulator → `build/qa/iphone_sim.png`, with the same running/log assertions. Print `IOS PASS ipad+iphone`.
- **Tests:** layout invariants at 844×390, 932×430 and 667×375 points (with typical safe-area insets) · touch targets ≥ 44 pt at each · the draft cards don't overlap.
- **Accept:** session verify PASS with G9. Open `iphone_sim.png` and describe it.

### S5.5 · Gauntlet, endurance, balance pass 2
- G8 at full size: **50 seeds × 3 skills** full 15-wave runs + **5 seeds × 30 endless waves** (waves 16–45, so every boss recurs at least twice). Zero errors, leaks and orphans, replay determinism on every seed, sim step p99 within the DESIGN §16 budget (print it).
- Frame-rate check that the cloud couldn't do (D023): the S4.6 capture benchmark at 1440×1080 and 2732×2048 must average ≥ 58 fps on the Mac. Update `docs/PERF.md`.
- Tune to the DESIGN §17 targets. Final `docs/BALANCE.md` with tables, plus DECISIONS entries for changed numbers.

### S5.6 · Release candidates
- Web: release export → smoke → `build/web` is the release candidate. **Don't deploy** (D024). `docs/RELEASE_WEB.md`: the exact steps Bradner Team and Claude run together after S5: `netlify login`, `netlify link --id e617bd8b-fcf5-48ce-8b69-f4234e869000`, `netlify deploy --dir build/web` (draft, check it on desktop/iPad/iPhone), then `netlify deploy --prod --dir build/web`. Include what to check first.
- Store metadata draft `docs/STORE_LISTING.md`: name **Neon Intercept**, subtitle **Arcade Missile Defense**, 100-character keyword list (no "Missile Command"), description, What's New, age-rating answers, and a screenshot shot list captured from the QA scenarios, for iPad **and** iPhone sizes.
- iOS: **release** export to `build/ios-release/`, then a script check of Info.plist/pbxproj (bundle id, versions, device family iPhone + iPad, icon set complete, display name). `docs/RELEASE_IOS.md`: Bradner Team's exact steps (open the project → Signing & Capabilities team → run on their iPad and iPhone → Product › Archive → Distribute App → TestFlight), with known pitfalls.

### S5.7 · Final review & handoff
- Capture the full screen set (title, HUD mid-wave, each boss, draft, pause, settings, game over, victory, finale zoom, CRT on/off, plus the iPhone simulator frame). **Read every frame** and fix anything that looks unintentional.
- README (play link, controls, features, dev setup, how the loop and verify work), `CHANGELOG.md`, credits ("100 % procedural: no external assets").
- Final turn: the ritual commands from the /goal, then `<PROMISE_COMPLETE>`.

---

## After S5 (Bradner Team)
1. Review and merge `s5-launch`. Deploy to Netlify together with Claude by following `docs/RELEASE_WEB.md` (draft first, then production).
2. Open `build/ios-release/*.xcodeproj` in Xcode, follow `docs/RELEASE_IOS.md`, run on your iPad and iPhone, then Archive → TestFlight.
3. Bring anything that didn't impress you back to the planning chat for a polish session.

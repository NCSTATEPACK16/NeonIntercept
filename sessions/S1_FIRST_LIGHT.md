# Session S1 · FIRST LIGHT: foundation + playable vertical slice
Covers original **M1 + M2**, plus the platform plumbing the original prompt never had (web export, web smoke, windowed capture).
**Turn cap: 45** · Prev session: none · Gates required: **G0–G7**

## Paste into Claude Code (fresh session, auto mode on)
```
/goal Complete Session S1 of NEON INTERCEPT by following sessions/S1_FIRST_LIGHT.md together with CLAUDE.md, STATE.md and MILESTONES.json. The goal is met only when the latest turn contains the raw tool output of these four commands, run in this order after the final commit: (1) `bash tools/verify.sh --session S1`, whose last line starts with `NEON_VERIFY PASS session=S1`; (2) `python3 tools/milestones.py S1`, which prints `S1 6/6 done`; (3) `git status --porcelain`, which prints nothing; (4) `git log @{u}..HEAD`, which prints nothing (everything is pushed). A summary or claim without that raw output does not count. Constraints throughout: no hand-edited .tscn files, no image/audio/font/model files or addons added, push green commits only to this session's branch `s1-first-light` (never main, never force), no production deploy. If a turn prints `NEON_BLOCKED:` the goal is impossible. Alternatively the goal ends when the Turn Report shows Turn 45/45.
```

## Before you start (turn 1)
**Branch:** `git fetch origin && git checkout -B s1-first-light origin/main`, then `git push -u origin s1-first-light` once so `@{u}` exists. Push after every green commit. Runs in a cloud session on the `NeonIntercept` environment (see CLAUDE.md › Hosts).
Read `CLAUDE.md`, then this file, `STATE.md`, `python3 tools/milestones.py --brief`, and DESIGN §1–§5.
**Tools needed:** Godot 4.7.x on PATH or in `$GODOT` (with Web export templates), Node ≥ 20, python3, git, and the MCP server **`godot`** (godot-mcp-runtime). List its tools once to confirm.
The kit's starter files are **untested on a real Godot binary**: project.godot, export_presets.cfg, verify.sh, milestones.py, build_scenes.gd, run_tests.gd, neon_test_case.gd, test_boot.gd, capture.gd, smoke.mjs, main.gd and web_hooks.gd. Getting them green is S1.1. Fix them freely, but keep their contracts: the marker lines `BUILD_SCENES OK`, `TESTS PASS`, `CAPTURE PASS`, `SMOKE PASS` and `NEON_VERIFY …`.

---

### S1.1 · Walking skeleton: every S1 gate green on the starter project
- The kit is already committed on `main` (`S1.0: kit`, then `S0.1: planning decisions`). Don't re-init.
- Check the environment: Godot version vs `.godot-version`, Web templates (`web_nothreads_release.zip`), then `(cd tools/web && npm install)`. In the cloud the environment's setup script already installed Godot, the Web templates, netlify-cli and `tools/web/node_modules`, and Chromium is preinstalled for the pinned Playwright: **don't run `npx playwright install`** (on a Mac, do run it). If something still needs Bradner Team (installing Godot or templates), print `NEON_BLOCKED:` and stop.
- Make `bash tools/verify.sh --session S1` pass G0–G7 on the skeleton: clean import, Main.tscn built and round-tripped, boot test green, policy clean, web export present, smoke reaches READY → PLAYING, and the capture frame isn't blank.
- Prove the MCP loop once: `run_project` → screenshot → `stop_project`. Note in STATE.md what works.
- **Accept:** session verify PASS; `build/qa/boot.png` and `build/qa/web/smoke.png` opened and described in STATE.md.

### S1.2 · Deterministic sim core
- `sim/battle_sim.gd` (`BattleSim`): fixed `DT = 1.0/60.0`, `tick`, a sim-owned `RandomNumberGenerator` seeded per run, a **command queue** (`FireCommand{tick, battery|AUTO, target}`), an **event queue** (typed `SimEvent`: FIRED, EXPLOSION, ENEMY_HIT, ENEMY_DESTROYED, CITY_DESTROYED, BATTERY_OFFLINE, WAVE_CLEAR, GAME_OVER …), and `state_hash() -> int` over all entity state.
- Entities (RefCounted): `SimInterceptor`, `SimExplosion` (lifecycle and damage model exactly as DESIGN §4–§5), `SimEnemy` (base, ICBM behaviour now), `SimCity`, `SimBattery`.
- `data/`: `WeaponDef`, `EnemyDef` Resource classes and `catalog.gd` with the 3 batteries + ICBM from DESIGN §4/§6.
- **Tests (unit):** flight time = distance/speed (±1 tick) · radius curve at grow/hold/fade sample points · hit inside `r+enemy_r`, miss 1 px outside · one instance damages an enemy once · determinism: two sims with the same seed + 40 scripted commands have equal `state_hash()` after 3000 ticks, and a different seed differs.

### S1.3 · The three batteries
- Ammo, cooldown, AUTO selection (nearest ready by |dx|, tie → more ammo), arming (1/2/3/Q and silo tap → sim command), fallback when the armed battery isn't ready, the EMP-disabled flag (respected now; drones arrive in S2), and offline-on-hit for the rest of the wave.
- **Plasma Nova** cloud: 1.4 s hold, damage 2, hits each entrant once. **Twin-Rail:** mirrored Bézier pair with identical flight time, two explosion instances, kill score ×1.5 flag.
- **Tests:** per-battery params match the catalog · cooldown blocks fire · empty magazine · AUTO picks the expected battery in ≥ 6 scenarios (incl. disabled/offline) · Plasma kills an ICBM entering at hold t=1.3 s but not one arriving after the cloud ends · a Twin-Rail salvo kills a 2-HP dummy · offline battery restored at the next wave start.

### S1.4 · Playfield & first look
- `tools/build_scenes.gd` generates `scenes/Main.tscn` with World, render layers, HUD (CanvasLayer), Camera2D and the RunController node. **No hand edits.**
- View: terrain ridge, 6 procedural cities (unique seeded skylines), 3 silos with ammo pips, reticle (mouse follow + touch marker), neon-tube strokes and the DESIGN §11 palette via a `Palette` class, basic interceptor/enemy trails, basic explosion rings, HUD (score, wave, per-silo ammo / reload / state).
- Layout works at **any aspect**: the playfield is fit and centred, and extra space is decorative.
- **Tests:** layout at 1440×1080, 1920×1080, 2732×2048, 1180×820 and 900×1200: all silos and cities inside the visible rect, HUD inside the safe rect, top-left 120×80 free of Controls.
- **Visual:** capture boot + mid-wave frames. Read them and critique against DESIGN §11. Iterate until they look intentional, not placeholder.

### S1.5 · Core loop + the original acceptance harness
- RunController: fixed-step accumulator, state machine `PLAYING → WAVE_CLEAR → GAME_OVER` (TITLE is a stub that starts immediately), and a simple ICBM spawner for one wave (the real WaveDirector comes in S2). City destruction, game over when all 6 are down, restart.
- Input: `InputBootstrap` registers actions in code. Touch/mouse routing exactly as in CLAUDE.md (multi-touch, DEVICE_ID_EMULATION filter).
- **Acceptance test** (`tests/acceptance/test_core_loop.gd`): boot `Main.tscn` → inject `InputEventScreenTouch` at three points, arming each battery in turn → all 3 batteries fire → incoming ICBMs are intercepted (events and score) → scripted ICBMs hit cities → `CITY_DESTROYED` → all cities down → state `GAME_OVER` and `WebHooks` state `GAME_OVER`. Also: one touch fires exactly one interceptor (no emulated-mouse double-fire, no browser compatibility click within 600 ms); two simultaneous touch indices fire two.

### S1.6 · Ship check
- WebHooks wired to the real state machine. The smoke test already taps 3 sky points and requires **exactly 3** shots (touch and mouse). Keep that true with real interceptors (AUTO battery), and update `__NEON_SHOTS` from the sim's FIRED events.
- Netlify: the site `neon-intercept-ncsp16` exists and `NETLIFY_SITE_ID` is set in the cloud environment. Run `netlify deploy --dir build/web --message "S1 draft"` (**draft only**, never `--prod`) and write the draft URL to STATE.md. If the deploy fails on auth or the site, add a non-blocking note for Bradner Team and continue.
- iOS preset: bundle id and version filled; Team ID `Q82SM8NY2Y` is already committed (D017). G9 isn't required until S5.
- README: "Play the latest build" section with the draft URL or local-run instructions.
- **Accept:** session verify PASS, and the smoke screenshot shows the playfield mid-action.

---

## Out of scope for S1
Other enemy types, WaveDirector, scoring beyond base points, upgrades, shaders, audio, menus. Park ideas in STATE.md.

## Human checkpoint after S1 (Bradner Team)
Review the `s1-first-light` branch, merge it to `main`, then open the draft URL on a desktop **and** on the iPad (and an iPhone) in Safari. No Netlify yet? Run `python3 -m http.server 8080 -d build/web` and browse to `http://<your-mac-ip>:8080` from the iPad. Check: does a tap fire where your finger is? Can you read the batteries? Is anything janky? Bring notes back here if it doesn't impress.

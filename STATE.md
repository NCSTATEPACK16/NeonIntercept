# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: **v3 "score & replay"** (D042–D046, docs/V3_PLAN.md), after v2 (merged in PR #5) and before S5. v3 milestones live in docs/V3_PLAN.md, not MILESTONES.json.
- Turn: 12
- Active milestone: none. v3 complete (V3.1–V3.4 done); awaiting Bradner Team review of the branch.
- Last verify: NEON_VERIFY PASS session=S4 gates=G0,G1,G2,G3,G4,G5,G6,G7,G8 skipped=none elapsed=237s (232 tests; third attempt, the first two hit the audio flake below)
- Host: cloud (S1–S4, v2, v3; `NeonIntercept` environment) · Mac (S5)
- Branch: claude/wizardly-fermi-7y0rai (re-cut from origin/main 464240d after PR #5 merged)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe). If G6/G7 fail with no WebGL2 or X11 display, Xvfb isn't running: `(nohup Xvfb "$DISPLAY" -screen 0 2732x2048x24 -nolisten tcp >/tmp/xvfb.log 2>&1 &)`.

## Next
0. v3 done: review/merge `claude/wizardly-fermi-7y0rai` (Bradner Team) and play it locally. Check a close call, a top-10 game over (rename with taps and with keys), the title's HIGH SCORES board (7 s in), and, after a new best, the third attract replaying it.
1. Decide on the audio bake test flake (see Known issues): keep re-running, or measure it best-of-three like test_perf_budget (that changes an existing test, so it needs a DECISIONS entry and your OK).
2. S5.1 on the Mac (iOS build pipeline). S5.2's RECORDS screen can reuse `SaveGame.leaderboard()` and `TitleScreen.board_row()`.
- v3 built:
  - V3.1 (D042): close call: a non-boss kill at y ≥ 860 scores +50 × m (no combo). `CLOSE_CALL` event, `RunStats.close_calls`, one FX banner per blast, combo_k sound. QA `close_call`.
  - V3.2 (D043): daily streak: `daily.streak/best_streak/last_official` and `SaveGame.streak(today)`, `day_before()`/`days_in_month()`. Shown on the DAILY button, the title records line and the run-over flare. QA `title_records`; QA cuts now clear FX.
  - V3.3 (D044): initials top 10: `leaderboard` + `profile.initials`, `record_run()` adds the run at once (`rank`). `InitialsEntry` editor on ModePanel (tap top or bottom half of a slot; arrows focus, then type; Enter or Esc release). Title alternates the logo and the HIGH SCORES board (`board_mix`). QA `initials`, `title_board`. D045: SynthBank predicts bake cost per unit of work.
  - V3.4 (D046): replays: `ReplayLog`/`ReplayPlayer` (sim/), `RunController.recorder`, fire targets quantised to 1/8 px, the new #1 saves `replay`. Every third attract plays it (`start_replay_attract`, 75 s max, 4× idle fast-forward, desync check per wave). QA `title_replay`.
- S4.x and v2 summaries: see git log and D032–D041.

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- Committing the raw builder output of Main.tscn: Godot 4.7 stamps random `unique_id`s, so every G2 run dirtied the tree. Fixed by stabilising ids in `_save_scene()` (D025).

## Known issues / debt
- **Audio bake slice test is VM-noise flaky** (`test_every_sfx_bakes…`, 4 ms max slice). A probe showed rare 0.5–3 ms stalls inside single 256-sample blocks of any kind: the cloud VM pre-empting the process. A plain busy loop in Godot sees 9–18 pauses of 1–2.3 ms every 3 s. D045 fixed the systematic overrun. Full verify G3 still failed 2 of 3 attempts at the end of v3 (6–9 ms slices) and passes on re-run. The test is unchanged.
- Remember verify's `--fixed-fps 60` when running tests by hand: without it, test_boot's input-routing test can miss a step.
- Balance (docs/BALANCE.md, S3.6): §17 met on the bots. Needs a human pace check at W1–3 (156 px/s ICBMs). CIWS looks dominant (97 % win rate when drafted early); §17 forbids nerfing it to hit targets, so leave it for human review. Outcomes are ammo-bound, so reaction and aim barely separate the Veteran from the Ace.
- Pause on FOCUS_OUT is skipped under ?autotest=1 so headless browsers can't freeze the smoke run; APPLICATION_PAUSED always pauses.
- MCP (godot-mcp-runtime) works in the cloud: run_project → simulate_input mouse click → take_screenshot → stop_project all OK; project.godot left clean.

## Visual QA verdicts (latest)
- v3 `close_call.png`: a single "CLOSE CALL ×2 +100" banner in warning red above the blast, clear of the DOUBLE label (before the per-blast merge, two banners overlapped).
- v3 `initials.png`: "NEW RECORD · TOP 10 · RANK 1" above three letter slots (N, E, then an amber active A) with chevrons, between the hint and the mode buttons. Spacing is tight but clean.
- v3 `title_board.png`: HIGH SCORES on a dark panel in two columns of five with mode tags; it stays readable over the attract battle (without the panel it wasn't). `title_records.png`: DAILY "PRACTICE · STREAK 4" and the records line "… · DAILY STREAK 4".
- v3 `title_replay.png`: "REPLAY · BEST RUN 401" in amber, top right, over a replayed wave 1 (combo popup visible), logo and menu unchanged.
- V2.5 `modes.png`: field dimmed behind a red "ALL CITIES LOST" over GAME OVER; mode buttons and records unchanged and crisp. `hud_closeup.png`: 15 unlit progress pips under WAVE 3/15 (nothing destroyed yet in that frame; lit pips covered by test_cinema).
- V2.4 `wave_card.png`: letterbox bars, "WAVE 04" between cyan rules, briefing "INBOUND 42 · STANDARD ICBM ×34 · MIRV SPLITTER ×4 · STEALTH GLIDER ×4" fits the width. `boss_card.png`: red "WAVE 05", hazard-striped red bars, "WARNING · SIEGE LANCER". `wave_secured.png`: PERFECT with the sweep crossing it, "SECTOR SECURED" just above the tally lines (tight, ~15 px gap, readable).
- V2.3 `launch_closeup.png` (×1.6): a flak blast with a cyan/white horizontal lens streak; two fresh launches with tall white muzzle stars (cyan flak, violet plasma) over the silos; open, twisted lock-on brackets on both aim points. First pass: the old 16 px muzzle disc hid the star (now 9 px).
- V2.2 `kill_closeup.png` (×2.2, 0.16 s after a TRIPLE): ICBM (pink), MIRV (amber) and Bunker (orange) outlines broken into neon dashes flying out of the flak core, over shock rings and dim smoke rings; popups and the combo label stay legible. First pass: the old 0.22 s white kill discs hid everything (removed).
- V2.1 `title.png`: letterboxed attract battle (plasma cloud, flak blasts, trails) behind the cyan NEON INTERCEPT logo with its magenta/cyan chroma split and a magenta subtitle on rules; DEPLOY (breathing corner brackets) centred, DAILY STRIKE amber, ENDLESS greyed "WIN A RUN TO UNLOCK"; records in the bottom bar. `boot.png` = the title as a player first sees it, with DEMO PLAY top-right. Reads as a title screen, not a paused game.
- S4.6 after batching: `chaos.png` / `hud_closeup.png` / `bestiary.png` / `shockwave_multi.png` match the pre-batching look (stroke text, city/silo tubes, boss fills under outlines, rings). The first pass drew gradient trails as split AA multilines, which looked beaded; fixed by drawing trails as feathered gradient triangle strips (`FillBatch.add_strip`), now smooth again.
- S4.3 `finale_slowmo.png`: zoomed toward the Carrier kill, a huge shockwave ring, plasma + two flak cores, sparks split into RGB by the chroma pulse; reads as a climax. `city_hit.png`: city 4 mid-collapse in a red impact with a rising shockwave, rubble embers on the dead cities, red tension pulse on the screen edges (2 cities left). `chaos.png`: tapered interceptor trails and shorter enemy smoke; still readable.
- S4.2 `blast_closeup.png` (×2.4): Flak blast is a hot white→amber radial core inside a cyan neon rim with a soft shockwave halo beyond; first pass was flat grey/cream discs (fixed with the generated radial glow). `plasma_cloud.png` (×1.9): churning magenta/violet fbm fire under the crisp rim and counter-rotating arcs; reads as plasma. `shockwave_multi.png`: 5 blasts + plasma + ground impact; older rings show as faint expanding halos (ring light raised 0.008 → 0.012 so they read over black). `crt_on.png` vs `crt_off.png`: barrel bend with a thin dark bezel, scanlines, vignette, bloom on trails; HUD stays crisp above it. `build/qa/web/smoke.png` (WebGL2, 1180×820): plasma fbm, CRT and a fading shockwave ring all render; no shader errors in the browser console. The aperture mask shows faint colour fringes on city outlines at small windows (acceptable; revisit in S4.6 perf/settings).
- S4.1 `title_logo.png`: big cyan neon stroke "NEON INTERCEPT" with glow over magenta "ARCADE MISSILE DEFENSE" between violet rules, cities and silos below. Reads as a premium logo. `hud_closeup.png` (×1.6): slashed-zero stroke score 0048210, three upgrade tiles (grey/cyan/red frames) and "WAVE 3 / 15" all crisp. `wave3_mid.png`: live W3, plasma cloud with swirl arcs, flak trail, ICBMs; clean. `afterglow_on.png` vs `afterglow_off.png`: on shows faint phosphor rings where two plasma blasts just ended (about +3 levels over the sky), off shows none. First pass had stale ghosts from the 420 undrawn warm-up ticks (all flashed on frame one); fixed by clearing FX + buffer after warm-up. `tally.png`/`scoring.png`: amber stroke PERFECT banner; tally lines still use the default font (small UI text, per §11). The scoring frame's ×4 label sits under a plasma cloud (staging, not a bug).
- S3.6 `build/qa/chaos.png` (retimed for the faster enemies): a busy W12 sky (about 8 red ICBM arrowheads with long trails, an orange Bunker hexagon, Flak tracers, a curved Twin-Rail pair converging on a target cross, a Plasma burst low), with all 6 cities and 3 batteries standing. It reads well again. Before the retime, the 12 s hold let 4 cities fall and left only 4 threats on screen. `midwave.png` now shows a W1 Rail battery knocked offline and one city down at the freeze (faster W1). That is acceptable, and it shows the offline label.
- S3.5 `build/qa/modes.png`: GAME OVER with DEPLOY / DAILY STRIKE / ENDLESS buttons (320×96, ≥ 88 px) centred under the result, ENDLESS dimmed with a lock note until a win, records line (HIGH SCORE / BEST WAVE). Readable; BEST WAVE reads 0 only because the QA run is staged at wave 0.
- S3.4 `build/qa/draft.png`: "CHOOSE AN UPGRADE", three 320×440 cards with grey (Common, "II" + pips 2 of 3), cyan (Uncommon) and red (TRADE-OFF) frames; per-tag icons (flak burst, plasma swirl, economy magazine) read at a glance; real numbers in the text; REROLL (1) · R button; dimmed battlefield behind; HUD strip shows 3 owned upgrade tiles under the score. `build/qa/tally.png`: amber PERFECT banner, CITIES/AMMO/PERFECT/TOTAL lines with right-aligned values and a rule above TOTAL. Both clean; fonts are the fallback until S4's VectorFont.

## Links
- Netlify site: https://neon-intercept-ncsp16.netlify.app (no deploys until after S5, D024)
- Repo: https://github.com/NCSTATEPACK16/NeonIntercept

## Parking lot (ideas for later sessions; don't build now)
- Boss stall exploit: with resupply a player can keep a boss alive and farm its minions. Options: boss-launched minions score 0, or an enrage timer (S3/S4).
- HUD: show a RESUPPLY tick on the silo (event exists) with S4 juice.
- ENLARGE WINDOW overlay below 568x320 points (DESIGN §1) is not built yet; pick it up with the UI screens (S3/S4).
- Pause button (top-right, PAUSE_RESERVE kept free in the HUD) arrives with the pause menu.

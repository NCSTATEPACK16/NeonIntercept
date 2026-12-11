# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S4 (SIGNAL AND NOISE), 3/6 milestones done
- Turn: 3
- Active milestone: S4.4 (AudioSynth SFX autoload)
- Last verify: NEON_VERIFY PASS session=S4 gates=G0,G1,G2,G3,G4,G5,G6,G7,G8 skipped=none elapsed=138s (162 tests)
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s4-signal-and-noise (cut from origin/main after S3 was merged in PR #3; pushed, upstream set)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe). If G6/G7 fail with no WebGL2 or X11 display, Xvfb isn't running: `(nohup Xvfb "$DISPLAY" -screen 0 2732x2048x24 -nolisten tcp >/tmp/xvfb.log 2>&1 &)`.

## Next
1. S4.4: `audio/audio_synth.gd` autoload (oscillators, ADSR, LP/HP, crush, soft-clip, baked reverb; time-sliced ≤ 4 ms/frame; 22050 Hz 16-bit mono; register_stream_as_sample on web; 24-voice pool, caps, cooldowns, ±5 % pitch). All §12 SFX + variants, wired to sim events. Headless tests per the session file.
2. S4.5 music, S4.6 settings + PERF.md, then PR to main (user asked for one PR for all of S4).
- S4.3 built: `GameFeel` (game/game_feel.gd, node in Main): trauma shake (26 px·trauma², ±1.2°, decay 1.6/s, 120 ms impact bias), hit-stop table (sim time_scale 0, VFX at 20 % via `feel_scale` on Fx/Shockwave/Entities/Structures/Sparks), slow-mo finale once per run (0.2× for 1.2 s, zoom → 1.35 toward the kill, chroma pulse into CRT + shockwave), Reduce Motion (shake ×0.25, no zoom), shake slider; numbers in Catalog "game feel". `SimEvent.kind` on ENEMY_DESTROYED. `SparkPool` (16 pooled CPUParticles2D, blast/ember/EMP styles; EMP'd silos re-spark). Interceptor trails: last 0.8 s, alpha 0.9→0, tapered core + ghosts that fade after detonation (cap 48); enemy smoke = last 2 s of travel. Combo punch 1.6→1.0 in 120 ms, rise 40 px. City collapse (sink/shear/burn 0.9 s) + shield cracks (0.7 s) on a StructuresLayer fx_clock. HUD tension alarm (≤ 2 cities, red edge pulse). Setting `reduce_motion` (save + DESIGN §13/§15). QA finale_slowmo, city_hit. Tests: test_game_feel (5), acceptance/test_vfx_pools.
- S4.2 built (D033): `shaders/shockwave.gdshader` (8 rings in `vec4 waves[8]`, S-curve push + RGB fringe + faint ring light) driven by `ShockwavePost` (view/shockwave_post.gd: rings from EXPLOSION/CITY_DESTROYED/BOSS_DEFEATED/FINALE, weakest evicted, hides when idle, `advance()`, `age_scale`); `shaders/plasma.gdshader` (domain-warped fbm, hold flicker) on `PlasmaLayer` (World layer "Plasma" under Fx; Fx keeps the rim + arcs); `shaders/crt.gdshader` (curvature 0.02, scanlines 540, aperture mask, vignette, edge chroma, 8-tap bloom) on `CrtPost` after BackBufferCopy `CrtCopy`. Post layer order: Afterglow → Shockwave → CrtCopy → Crt. Blast cores now use a code-built radial `GradientTexture2D` (`FxLayer.draw_glow`). `FxSettings.reduce_flashes` (halves chroma, `FxLayer.flash_color` replaces white flashes). Settings `crt` / `reduce_flashes` applied in `Main.apply_settings`. QA: blast_closeup (×2.4), plasma_cloud (×1.9), shockwave_multi (7 staggered rings), crt_on/off (live W5 veteran); `_qa_still_sky`, `_qa_blast`, `_qa_freeze_post`; QA reset restores camera zoom. Tests: tests/unit/test_post_fx.gd (4).
- S4.1 built: `VectorFont` (view/vector_font.gd: stroke glyphs on a 4×6 cell, A–Z 0–9 `+-×%:./!?·'`, measure/draw/draw_centered/draw_right, tube width scales with height) used for the HUD score, wave counter, banners, FX popups/combos and the title. `TitleLogo` (ui/title_logo.gd, hidden until the S5 title screen). `Palette.threat()` + `color_safe` (setting) for every enemy/boss colour in EntityLayer/FxLayer. Phosphor afterglow (D032): `Afterglow` SubViewport on CanvasLayer `Post` (5), `FxEcho` mirror layer + `AfterglowFade`, visibility bits 1/2, `shaders/afterglow.gdshader` additive; `Main.apply_settings()` / `set_afterglow()`; `Afterglow.clear()` on new runs and QA cuts. QA scenarios title_logo, hud_closeup (HUD ×1.6 about top-right), wave3_mid, afterglow_on/off (bot plays live for 45 frames after a 420-tick warm-up). Tests: tests/unit/test_render_stack.gd (6).
- S3 (complete, merged): drafts, upgrades, modes, saves, balance (D028–D031, docs/BALANCE.md).

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- Committing the raw builder output of Main.tscn: Godot 4.7 stamps random `unique_id`s, so every G2 run dirtied the tree. Fixed by stabilising ids in `_save_scene()` (D025).

## Known issues / debt
- Balance (docs/BALANCE.md, S3.6): §17 met on the bots. Needs a human pace check at W1–3 (156 px/s ICBMs). CIWS looks dominant (97 % win rate when drafted early); §17 forbids nerfing it to hit targets, so leave it for human review. Outcomes are ammo-bound, so reaction and aim barely separate the Veteran from the Ace.
- Pause on FOCUS_OUT is skipped under ?autotest=1 so headless browsers can't freeze the smoke run; APPLICATION_PAUSED always pauses.
- MCP (godot-mcp-runtime) works in the cloud: run_project → simulate_input mouse click → take_screenshot → stop_project all OK; project.godot left clean.

## Visual QA verdicts (latest)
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

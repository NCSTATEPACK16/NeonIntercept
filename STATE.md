# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S1 (FIRST LIGHT)
- Turn: 5
- Active milestone: S1.6 (S1.1–S1.5 done)
- Last verify: NEON_VERIFY PASS session=S1 gates=G0..G7 skipped=none
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s1-first-light (pushed, upstream set)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe)

## Next
1. S1.6: ship check. Smoke shots come from sim FIRED (already true), README local-run section, iOS preset check, final verify.
- S1.5 built: `tests/acceptance/test_core_loop.gd` (3 tests); WebHooks mirrors its last values in static vars for native tests. Headless window is square (viewport 1440x1440): tests must convert world → window px via `get_viewport().get_final_transform()` before `Input.parse_input_event`.
- S1.4 built: Main.tscn (RunController, World/{Backdrop,Terrain,Structures,Entities,Fx,Reticle}, Camera, HUD/Hud/{Score,Wave,Banner,Hint}); `view/` Palette, Neon, CitySkyline, layers; `game/` RunController (fixed step, PLAYING/WAVE_CLEAR/GAME_OVER, restart), InputBootstrap, PlayfieldLayout; `platform/safe_area.gd`; `ui/hud.gd`; `tests/unit/test_layout.gd`.
- S1.3 built: `game/battery_selector.gd` (arming, silo tap targets), `tests/unit/test_batteries.gd` (9 tests).
- S1.2 built: `sim/` (BattleSim, SimEvent, FireCommand, SimBattery/City/Enemy/Interceptor/Explosion, SimSpawn, BasicSpawner), `data/` (WeaponDef, EnemyDef, Catalog). Rail control point sits 72 % along the chord at 18 % perpendicular, which gives both DESIGN numbers (±14° launch, 18 % offset).

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- Committing the raw builder output of Main.tscn: Godot 4.7 stamps random `unique_id`s, so every G2 run dirtied the tree. Fixed by stabilising ids in `_save_scene()` (D025).

## Known issues / debt
- Pause on FOCUS_OUT is skipped under ?autotest=1 so headless browsers can't freeze the smoke run; APPLICATION_PAUSED always pauses.
- MCP (godot-mcp-runtime) works in the cloud: run_project → simulate_input mouse click → take_screenshot → stop_project all OK; project.godot left clean.

## Visual QA verdicts (latest)
- S1.4 `build/qa/midwave.png` (1440x1080): reads as intentional. Navy→indigo sky with sparse twinkling stars, faint horizon glow and floor grid; blue neon ridge with silo mounds; six distinct cyan 3-tier skylines with lit window grids and red antenna beacons; city 5 is dim rubble with embers. ICBMs are red neon arrowheads with fading smoke trails. A magenta/purple Plasma cloud with counter-rotating arcs mid-hold, a cyan Flak ring fading. Silos show ammo racks (Flak 7+7, Plasma 6, Rail 8) and labels; Rail is ARMED with a pulsing bracket. HUD: 7-digit score top-centre, WAVE 1 / 15 top-right; top-left clear. Debt: explosion core is dim in late fade; shockwave/afterglow shaders are S4.
- S1.4 `build/qa/web/smoke.png` (touch 1180x820): playfield now fit and centred with extended terrain at the edges; a Plasma cloud and ICBMs mid-action, one round gone from each battery (3 shots).

## Links
- Netlify site: https://neon-intercept-ncsp16.netlify.app (no deploys until after S5, D024)
- Repo: https://github.com/NCSTATEPACK16/NeonIntercept

## Parking lot (ideas for later sessions; don't build now)
- ENLARGE WINDOW overlay below 568x320 points (DESIGN §1) is not built yet; pick it up with the UI screens (S3/S4).
- Pause button (top-right, PAUSE_RESERVE kept free in the HUD) arrives with the pause menu.

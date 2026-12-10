# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S1 (FIRST LIGHT) complete: 6/6 milestones done, awaiting the human checkpoint (review + merge `s1-first-light`)
- Turn: 6
- Active milestone: none in S1 (next session S2.1, after the merge)
- Last verify: NEON_VERIFY PASS session=S1 gates=G0..G7 skipped=none (29 tests)
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s1-first-light (pushed, upstream set)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe)

## Next
1. Bradner Team: S1 human checkpoint (sessions/S1_FIRST_LIGHT.md), then start S2 on `s2-threat-matrix`.
2. S2.1: WaveDirector replaces `sim/basic_spawner.gd` (keep `BattleSim.start_wave(plan)` as the seam); AutoPilot + G8.
- S1.6 built: `__NEON_SHOTS` counts the sim's FIRED events (RunController), README "Play the latest build", iOS preset `targeted_device_family=2` (D019), `tests/unit/test_ship_check.gd`, netlify.toml comment aligned with D024.
- S1 map: `sim/` BattleSim + entities + BasicSpawner; `data/` Catalog/WeaponDef/EnemyDef; `game/` Main, RunController, BatterySelector, InputBootstrap, PlayfieldLayout; `view/` Palette, Neon, CitySkyline, 6 layers; `ui/hud.gd`; `platform/` WebHooks, SafeArea.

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

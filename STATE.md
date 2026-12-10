# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S2 (THREAT MATRIX), 6/7 milestones done
- Turn: 12
- Active milestone: S2.7 AutoPilot skills, telemetry, bestiary look
- Last verify: NEON_VERIFY PASS session=S2 gates=G0..G8 skipped=none (90 tests + gauntlet 10 full runs)
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s2-threat-matrix (pushed, upstream set; cut from s1-first-light, D026)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe)

## Next
1. S2.7: investigate the W10 spike first (veteran loses all 6 cities at W10 on 9/10 seeds), then: skills novice/veteran/ace + battery heuristics, 30 gauntlet runs, docs/BALANCE.md, bestiary + wave-12 chaos frames.
- S2.6 built: `SimLancer` (descends 18 px/s to y 420, front → flanks → core, 6 s beam charge at a seeded living city, reset by any damage, `BattleSim.strike_city`), `SimMothership` (y 140 bounce, bay closed 3.4 / open 1.6 s, launches 3 drones / 2 gliders alternating on open, damage only while open, `open_at()`); Catalog `lancer()`, `mothership()`, boss_for_wave 5/10/15 (+ endless mod 15); events LANCER_CHARGE_START, LANCER_BEAM, BAY_OPEN, BAY_CLOSE. AutoPilot: boss rank = min(600, ticks_to_impact) (a charging Lancer is urgent), fires at the Mothership only if the bay will be open on arrival (`SimBoss.damageable_in`). Views: coral lance with plates/core/charge line + city bracket + beam flash; lime hull with rim lights and iris bay. Gauntlet asserts W5 and W10 reached.
- S2.5 built: RunController states TITLE/WAVE_INTRO/PLAYING/WAVE_CLEAR/TALLY/DRAFT/GAME_OVER/VICTORY (`wave_number`, `start_run(seed, plan, first_wave)`, `is_run_over()`, `accepts_fire()`); sim wave starts at COMBAT. `BossPart` + `SimBoss` base (per-part hit sets; touching an immune part spends the instance's hit → BOSS_DEFLECT), `SimCarrier` (entry, bounce, pods shield core, launches MIRV / 2 drones every 4–6 s via `BattleSim.launch_minions`, FINALE on core kill). Events BOSS_PLATE_BROKEN, BOSS_DEFEATED, FINALE, BOSS_LAUNCH, BOSS_DEFLECT. HUD banners per state (boss WARNING on intro, REARMING placeholder, VICTORY). Gauntlet now plays full 15-wave runs (veteran) with cities lost per wave in the CSV.
- S2.4 built: `BattleSim._award_kill` (base × m × battery mult × k, k = kill index in the family capped ×8; ENEMY_DESTROYED.value = k), `tally_wave()` runs automatically at WAVE_CLEAR (`WaveTally`, WAVE_TALLY event, `last_tally`), `wave_perfect` (city destroyed / battery offline break it; EMP doesn't), `RunStats` (shots, hits, accuracy, kills, intercepts by battery, best combo, perfect waves). HUD score count-up, PERFECT/WAVE CLEAR banner with tally line; FX "+points" popups and one combo label per family (DOUBLE, TRIPLE, ×4…×8). QA scenario `scoring`.
- S2.3 built: `SimGlider` (constant-speed quadratic Bézier, control = chord mid + aux sideways, flips to stay on field; radar cycle via `is_visible()`/`is_shimmering()`), `SimDrone` (band cruise + zig-zag, dives at first valid battery |dx|<24, DRONE_ARRIVED → apply_emp, GONE/ENEMY_EXITED past the far edge); `Catalog.BATTERY_XS`; view: grey chevron + curved vapour trail + shimmer ghost, green diamond with rotor arcs + dashed dive line, EMP sparks on the silo.
- S2.2 built: enemies are per-kind classes (`SimEnemy.update(sim, dt) -> Step` FLYING/IMPACT/SPLIT/GONE; `SimMirv`, `SimBunker`), `BattleSim._make_enemy` factory, `spawn_enemy_at`, `_split` + `mirv_targets` (distinct, ≥6° apart), events MIRV_SPLIT / ENEMY_EXITED; view: amber tri-cluster, amber warheads, orange hexagon with cracks; FX split flash + non-lethal hit sparks; QA scenario `bestiary` (grows each milestone).
- S2.1 built: `sim/wave_director.gd` (B(w), ICBM floor, weighted mix, salvos, final push; own RNG from `wave_seed(run_seed, wave)`), `data/wave_def.gd`, all 5 regular EnemyDefs in Catalog (MIRV/EMP/Stealth/Bunker fly straight until S2.2/S2.3), `sim/autopilot.gd` (reaction, aim σ, lead, coverage marking, skips warheads bound for dead cities), `data/bot_skill_def.gd` + `Catalog.bot_skill()`, `game/bot_driver.gd` (headless RunController + bot, command recording, replay), `tests/gauntlet/test_gauntlet.gd` (G8, CSV at build/telemetry/gauntlet.csv), `sim/modifiers.gd` placeholder for S3.
- BasicSpawner removed; `BattleSim.start_wave(plan)` stays the seam (`start_directed_wave`, `start_wave_def`).

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- Committing the raw builder output of Main.tscn: Godot 4.7 stamps random `unique_id`s, so every G2 run dirtied the tree. Fixed by stabilising ids in `_save_scene()` (D025).

## Known issues / debt
- Balance: with the mini-bosses in, veteran reaches W10 on all seeds but loses all 6 cities there on 9/10 (W10 Mothership spike) → S2.7.
- Pause on FOCUS_OUT is skipped under ?autotest=1 so headless browsers can't freeze the smoke run; APPLICATION_PAUSED always pauses.
- MCP (godot-mcp-runtime) works in the cloud: run_project → simulate_input mouse click → take_screenshot → stop_project all OK; project.godot left clean.

## Visual QA verdicts (latest)
- S2.6 `build/qa/bestiary.png` (re-laid out): all 5 enemies + Lancer (coral lance, front plate broken, charge line dashed to city 5 with a bracket) + Mothership (lime hull, open iris bay glowing, HP pips) + Carrier. Every threat readable by colour and outline at a glance. Lancer's coral is near the ICBM red but its shape and size are unmistakable.
- S2.5 `build/qa/bestiary.png`: + Orbital Carrier: wide magenta faceted hull, hex pods with HP pips (one broken = dim outline with ember), core glow under a rotating cyan shield. Unmistakably the boss. Core HP pips sit on the hull's top edge (fine).
- S2.4 `build/qa/scoring.png`: PERFECT banner + "CITIES 6 +780 · AMMO 27 +176 · PERFECT +650" line; a Plasma cloud with four "+n" popups and one amber "×4" label; a Rail kill "+49". First pass stacked DOUBLE/TRIPLE/×4 on each other: fixed (newest label per family replaces the older). Points popups still overlap a little in a tight cluster; juice in S4.
- S2.3 `build/qa/bestiary.png`: + grey chevron with a faint curved trail, a shimmering ghost chevron, a cruising green rotor drone and a diving one with a dashed line to Plasma, Flak silo amber with EMP ring and label "EMP 6.0". Every threat distinct by hue + shape.
- S2.2 `build/qa/bestiary.png`: red ICBM arrowhead, amber MIRV tri-cluster inside its split ring, amber warhead fan from a split flash, orange hexagon Bunker and a cracked one with crack lines. All distinct by colour + shape. Silhouettes enlarged once (MIRV cluster 11, hexagon 18). Revisit sizes in S2.7.
- S2.1 `build/qa/midwave.png`: unchanged look; directed wave 1 ICBMs, Flak ring, Plasma cloud, Rail armed. Fine.
- S1.4 `build/qa/midwave.png` (1440x1080): reads as intentional. Navy→indigo sky with sparse twinkling stars, faint horizon glow and floor grid; blue neon ridge with silo mounds; six distinct cyan 3-tier skylines with lit window grids and red antenna beacons; city 5 is dim rubble with embers. ICBMs are red neon arrowheads with fading smoke trails. A magenta/purple Plasma cloud with counter-rotating arcs mid-hold, a cyan Flak ring fading. Silos show ammo racks (Flak 7+7, Plasma 6, Rail 8) and labels; Rail is ARMED with a pulsing bracket. HUD: 7-digit score top-centre, WAVE 1 / 15 top-right; top-left clear. Debt: explosion core is dim in late fade; shockwave/afterglow shaders are S4.
- S1.4 `build/qa/web/smoke.png` (touch 1180x820): playfield now fit and centred with extended terrain at the edges; a Plasma cloud and ICBMs mid-action, one round gone from each battery (3 shots).

## Links
- Netlify site: https://neon-intercept-ncsp16.netlify.app (no deploys until after S5, D024)
- Repo: https://github.com/NCSTATEPACK16/NeonIntercept

## Parking lot (ideas for later sessions; don't build now)
- ENLARGE WINDOW overlay below 568x320 points (DESIGN §1) is not built yet; pick it up with the UI screens (S3/S4).
- Pause button (top-right, PAUSE_RESERVE kept free in the HUD) arrives with the pause menu.

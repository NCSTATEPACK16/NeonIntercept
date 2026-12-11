# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S3 (COMMAND DOCTRINE), 5/6 milestones done
- Turn: 5
- Active milestone: S3.6 Balance pass 1 (draft policy, gauntlet with drafts, tuning, BALANCE.md)
- Last verify: NEON_VERIFY PASS session=S3 gates=G0..G8 skipped=none (tests + gauntlet 20 seeds × 3 skills)
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s3-command-doctrine (cut from origin/main, which has S1+S2 merged; pushed, upstream set)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe)

## Next
1. S3.6 balance: AutoPilot.choose_card/wants_reroll heuristics per skill (stubs return 0/false now), gauntlet with drafts → telemetry, tune WaveDirector/speeds toward DESIGN §17, BALANCE.md before/after. With card-0 picks all three skills won 20/20 (far too easy).
- S3.5 built: `SaveGame` (platform/save_game.gd, pure + path-injected: v1 schema, tmp-write + verify + .bak + rename, v0 migration, newer-version rejection, per-key sanitise, history cap 20, settings, records, Endless unlock, Daily official/practice) and the `SaveStore` autoload (D028; tests + G7 use throwaway save paths). `RunModes` (RUN / ENDLESS / DAILY; daily seed `("NEON-"+date).hash() & 0x7FFFFFFF`). RunController `mode`, `run_finished`; Endless never reaches VICTORY; Daily retry keeps the seed. `ModePanel` (DEPLOY / DAILY STRIKE / ENDLESS buttons on the run-over screen, locked Endless dimmed, non-persistent-storage note), Main.start_mode + _tap hit test. HUD wave text per mode. QA `modes`. Tests: test_save_store.gd, test_modes.gd.
- S3.4 built: RunController DRAFT waits (`pick(i)`, `reroll()`, signals `draft_changed`, `upgrade_picked`; `_open_draft` after TALLY). UI built in code: `UpgradeIcon` (per-tag vector icons, pips, roman), `DraftCard` (320×440), `DraftScreen` (title, 3 cards, REROLL ≥ 88 px, fly-to-strip tween; `hit()` used by Main._tap so taps keep the touch-first rules), `TallyPanel` (staggered count-up), `UpgradeStrip` (under the score). build_scenes adds UpgradeStrip/TallyPanel/DraftScreen to the HUD layer. Main: draft keys 1/2/3/R. BotDriver records `picks` (tick, index | REROLL) and `replay()` re-applies them. Tests: test_run_flow +2 (wave1 → touch card → Wider Warheads live in wave 2 → GAME_OVER; reroll button + keys), test_core_loop picks in DRAFT. Removed `DRAFT_PLACEHOLDER_SECONDS`.
- S3.3 built: `SimCity.shield` (recharged at wave start; `strike_city` absorbs), CIWS `_advance_turrets` + `turret_cooldowns` + `turret_mount(k)`, chain arcs (`ArcRequest` queue → `_resolve_arcs` at tick end, family-wide `_family_enemy_hits`), `direct_hit()`, Proximity Fuzes in `_advance_interceptors` (`_fuze_trips`), EMP Hardening (`apply_emp` → EMP_BLOCKED; drone burst in `_on_kill`), Radar (`SimEnemy.revealed` set at spawn + on apply), Rebuild `rebuilt_tick`. Events SHIELD_ABSORB, CIWS_SHOT, ARC, FUZED, EMP_BLOCKED (`SimEvent.from_pos`). View: domes, rise animation, turrets, tracers, arc bolts, radar dots; `FxLayer.age_scale`. QA `defense`. Tests: test_defense_upgrades.gd (7).
- S3.2 built: `BattleSim.detonate()` (interceptor blast + Cluster Flak bomblets via `scheduled` explosions with `due_tick` + Cryo slow), `rail_sides(n)` (Overcharge: straight middle warhead), `SimEnemy.slow_ticks/slow_mult` (motion dt scaled), event CRYO. View: frost rime on slowed enemies, bomblet tethers, cryo ring pulse; Palette CRYO/SHIELD/ARC/TRACER/RADAR. QA scenario `arsenal`. Tests: test_weapon_upgrades.gd (9).
- S3.1 built: `UpgradeDef` (data/upgrade_def.gd: rarity, max_stacks 0 = ∞, tags, text template, params), 16 defs in `Catalog.upgrades()`; `Modifiers` folds params from `stack_list` (`*_mult` multiply, `*_add` add, others are settings; unknown key → push_error) and builds `effective_weapon()`; `Draft` (sim/draft.gd, own RNG from run seed + salt; rarity 60/30/10, pity, maxed exclusion, Rebuild rule via the `rebuild_cities` param, 1 reroll); `BattleSim.mods/draft/apply_upgrade/refresh_weapons/rebuild_city/open_draft/reroll_draft/pick_draft`. Events UPGRADE_APPLIED, CITY_REBUILT. Tests: test_draft.gd (9), test_modifiers.gd (6).

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- Committing the raw builder output of Main.tscn: Godot 4.7 stamps random `unique_id`s, so every G2 run dirtied the tree. Fixed by stabilising ids in `_save_scene()` (D025).

## Known issues / debt
- Balance (docs/BALANCE.md): no upgrades yet, so far too easy (novice wins 6/10). Ammo binds from W9; W11 costs the veteran 3.2 cities on average (spike line is 3) → re-check after S3 drafts before tuning.
- Pause on FOCUS_OUT is skipped under ?autotest=1 so headless browsers can't freeze the smoke run; APPLICATION_PAUSED always pauses.
- MCP (godot-mcp-runtime) works in the cloud: run_project → simulate_input mouse click → take_screenshot → stop_project all OK; project.godot left clean.

## Visual QA verdicts (latest)
- S3.5 `build/qa/modes.png`: GAME OVER with DEPLOY / DAILY STRIKE / ENDLESS buttons (320×96, ≥ 88 px) centred under the result, ENDLESS dimmed with a lock note until a win, records line (HIGH SCORE / BEST WAVE). Readable; BEST WAVE reads 0 only because the QA run is staged at wave 0.
- S3.4 `build/qa/draft.png`: "CHOOSE AN UPGRADE", three 320×440 cards with grey (Common, "II" + pips 2 of 3), cyan (Uncommon) and red (TRADE-OFF) frames; per-tag icons (flak burst, plasma swirl, economy magazine) read at a glance; real numbers in the text; REROLL (1) · R button; dimmed battlefield behind; HUD strip shows 3 owned upgrade tiles under the score. `build/qa/tally.png`: amber PERFECT banner, CITIES/AMMO/PERFECT/TOTAL lines with right-aligned values and a rule above TOTAL. Both clean; fonts are the fallback until S4's VectorFont.
- S3.3 `build/qa/defense.png`: hex-latticed blue domes on 4 cities read clearly; rebuilt city mid-rise (half-height bright outline, no windows yet) next to rubble; CIWS turret tracer from the x 620 mount to a kill flash; a jagged white arc bolt between two kills with a DOUBLE label; Overwatch radar dotted green predicted paths on 4 ICBMs. Turrets are small (fine for now; S4 polish). First capture caught the rise at 3 ticks (a flat line): rebuild moved earlier.
- S3.2 `build/qa/arsenal.png`: Wider Warheads ×2 + Afterburn Plasma cloud (~221 px) dominates the centre and reads as clearly upgraded; the Flak blast shows its 3 bomblets on a tethered ring; icy hexagonal rime with spokes on the 2 enemies inside cryo reach; 3 white Overcharge trails converge on one target cross. All readable. The overlapping Flak + bomblet cores wash toward white (fine; S4 shaders).
- S2.7 `build/qa/chaos.png` (mid-W12, ~14 threats): a crowded sky of red ICBM arrowheads with long trails, amber MIRV warheads fanning out, an orange Bunker hexagon, cyan Flak and violet Plasma interceptors with their target crosses, a Rail blast low right, two cities as rubble. Every threat reads at a glance by hue + shape; trails dominate over heads in a crowd (heads could grow / trails thin with S4 shaders). First attempt froze after the bot had cleared the sky (frame was all popups); retimed hold 12 s → 12.6 s freeze.
- S2.7 `build/qa/bestiary.png`: unchanged and still good: all 5 regular threats + Lancer + Mothership + Carrier distinct by colour and outline.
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
- Boss stall exploit: with resupply a player can keep a boss alive and farm its minions. Options: boss-launched minions score 0, or an enrage timer (S3/S4).
- HUD: show a RESUPPLY tick on the silo (event exists) with S4 juice.
- ENLARGE WINDOW overlay below 568x320 points (DESIGN §1) is not built yet; pick it up with the UI screens (S3/S4).
- Pause button (top-right, PAUSE_RESERVE kept free in the HUD) arrives with the pause menu.

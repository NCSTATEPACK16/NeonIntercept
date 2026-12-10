# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S2 (THREAT MATRIX), 7/7 milestones done: session complete, awaiting the human checkpoint (merge S1 then S2, D026)
- Turn: 13
- Active milestone: none (S2 done). Next session: S3 COMMAND DOCTRINE (separate /goal)
- Last verify: NEON_VERIFY PASS session=S2 gates=G0..G8 skipped=none (98 tests + gauntlet 10 seeds × 3 skills)
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s2-threat-matrix (pushed, upstream set; cut from s1-first-light, D026)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe)

## Next
1. Human checkpoint after S2 (Bradner Team): play a web build, review docs/BALANCE.md, merge.
2. S3.1 Upgrade framework (Modifiers) + draft generator. First re-run the gauntlet with drafts and re-check the W11 knee (BALANCE.md).
- S2.7 built: boss-wave resupply (`BattleSim._resupply`, 1 round / battery / 4 s while a boss lives, RESUPPLY event, D027) which fixed the W10 Mothership ammo lock (veteran lost 6 cities at W10 on 9/10 seeds → 0). Skills: `BotSkillDef.BatteryChoice` AUTO / SENSIBLE / SPECIALIST + `tracks_hidden`; novice (AUTO, nearest, loses hidden gliders), veteran (SENSIBLE), ace (SPECIALIST); `AutoPilot.pick_battery` / `preferred_kind` / `cluster_size`; boss window now requires damageable from first contact to end of grow (fixed the ace's Plasma deflect stall). Gauntlet: 10 seeds × 3 skills full runs, per-skill summary, ace ≥ novice check, CSV per run. docs/BALANCE.md v0. QA scenario `chaos` (mid-W12, veteran holds 12 s then engages). Tests: tests/unit/test_autopilot_skills.gd (8).
- S2.6 built: `SimLancer` (W5, plates → core, 6 s beam charge), `SimMothership` (W10, bay closed 3.4 / open 1.6 s, launches drones/gliders), boss_for_wave 5/10/15; AutoPilot boss rank + bay window.
- S2.5 built: RunController flow TITLE/WAVE_INTRO/PLAYING/WAVE_CLEAR/TALLY/DRAFT/GAME_OVER/VICTORY; `BossPart` + `SimBoss`; `SimCarrier` (W15, FINALE); HUD banners per state.
- S2.4 built: kill scoring (m, Rail ×1.5, family combo ×k cap 8), automatic wave tally, `RunStats`, HUD count-up, popups and combo labels.
- S2.3 built: `SimGlider` (Bézier + radar cycle), `SimDrone` (band zig-zag, dive, EMP 6 s), EMP view.
- S2.2 built: per-kind enemy classes (`SimMirv`, `SimBunker`), `_split` with distinct targets ≥ 6° apart.
- S2.1 built: WaveDirector, AutoPilot v0, BotDriver (record/replay), G8 gauntlet.

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- Committing the raw builder output of Main.tscn: Godot 4.7 stamps random `unique_id`s, so every G2 run dirtied the tree. Fixed by stabilising ids in `_save_scene()` (D025).

## Known issues / debt
- Balance (docs/BALANCE.md): no upgrades yet, so far too easy (novice wins 6/10). Ammo binds from W9; W11 costs the veteran 3.2 cities on average (spike line is 3) → re-check after S3 drafts before tuning.
- Pause on FOCUS_OUT is skipped under ?autotest=1 so headless browsers can't freeze the smoke run; APPLICATION_PAUSED always pauses.
- MCP (godot-mcp-runtime) works in the cloud: run_project → simulate_input mouse click → take_screenshot → stop_project all OK; project.godot left clean.

## Visual QA verdicts (latest)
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

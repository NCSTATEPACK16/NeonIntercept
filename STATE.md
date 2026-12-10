# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S1 (FIRST LIGHT)
- Turn: 1
- Active milestone: S1.2 (S1.1 done)
- Last verify: NEON_VERIFY PASS session=S1 gates=G0..G7 skipped=none
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s1-first-light (pushed, upstream set)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: Linux x86_64 · Godot 4.7.2.stable.official.ed1daf0bf · node v22.23.5 · Xvfb :99 (llvmpipe)

## Next
1. S1.2: BattleSim core (fixed step, RNG, command/event queues, state_hash), entities, data defs + catalog, unit tests.

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- Committing the raw builder output of Main.tscn: Godot 4.7 stamps random `unique_id`s, so every G2 run dirtied the tree. Fixed by stabilising ids in `_save_scene()` (D025).

## Known issues / debt
- Web smoke at 1180x820: playfield is not yet fit/centred (title sits left of centre). S1.4 owns layout.
- MCP (godot-mcp-runtime) works in the cloud: run_project → simulate_input mouse click → take_screenshot → stop_project all OK; project.godot left clean.

## Visual QA verdicts (latest)
- S1.1 `build/qa/boot.png` (1440x1080): sky gradient #03050D→#0A1030, sparse starfield, neon-tube blue ridge at y≈960–1000, cyan "NEON INTERCEPT" title with "WALKING SKELETON - TAP TO FIRE". Not blank; placeholder look, as expected for the skeleton.
- S1.1 `build/qa/web/smoke.png` (touch 1180x820): same scene in Chromium/WebGL2, three cyan tap rings where the smoke test tapped (3 shots). Content is left-biased because layout isn't fit-and-centred yet (S1.4).

## Links
- Netlify site: https://neon-intercept-ncsp16.netlify.app (no deploys until after S5, D024)
- Repo: https://github.com/NCSTATEPACK16/NeonIntercept

## Parking lot (ideas for later sessions; don't build now)
- none

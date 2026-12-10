# STATE: NEON INTERCEPT
_Rolling handoff note. Rewrite the sections each turn and keep it under 120 lines. History lives in `git log` and `docs/DECISIONS.md`._

## Now
- Session: S1 (not started)
- Turn: 0
- Active milestone: S1.1
- Last verify: never run
- Host: cloud (S1–S4, `NeonIntercept` environment) · Mac (S5)
- Branch: s1-first-light (create from origin/main on turn 1)
- Godot: 4.7.2-stable (cloud setup script pin)
- Machine: (record `uname -sm`, `godot --version`, `node -v` on first turn; S5 adds `xcodebuild -version`)

## Next
1. S1.1: the kit is committed (`S1.0`, `S0.1` on main). Cut the branch, run entry checks, get `bash tools/verify.sh --session S1` green on the starter project.

## Blockers (need Bradner Team)
- none

## Tried (approaches that failed; don't repeat)
- none

## Known issues / debt
- Starter files were run once on real Godot 4.7.2 in the cloud env (planning session, 2026-12-10), as a diagnostic only, nothing fixed:
  `verify --session S1`: G0 G2 G3 G4 G5 G6 PASS · **G1 FAIL** · **G7 FAIL**.
  - G1: on a fresh clone `--import` logs `ERROR: Cannot open file 'res://scenes/Main.tscn'` (the main scene isn't generated until G2). S1.1 decides the fix (e.g. a guard in the import step or a committed generated scene); never allowlist a res:// line.
  - G7: `WARNING: Could not set V-Sync mode ...` from llvmpipe on Xvfb. A benign engine line: allowlist it with a comment (or disable V-Sync for the capture run) and record why.
  - Already fixed for the environment: `tools/web/.gdignore` (Godot was importing Playwright's SVGs and fonts) and an ALSA null device in the setup script (no sound card in the cloud).

## Visual QA verdicts (latest)
- none yet

## Links
- Netlify site: https://neon-intercept-ncsp16.netlify.app (no deploys until after S5, D024)
- Repo: https://github.com/NCSTATEPACK16/NeonIntercept

## Parking lot (ideas for later sessions; don't build now)
- none

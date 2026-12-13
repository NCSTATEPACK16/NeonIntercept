# v3 "score & replay": plan

_Between v2 (docs/V2_PLAN.md) and S5. Built on `claude/wizardly-fermi-7y0rai`, cut from `main` after
PR #5. Milestones are tracked here, not in MILESTONES.json (D042). Every commit passes
`bash tools/verify.sh --session S4` (G0–G8)._

## Why (from the v2 research round)
Arcade games stay replayable through a reason to beat yourself and a reason to come back
tomorrow: a visible score chase (initials tables), risk/reward scoring that pays for nerve, a
daily ritual, and an attract mode that shows off real play. Our sim is deterministic, so a run
replays exactly from its seed plus its command log, with no video and no assets.

## Milestones
- [x] **V3.1 Close-call bonus.** A non-boss kill at y ≥ 860 (the last ~115 px above the city
  bases) scores +50 × m, with no combo multiplier, and counts in `RunStats.close_calls`. The sim
  emits `CLOSE_CALL` after the kill. The view shows one "CLOSE CALL ×n +pts" banner per blast, and the
  top combo arpeggio step plays.
- [x] **V3.2 Daily streak.** Consecutive UTC days with an official Daily Strike (`daily.streak`,
  `daily.best_streak`, `daily.last_official`), shown on the DAILY button (in place of the date), the
  title records line and the run-over flare ("3-DAY STREAK"). It stays alive until a whole UTC day
  is missed.
- [x] **V3.3 Initials top-10.** `leaderboard` (10 rows of {initials, score, wave, mode, utc}) and
  `profile.initials` in the save. A top-10 run goes on the board at game over under the last
  initials, so retrying never loses it. The run-over screen shows "TOP 10 · RANK n" and three
  letter slots (tap the top half for up, the bottom half for down; arrows focus the keyboard, then
  letters type, Backspace steps back, Enter releases). Every change renames the entry and saves.
  The title alternates the logo with a HIGH SCORES board (7 s in, then 6 s of board every 15 s).
  No editor under `?autotest=1`.
- [x] **V3.4 Replays.** `RunController.recorder` (a `ReplayLog`) records every call that changes
  the sim, with its tick: wave starts (plus the score then, as a desync check), draft open, pick,
  reroll and fire commands (targets quantised to 1/8 px before they reach the sim). A new #1 run
  saves its log in the save (`replay`, bounded ints). Every third attract on the title plays it
  back from tick 0 in TITLE ("REPLAY · BEST RUN" and its live score), fast-forwarding 4× through
  empty skies, for up to 75 s. A log that no longer matches the rules is dropped. A determinism
  test replays a played run (taps, armed batteries, reroll, pick, two waves) to the identical
  state hash.

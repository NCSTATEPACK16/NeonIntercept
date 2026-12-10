# Session S2 · THREAT MATRIX: wave director, full enemy arsenal, scoring, 10-wave run
Covers original **M3**, plus scoring and combos, the run structure, the boss, and the AutoPilot bot that later sessions use for stress, balance and attract mode.
**Turn cap: 50** · Requires: S1 done · Gates required: **G0–G8** (G8 gauntlet is new and is introduced by S2.1)

## Paste into Claude Code (fresh session, auto mode on)
```
/goal Complete Session S2 of NEON INTERCEPT by following sessions/S2_THREAT_MATRIX.md together with CLAUDE.md, STATE.md and MILESTONES.json. The goal is met only when the latest turn contains the raw tool output of these three commands, run in this order after the final commit: (1) `bash tools/verify.sh --session S2`, whose last line starts with `NEON_VERIFY PASS session=S2`; (2) `python3 tools/milestones.py S2`, which prints `S2 6/6 done`; (3) `git status --porcelain`, which prints nothing. A summary or claim without that raw output does not count. Constraints throughout: sim/ stays pure and deterministic, no hand-edited .tscn files, no image/audio/font/model files or addons added, no git push, no production deploy. If a turn prints `NEON_BLOCKED:` the goal is impossible. Alternatively the goal ends when the Turn Report shows Turn 50/50.
```

## Before you start
Confirm `python3 tools/milestones.py S1` shows `S1 6/6 done` and `bash tools/verify.sh --session S1` passes. If not, fix S1 first and record it in STATE.md. Read DESIGN §6–§8 and §17.

---

### S2.1 · WaveDirector + AutoPilot v0 + gauntlet gate (introduces G8)
- `sim/wave_director.gd`: `(run_seed, wave, modifiers) -> WaveDef` with the budget `B(w)=8+4w`, costs, unlock schedule, salvo pacing, final push, speed scaling (DESIGN §7). Pure and deterministic.
- `sim/autopilot.gd` (`AutoPilot`): reads sim state and issues `FireCommand`s with reaction delay, aim noise (from its own seeded RNG) and lead prediction (solve for interceptor arrival = enemy position). v0 can be "veteran-ish"; skills come in S2.6.
- `tests/gauntlet/test_gauntlet.gd`: for N seeds (`--seeds=N`, default 10 in S2) run waves 1→3 at sim speed with the bot. Assert no errors, termination within the tick limit, and **replay determinism** (re-run each seed from its recorded commands and require an equal `state_hash()`). Write `build/telemetry/gauntlet.csv`.
- **Tests (unit):** budget per wave, unlock schedule, the same seed gives an identical spawn list (compare serialised WaveDef), a different seed differs, wave-clear detection.

### S2.2 · MIRV Splitter + Bunker Buster
- MIRV splits at its jittered split line into 3 children aimed at **3 distinct targets** with diverging headings. It emits `MIRV_SPLIT` (the chime hook). A pre-split kill means no children.
- Bunker Buster: `hp=2`, wobble, cracked state after the first hit.
- View: amber tri-cluster plus split flash; orange plated hexagon with cracks.
- **Tests:** split happens within ±1 tick of crossing the split line, and child y is within ±2 px of it · 3 children with distinct targets and pairwise heading difference > 5° · pre-split kill → 0 children · Bunker: one Flak explosion → hp 1 and alive; a second explosion instance → destroyed; one Plasma → destroyed; one Twin-Rail salvo → destroyed; the same Flak instance overlapping for many ticks still deals only 1.

### S2.3 · Stealth Glider + EMP Drone
- Glider: Bézier glide and the radar cycle (visible 1.4 s / hidden 1.0 s, shimmer in the last 0.2 s). It's **always collidable**. The sim exposes `is_visible` for the view.
- Drone: side entry in the EMP band, sine zig-zag, dive trigger on alignment (|dx| < 24 to a live, non-disabled battery), 6.0 s disable on arrival, exit if there's no target.
- View: grey chevron with shimmer; green diamond with rotor arcs; amber sparking silo with a countdown ring.
- **Tests:** visibility schedule at sampled ticks; a hidden glider still dies inside a blast · drone y stays inside the band until it dives · dive triggers only when aligned · arrival disables for 360 ticks (±1), then auto-restores · AUTO skips the disabled battery · a drone killed mid-dive disables nothing.

### S2.4 · Scoring, combos, wave tally
- Points table, wave multiplier, Twin-Rail ×1.5, family combos (k-th kill ×k, cap ×8), and the tally (cities, unused ammo, PERFECT). Emit events for popups. Keep stats for the review screen.
- HUD: score count-up, combo popup text (basic; it gets juiced in S4).
- **Tests:** exact scores for ≥ 5 scripted scenarios (single kill at wave 3; triple combo; Twin-Rail double kill; tally with 4 cities and 7 unused ammo; PERFECT).

### S2.5 · 10-wave run + Orbital Carrier
- RunController flow: `WAVE_INTRO → COMBAT → WAVE_CLEAR → TALLY → (DRAFT placeholder: auto-continue) → next`; wave 10 = Carrier + escorts. `VICTORY` after the core kill and wave clear. `GAME_OVER` path unchanged. Emit a `FINALE` event on the deciding kill (the slow-mo presentation comes in S4).
- Carrier: 3 pods (hp 2 each) → core shield drops → core hp 6. Launches a MIRV or 2 drones every 4–6 s. Bounces at the edges.
- **Tests:** pods are required before the core takes damage · launch cadence within range · victory transition · a full 10-wave run with the bot completes on at least one seed (it doesn't need to win) · WebHooks states (`PLAYING`, `VICTORY`, `GAME_OVER`).

### S2.6 · AutoPilot skills, telemetry, bestiary look
- Skill presets **novice / veteran / ace** (DESIGN §17), with battery-choice heuristics (Plasma for clusters, Rail for armour/stealth, Flak otherwise).
- Gauntlet runs full 10-wave runs (10 seeds × 3 skills in S2) → `build/telemetry/gauntlet.csv` (seed, skill, wave reached, cities lost per wave, score, victory).
- `docs/BALANCE.md` v0: a telemetry table and notes. **Don't tune hard yet** (upgrades change everything in S3); only fix obvious spikes.
- **Capture scenario `bestiary`:** all 5 enemies + Carrier on screen with trails, and a mid-wave-8 chaos frame. Read the frames. Is every threat readable at a glance? Iterate on silhouettes and colours until yes.
- Session close: if Netlify is linked, `netlify deploy --dir build/web --message "S2 draft"` (draft only) and put the URL in STATE.md.

---

## Out of scope for S2
Upgrades and the draft (S3), shaders and audio (S4), menus (S5).

## Human checkpoint after S2 (John)
Play the draft deploy through a few waves. Check: can you tell the threats apart instantly? Does wave 5+ feel tense rather than unfair? Does the Carrier fight feel like a climax?

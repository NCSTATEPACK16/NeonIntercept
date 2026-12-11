# BALANCE: telemetry v1 (S3.6, balance pass 1)

_Source: the G8 gauntlet, `build/telemetry/gauntlet.csv`, which every `verify.sh --session S3` regenerates.
20 seeds (1000–1019) × 3 skills, full 15-wave runs **with drafts** (AutoPilot draft policy, D031).
Run `python3 tools/balance_report.py` to rebuild the tables below from the CSV.
Negative "cities lost" means Rebuild City put back more cities than the wave destroyed._

## Result: after the pass (B(w) = 14 + 10w, speed ×(2.6 + 0.10·(w−1)))

| Bot | Median wave | Mean wave | Wins | Median score | Accuracy | Shots / run |
|---|---|---|---|---|---|---|
| Novice | 6.5 | 7.5 | 2/20 (10 %) | 17,662 | 0.80 | 225 |
| Veteran | 11 | 10.3 | 3/20 (15 %) | 59,025 | 0.86 | 366 |
| Ace | win | 13.6 | 15/20 (75 %) | 113,736 | 0.83 | 506 |

| §17 target | Result | |
|---|---|---|
| Novice median game over W4–7 | W6.5 | ✅ |
| Veteran median W10–13 | W11 | ✅ |
| Veteran wins 10–30 % | 15 % | ✅ |
| Ace wins 60–85 % | 75 % | ✅ |
| No wave costs the Veteran > 3 cities on average | worst W11 = 2.7 | ✅ |

Cities lost per wave (mean over the runs that fought that wave):

| Wave | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Novice | 0.2 | 0.9 | 1.4 | 1.4 | -0.3 | 1.6 | 0.7 | 1.1 | 0.2 | -0.5 | 1.0 | -0.2 | 1.5 | 0.0 | 0.0 |
| Veteran | 0.0 | 0.1 | 0.5 | 0.8 | -0.2 | 1.1 | 0.6 | 1.5 | 0.6 | -0.7 | 2.7 | 0.3 | 1.0 | -0.3 | 0.0 |
| Ace | 0.0 | 0.0 | 0.5 | 0.6 | -0.1 | 0.6 | 0.7 | 0.1 | 0.4 | -0.2 | 0.8 | 0.8 | -0.1 | 0.6 | 0.0 |

Spike check (Veteran > 3 cities in one wave): none.

Most-drafted cards: Novice: rebuild_city 49, wide_warheads 17, hot_propellant 15 · Veteran:
rebuild_city 63, wide_warheads 43, deep_magazines 42 · Ace: rebuild_city 68, deep_magazines 46,
wide_warheads 44, ciws_turret 27, chain_arcs 20.

**Robustness** (the same numbers on other seed sets, 20 seeds each):

| Seeds | Novice median / wins | Veteran median / wins | Ace wins |
|---|---|---|---|
| 1000–1019 (G8) | 6.5 / 10 % | 11 / 15 % | 75 % |
| 1020–1039 | 6 / 5 % | 11.5 / 25 % | 85 % |
| 1040–1059 | 7 / 0 % | 8.5 / 10 % | 60 % |
| 1060–1079 | 6 / 10 % | 11 / 25 % | 65 % |
| **All 80** | **W6–7 / 6 %** | **W8.5–11.5 / 19 %** | **71 %** |

## Before: the S2 wave numbers with drafting bots (B(w) = 8 + 4w, speed ×(1 + 0.06·(w−1)))

| Bot | Median wave | Mean wave | Wins | Median score | Accuracy | Shots / run |
|---|---|---|---|---|---|---|
| Novice | win | 15.0 | 20/20 (100 %) | 104,032 | 0.88 | 309 |
| Veteran | win | 15.0 | 20/20 (100 %) | 114,864 | 0.91 | 290 |
| Ace | win | 15.0 | 20/20 (100 %) | 110,038 | 0.92 | 287 |

| Wave | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Novice | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 | 0.0 | 0.0 | 0.0 | 0.2 | 0.2 | 0.0 | 0.2 | 0.0 |
| Veteran | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| Ace | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |

Drafts turned a run the S2 bots already mostly won (S2.7: Novice 6/10) into a walk:
Deep Magazines + Wider Warheads (every scoring bot's first picks) erased the W9/W11 ammo knee.

## The sweep (how the numbers were found)

12–20 seeds per point, from parallel copies of the project, changing only `Catalog` constants.

| Change | Novice | Veteran | Ace | Lesson |
|---|---|---|---|---|
| Speed ×2–3 only (budget unchanged) | 92 % wins | 100 % | 100 % | Speed alone doesn't bite: the blasts are big next to the aim noise and ammo isn't short |
| Budget 10 + 7w | 58 % | 100 % | 100 % | Volume bites, but the same for every skill |
| Budget 10 + 14w | median W7 | 25 % wins | 25 % | Ammo-bound: every bot runs dry, then the final push lands unopposed; **Ace = Veteran** |
| Ace with the Veteran's battery choice and drafts | – | 50 % | 50 % | Faster reaction and better aim alone gave the Ace nothing |
| + skill-specific drafting (D031) | 38 % | 19 % | 81 % | Drafting is the skill lever that shows: the Ace's CIWS / arcs / shields picks win runs |
| + budget 20 + 9w, speed ×(2.6 + 0.07·(w−1)) | median W6 | 10 % | 90 % | Novice on target; the Ace too strong |
| budget 14 + 10w, speed ×(2.6 + 0.10·(w−1)) | median W6.5 | 15 % | 75 % | **Chosen** (steadiest across 80 seeds) |
| budget 12 + 10w, speed ×(2.4 + 0.11·(w−1)) | median W7 | 15 % | 65 % | Also in range, but the Novice and Ace sat at the edges |

A first-four-picks correlation over all sweep runs (win rate of runs that drafted the card early):
CIWS 97 % · Radar 71 % · Chain Arcs 59 % · Deep Magazines 57 % · EMP Hardening 55 % · Wider
Warheads 53 % … Rail Overcharge 14 % · Cryo 11 % · Proximity Fuzes 6 % · Rebuild 4 %. (Rebuild is
offered when a run is already losing, so its number is biased.)

## Notes for the S3 checkpoint and later passes

- **Human check needed.** The bots now face 156 px/s ICBMs in W1 (about 7 s from spawn to the
  ground) and 24 threat points. Bots don't feel pace. Play W1–3 on the iPad: if it's too
  frantic for a first wave, lower `SPEED_SCALE_BASE` and raise `SPEED_SCALE_PER_WAVE`. Keep the
  W6–W12 speeds, which do the work for §17.
- **Ammo still decides waves.** Most losses come after the batteries run dry and the final push
  lands. The ammo-free systems (CIWS, arcs, shields) are therefore strong, CIWS above all
  (97 % when drafted early). §17 forbids nerfing upgrades to hit targets, so leave it unless
  humans agree it's mandatory.
- **W11 (first full wave after the Mothership)** is still the Veteran's worst (2.7 cities,
  below the line of 3). It is the first place to soften if a later pass needs room.
- **Skill gap = drafts plus battery use.** With identical strategy, the Ace's 0.12 s / 4 px did
  not beat the Veteran's 0.25 s / 10 px. Outcomes are ammo-bound, so shot economy beats
  reaction. If S4/S5 changes blast sizes or ammo, re-run this pass.
- **Rebuild City is every bot's top pick by count**, because it's offered (often in slot 1) whenever
  cities are down, and it keeps losing runs alive one wave at a time. Fine for now. It is also why
  the Novice's median is W6–7, not W4–5.
- **Boss stall exploit** (S2.7) is still parked in STATE.md.

## History

- **S2.7 (telemetry v0, no upgrades, 10 seeds):** Novice 6/10 wins, Veteran 8/10, Ace 8/10.
  Fixed the W10 Mothership ammo lock (boss-wave resupply, D027) and the Ace's boss-window stall.

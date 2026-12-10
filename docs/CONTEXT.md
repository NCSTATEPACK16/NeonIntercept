# CONTEXT: domain glossary
_Shared vocabulary for code, tests, docs and Turn Reports. Use these words exactly. Numbers live in `DESIGN.md`; reasons live in `DECISIONS.md`._

## Game
| Term | Meaning | Not to be confused with |
|---|---|---|
| **Battery** | One of the 3 player launchers (Flak, Plasma, Rail), with its silo, ammo and cooldown | *Silo* = its drawn building |
| **AUTO / armed** | AUTO: the sim picks the nearest *ready* battery by \|dx\|. Armed: the player has selected one battery for manual shots; it falls back to AUTO when not ready | |
| **Ready** | Has ammo, is off cooldown, isn't EMP-disabled and isn't offline | |
| **Offline** | A battery hit by a warhead: dead for the rest of the wave, rebuilt next wave | *EMP-disabled*: 6 s, keeps its ammo |
| **Interceptor** | A player projectile flying to a tap point | *Warhead*: an enemy projectile |
| **Explosion instance** | One blast with its own `id`, `damage` and `hit_set`. Damages each enemy at most once | |
| **Family** | Explosion instances that count as one combo chain (Rail pair, Cluster bomblets, Chain arcs) | |
| **Combo** | The k-th kill within one family scores ×k (cap ×8) | |
| **Wave / budget** | A wave spends threat budget `B(w)` on enemies. Boss waves spend 60 % on escorts | |
| **Salvo / final push** | A spawn group of 2–5 / the last 20 % of the budget, after a lull | |
| **Run** | 15 waves from W1 to the W15 Carrier finale (Victory) or Game Over | *Endless*: waves 16+, score only |
| **Mini-boss / boss** | Siege Lancer (W5) and Swarm Mothership (W10) / Orbital Carrier (W15) | |
| **Plate / pod / bay** | Lancer armour that must break in order / Carrier shield generators / the Mothership weak point that's damageable only while open | |
| **Tally / draft** | The end-of-wave score count / the choice of 1 of 3 upgrade cards | |
| **Upgrade / Modifiers** | An `UpgradeDef` the player owns / the single aggregate every system reads. Gameplay never checks upgrade ids | |
| **Daily Strike** | A run seeded by the UTC date; the first completed attempt is official | |
| **Finale** | Slow-mo + zoom on the deciding Carrier kill | *Mini-boss kill*: hit-stop + shake only |

## Process
| Term | Meaning |
|---|---|
| **Session (S1–S5)** | One `/goal` loop with its own file in `sessions/`, its own branch and a turn cap |
| **Milestone (S#.n)** | One deliverable slice. Changes status only through `tools/milestones.py` |
| **Gate (G0–G9)** | One check in `tools/verify.sh`. **Green** means the last line is `NEON_VERIFY PASS …` |
| **Turn Report** | The block that ends every turn (CLAUDE.md) |
| **Proof commands** | The raw outputs the `/goal` evaluator needs: verify PASS, milestone count, clean tree, nothing unpushed |
| **NEON_BLOCKED** | Printed when only Bradner Team can unblock. Ends the loop |
| **Human checkpoint** | Bradner Team reviews and merges the session branch, then plays a local web build served from the Mac |
| **Cloud host / Mac host** | Where a session runs (D015): S1–S4 cloud, S5 Mac |
| **Final deploy** | The one Netlify deploy (draft check, then `--prod`), done with Bradner Team after S5 (D024). Loops never deploy |

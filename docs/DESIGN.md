# NEON INTERCEPT — Game Design Spec (v1)

**Store name:** Neon Intercept · **Subtitle:** Arcade Missile Defense (App Store limits: 30 characters each).
Never use "Missile Command" (an Atari trademark) in the name, subtitle, keywords or screenshots.

Source of truth for mechanics and numbers. Code reads numbers from `res://data/catalog.gd`, which mirrors the tables here. Every number is a **starting value**: tuning is allowed (S3.6, S5.5), but update this file in the same commit and say why in `docs/DECISIONS.md`.

---

## 0. Pitch & pillars

A neon-vector arcade missile-defense game for iPad, iPhone and the browser, in the spirit of the 1980 classic. You defend six cities with three specialised batteries. Between waves you draft upgrades that turn your defence into a machine of chain lightning, plasma clouds and point-defence turrets.

1. **Readable chaos.** Every threat has a distinct silhouette, colour, trail and sound. You can read the sky at a glance, even at wave 15.
2. **Every tap matters.** The interception math is exact and deterministic. Skill means prediction and choosing the right battery, not luck.
3. **Builds, not stats.** Upgrades change how you play (arcs, clouds, turrets, shields), and synergies are visible.
4. **Feels expensive, costs nothing.** No asset files. Everything is drawn from code or synthesised, and it still looks and sounds premium.
5. **Touch-native.** Designed for fingers on an iPad first (and an iPhone), with mouse and keyboard as equals on the web.

## 1. Platforms & presentation

| Item | Spec |
|---|---|
| Engine | Godot **4.7.x stable**, typed GDScript, renderer **GL Compatibility** everywhere |
| Web | Netlify, **single-threaded** export (no COOP/COEP dependency, best Safari/iPad behaviour), wasm32 |
| iPad + iPhone | Godot iOS export → Xcode project → simulator / device / TestFlight. **Universal** device family (iPhone + iPad, D019). Same playfield on both; landscape-locked on iPhone |
| Logical playfield | **1440 × 1080** (4:3). `stretch_mode=canvas_items`, `aspect=expand` |
| Any window size | iPadOS 26 can resize any app window, and browsers resize too. The playfield is always fit and centred. Extra width shows extended terrain and skyline; extra height shows more sky (spawns still start at the playfield top). On a ~19.5:9 iPhone in landscape the fit is height-limited, so extra width shows extended terrain. If the window drops below **568 × 320 points** (CSS px on web; iPhone SE landscape is the floor), pause and show **ENLARGE WINDOW** |
| Safe areas | HUD anchors inside `DisplayServer.get_display_safe_area()` mapped to canvas. Keep the **top-left 120 × 80** free of interactive UI (iPad window controls) |
| Orientation | iPad/web: landscape preferred, portrait-ish windows must still work (letterboxed). iPhone: landscape only (both directions) |
| Touch targets | ≥ 88 logical px **and** ≥ 44 pt physical. On phones the HUD, cards and menus scale up by physical size to keep this |
| Frame rate | 60 fps target. The sim runs a fixed 60 Hz step regardless of render rate |

## 2. Controls

| Action | Touch (iPad / mobile web) | Mouse + keyboard |
|---|---|---|
| Fire | Tap the sky. Each finger fires independently (multi-touch) | Left click |
| Battery choice | Default **AUTO**: the nearest *ready* battery by horizontal distance (tie → more ammo). Tap a silo to **arm** it (glowing bracket). Tap it again to return to AUTO | `1` `2` `3` arm Flak / Plasma / Rail. `Q` returns to AUTO |
| Pause | Pause button (top-right) | `Esc` / `P` |
| Draft cards | Tap a card | Click, or `1` `2` `3` |
| Reroll | Reroll button | `R` |

- Fire triggers on **press**, so there's no release latency. The interceptor flies to the exact tap point.
- With the selected battery not ready (cooldown, empty, EMP'd, offline), a manual shot falls back to AUTO, and the armed silo flashes amber.
- With no battery ready, play a soft "dry click" and show a red pip burst on the empty silos.
- Input routing: `InputEventScreenTouch` (pressed, any index) fires. `InputEventMouseButton` fires only when `event.device != InputEvent.DEVICE_ID_EMULATION` and no touch arrived in the last 600 ms (browsers can synthesise clicks after taps), so a touch never fires twice. Controls still receive emulated mouse events.

## 3. Playfield layout (logical px)

- Sky: y 0–960. Enemy spawn line y = −20 (x uniform in 40–1400).
- Terrain ridge: a polyline with its top at about y 960–1000. Ground baseline y = 1080.
- Batteries (silo top centre): **Flak x=140**, **Plasma x=720**, **Rail x=1300**, launch point y = 950.
- Cities (centre): **300, 420, 540** and **900, 1020, 1140**, base y = 975. Each city has a unique procedural skyline (seeded).
- MIRV split line: y = **486** (45 % of height) ± 43 px jitter per missile.
- EMP drone band: y **130–325** (12–30 %).
- CIWS turret mounts (upgrade): x 620 and 820 on the ridge.

## 4. Batteries

| | Rapid Flak (left, `1`) | Plasma Nova (centre, `2`) | Twin-Rail (right, `3`) |
|---|---|---|---|
| Ammo per wave | 14 | 6 | 8 salvos |
| Cooldown | 0.22 s | 1.10 s | 0.55 s |
| Interceptor speed | 1500 px/s | 560 px/s | 1150 px/s |
| Blast radius (max) | 64 | 118 | 40 (×2) |
| Explosion lifecycle | grow 0.25 · hold 0.15 · fade 0.35 s | grow 0.30 · **hold 1.40 (lingering cloud)** · fade 0.40 s | grow 0.18 · hold 0.10 · fade 0.25 s |
| Damage per explosion instance | 1 | 2 | 1 per warhead (2 instances) |
| Special | Spammable, forgiving | Cloud damages anything that enters it during hold | Two warheads launch at ±14° and converge exactly on the target. Kills score **×1.5** |

- Flight: straight line at constant speed. Twin-Rail warheads follow mirrored quadratic Béziers (control point offset ±18 % of distance, perpendicular) with **identical flight time**, so they arrive at the same point in the same tick.
- Radius curve: `r(t) = R·easeOutCubic(t/grow)` during grow, `R` during hold, `R·(1−easeInQuad((t−grow−hold)/fade))` during fade.
- A **battery hit** by a warhead goes **offline for the rest of the wave** (remaining ammo lost) and is rebuilt at the next wave start (classic rule).
- **EMP disable** (drone) lasts **6.0 s**. The battery keeps its ammo and is shown with a sparking amber silo and a countdown ring.
- **Boss-wave resupply** (D027): while a boss is alive, every online battery regains **1 round** (Twin-Rail: 1 salvo) every **4.0 s**, never above its per-wave load. Offline batteries get nothing. Emits `RESUPPLY`.

## 5. Damage model (exact)

- Every explosion is an *instance* with `id`, `family_id`, `damage`, `owner_battery` and a `hit_set` of enemy ids.
- An enemy is hit when `distance(enemy.pos, explosion.pos) ≤ explosion.radius_now + enemy.radius`. **One instance damages a given enemy at most once.** That includes the Plasma cloud, which damages each enemy once when it enters.
- `enemy.hp -= damage` (Bunker Buster armour is just `hp = 2`). At `hp ≤ 0` the enemy is destroyed, the kill is credited to the explosion's `family_id`, and an enemy-death flash spawns (no damage).
- Families: chain arcs, Cluster Flak bomblets and Twin-Rail's pair share the parent's `family_id` (this matters for combos).
- **Bosses** are made of parts (plates, pods, core, bay). Each instance damages a given *part* at most once. An instance that touches a part while it is immune (shielded core, closed bay, a plate out of order) spends its one hit on that part, so a lingering Plasma cloud can't wait out a shield. Breaking a part scores its points like a kill (multipliers and combo included). Boss speeds don't scale with the wave.
- Collision is circle math inside the sim. **No Area2D or physics bodies for gameplay.**

## 6. Enemies

Table speeds are base values. In a run they scale `×(2.6 + 0.10·(wave−1))` (W1 ×2.6, W15 ×4.0), capped ×6.0 (endless). S3.6 balance, D029: the S2 values (×(1 + 0.06·(wave−1)), cap ×1.8) left every bot winning every run once drafts existed.

| Enemy | Unlock | HP | Radius | Speed | Path | Targets | Points | Read |
|---|---|---|---|---|---|---|---|---|
| Standard ICBM | W1 | 1 | 6 | 60 | Straight | City 70 % / battery 30 % | 25 | Red arrowhead, red smoke trail |
| MIRV Splitter | W2 | 1 | 8 | 52 | Straight. **Splits at the split line** into 3 warheads (speed ×1.25) aimed at **3 distinct targets**, headings diverging | Any | 75 pre-split, 25 per child | Amber tri-cluster, split chime + flash |
| EMP Drone | W3 | 1 | 10 | 120 horizontal | Enters from a side in the EMP band. Sine zig-zag (amplitude 40 px, period 1.6 s). When \|dx\| < 24 px to a live, non-disabled battery, **dives** at 260 px/s | Batteries only | 80 | Green diamond with rotor arcs, electric buzz. Reaching a silo → 6 s disable, drone consumed. Exits the far side if there's no valid target |
| Stealth Glider | W4 | 1 | 7 | 70 | Quadratic Bézier glide (lateral control offset 15–30 % of width) | City | 60 | Grey chevron. Radar cycle: **visible 1.4 s / hidden 1.0 s** (hidden means not drawn, except a faint shimmer in the last 0.2 s). **Always collidable** |
| Bunker Buster | W5 | **2** | 11 | 38 | Straight with a slow ±6 px wobble | Battery 60 % / city 40 % | 100 | Orange armoured hexagon. Cracked plates after the first hit. Heavy thud |
| Siege Lancer (mini-boss) | W5 | Front plate 3 → flank plates 2 + 2 → core 4 | core 22 | 18 descending | Descends from the top centre and holds at y≈420 | One living city per charge (seeded) | Plate 300, core 1500 | Coral faceted lance. Plates must break in order: front first, then both flanks; the core is immune until all plates are gone. **Beam:** charges for 6.0 s (a charge line is drawn to the target city); **any damage during a charge resets it**; a completed charge destroys that city (a shield absorbs it like a warhead). Plates crack off with sparks |
| Swarm Mothership (mini-boss) | W10 | Core 8 | bay 26 | 26 horizontal | Crosses the top (y≈140), bounces at the edges | Launches 3 EMP drones or 2 Stealth Gliders (alternating) per bay cycle | 3000 | Acid-lime wide hull with an iris bay. **Bay cycle:** closed 3.4 s, open 1.6 s (5.0 s period); it launches as the bay opens. The core takes damage **only while the bay is open** (1 per explosion instance, as usual) |
| Orbital Carrier (boss) | W15 | 3 pods × 2 + core 6 | — | 30 horizontal | Crosses the top (y≈90), bounces at the edges | Launches 1 MIRV or 2 EMP drones every 4–6 s | Pod 500, core 2500 | Magenta polygonal hull. The core is shielded until all pods are destroyed. Core kill triggers the finale |

**Boss geometry (S2.5 starting values).** Bosses enter from y −90 at 60 px/s to their working line. Orbital Carrier: hull half-width 130 (it bounces when the hull touches an edge), pods (radius 16) at (−72, 22), (0, 22), (72, 22) from the core (radius 24); launches are a MIRV or 2 drones with equal chance. Launched drones drop into the EMP band 40 px either side of the boss and fly outwards.

**Impacts.** A warhead reaching its target point detonates (red, radius 48, harmless to other enemies). On a city: a shield absorbs it if one is up, otherwise the city is **destroyed**. On a battery: offline for the wave. On an already-destroyed target: crater only.

## 7. Waves & run structure

- **Run = 15 waves** (D020). Flow per wave: `WAVE_INTRO (1.5 s) → COMBAT → WAVE_CLEAR → TALLY → DRAFT` (waves 1–14) → next wave. Wave 15 ends in **VICTORY**. Timings: WAVE_CLEAR banner 1.0 s, TALLY 2.0 s (the tally lines count up in turn, 0.35 s each, 0.3 s apart). DRAFT waits for the player's pick (S3.4). Shots are refused during TALLY and DRAFT. The wave (and the battery reload) starts when COMBAT starts.
- **Boss slots:** W5 Siege Lancer, W10 Swarm Mothership, W15 Orbital Carrier. On a boss wave the escorts use **60 %** of `B(w)`, and the wave is clear only after the boss dies.
- **Game over** when all 6 cities are destroyed (batteries alone don't keep you alive).
- **Threat budget** `B(w) = 14 + 10w` (W1 = 24 … W15 = 164; boss waves use 60 % of it for escorts; S3.6 balance, D030, was `8 + 4w`). Costs: ICBM 1, MIRV 3, EMP 2, Stealth 2, Bunker 3. At least 50 % of the budget is ICBMs in waves 2–4.
- **Pacing:** salvos of 2–5 spawns. The gap between salvos goes `3.0 s → 1.4 s` linearly from W1 to W15. The last 20 % of the budget lands as one "final push" salvo. A short lull (≥2 s) precedes it.
- **Mix (S2.1 starting values):** the director first buys an ICBM floor (50 % of the escort budget in waves 1–4, 30 % from wave 5), then spends the rest by weighted picks among affordable unlocked enemies: ICBM 4.0, MIRV 1.6, EMP 1.4, Stealth 1.4, Bunker 1.2. The spawn order is shuffled. Salvo spawns are 0.35 s apart; the final push's are 0.25 s apart, after a lull of the salvo gap + 2.0 s. The first salvo starts 0.5 s into the wave. Bunker Buster wobble period: 2.4 s.
- A wave is clear when everything has spawned and no enemies or interceptors remain.
- **WaveDirector** turns `(run_seed, wave, modifiers)` into a `WaveDef` (spawn list with tick, type, x, target). It's fully deterministic: the same seed gives the same list.
- **Endless** (unlocked by the first victory): waves 16+ continue `B(w)` and speed scaling. Bosses repeat on the same 15-wave pattern (wave mod 15 = 5 → Lancer, 10 → Mothership, 0 → Carrier) with boss HP ×(1 + 0.5·cycle), where cycle = ⌊(wave−1)/15⌋. Score is the only goal.
- **Daily Strike:** seed = `hash("NEON-" + YYYY-MM-DD UTC) & 0x7FFFFFFF` (kept positive; a retry replays the same seed as practice). Waves *and* draft offers are seeded, so everyone faces the same run. The first completed attempt of the day is "official" and recorded. Later attempts are practice.

## 8. Scoring & combos

- Base points per kill: see §6. Wave multiplier `m = 1 + 0.1·(wave−1)`.
- Twin-Rail kills ×1.5 (×2.0 with Overcharge).
- **Close call (v3, D042):** a non-boss kill at y ≥ 860 adds +50 × m (no combo multiplier). Popup "CLOSE CALL" (one banner per blast, totalled).
- **Combo:** within one explosion family, the *k*-th kill scores ×*k* (cap ×8). Popups: DOUBLE, TRIPLE, then ×4 to ×8, in the vector font, scaled by *k*.
- **Wave tally:** surviving city 100·m, unused ammo 5·m each, **PERFECT** (no city or battery hit) +500·m. "Hit" means a city destroyed or a battery knocked offline this wave; an EMP disable is not a hit. Kill points round once per kill; each tally line rounds once. The tally is added when the wave clears.
- Stats tracked: shots, hits, accuracy, intercepts by battery, best combo, cities saved. A shot (a Twin-Rail salvo counts as one) is a hit when its blast damaged at least one enemy. These appear on the Game Over / Victory review.

## 9. Roguelite upgrade draft

**Rules.** After the tally on waves 1–14, offer **3 distinct cards**. Rarity roll per slot: Common 60 / Uncommon 30 / Rare 10. **Pity:** if the last 3 drafts showed no Rare, slot 3 is Rare. Maxed upgrades are excluded. **Rebuild City** only appears when a city is down; it takes slot 1 with 50 % chance when ≥ 2 cities are down. **1 reroll per run.** In Daily Strike the offers come from the daily seed.

**Implementation.** `UpgradeDef` (id, name, rarity, max_stacks, tags, text template, params) feeds a single `Modifiers` aggregate that the sim reads. Gameplay code never checks upgrade ids directly.

**Draft & aggregate details (S3.1).** Stacking: `×` effects multiply per stack, `+` effects add, everything else is a setting. Effective ammo = round((base + bonus) × ammo multiplier), at least 1 (Overclock Flak: 14 → 11). If the rolled rarity has nothing left to offer, the slot falls back Common → Uncommon → Rare (wrapping). The pity counter counts drafts, not rerolls; a reroll re-deals with the pity state the draft opened with. Rebuild City restores the lowest-index destroyed city. The draft draws from its own RNG (run seed + salt), so battles never shift the offers. Overcharge's third warhead flies the straight middle line with the same flight time. Cluster Flak bomblets sit at 120° steps starting straight up, use the Flak lifecycle, and come only from Flak interceptor blasts. Cryo Shells trigger on every interceptor detonation, measure centre distance ≤ 1.5 × that blast's radius, slow movement only (not timers), skip bosses, and a new hit restarts the 2 s. Defensive systems (S3.3): a shield charge also absorbs the Lancer beam, and an absorbed hit doesn't break PERFECT; shields recharge to the stack count on every living city at wave start. CIWS turret 1 sits at x 620, turret 2 at x 820 (mount y 962); each shoots the nearest non-boss threat below y 840 within 260 px, the first shot as soon as one is in reach. An arc's "unhit" enemy is one no instance of the killing family has damaged this wave; arcs never target bosses and resolve at the end of the tick. Proximity Fuzes also trip on unbroken boss parts. The EMP-hardened drone burst (grow 0.18 · hold 0.10 · fade 0.30 s) joins the killer's family.

| id | Name | Rarity | Max | Effect (per stack) |
|---|---|---|---|---|
| wide_warheads | Wider Warheads | Common | 3 | Blast radius ×1.25 (all batteries, multiplicative) |
| rapid_loaders | Rapid Loaders | Common | 3 | Cooldowns ×0.80 |
| deep_magazines | Deep Magazines | Common | 3 | +3 ammo per battery per wave (Rail: +2 salvos) |
| hot_propellant | Hot Propellant | Common | 3 | Interceptor speed ×1.25 |
| rebuild_city | Rebuild City | Common | ∞ | Restore one destroyed city now (rise animation) |
| city_shields | City Energy Shields | Uncommon | 2 | Each living city gets a shield absorbing 1 hit (2 at stack 2). Recharges at wave start |
| chain_arcs | Chain-Lightning Arcs | Uncommon | 3 | Each kill arcs to the nearest unhit enemy within 140 px for 1 damage. +1 arc per stack. Arcs can chain once |
| ciws_turret | Auto-CIWS Point Defense | Uncommon | 2 | A turret on the ridge auto-fires at warheads below y 840 within 260 px: 1 shot / 0.6 s, tracer, 1 damage. Stack 2 adds a second turret |
| proximity_fuzes | Proximity Fuzes | Uncommon | 1 | Interceptors detonate early if an enemy passes within 28 px of them |
| plasma_afterburn | Plasma Afterburn | Uncommon | 2 | Plasma hold +0.7 s and radius ×1.2 |
| rail_overcharge | Twin-Rail Overcharge | Uncommon | 1 | Rail fires 3 converging warheads. Rail kills ×2.0 |
| cluster_flak | Cluster Flak | Rare | 1 | Flak explosions throw 3 bomblets (radius 40 %) in a 50 px ring, 0.15 s later |
| overwatch_radar | Overwatch Radar | Rare | 1 | Stealth Gliders always visible. Every enemy shows a faint predicted path |
| emp_hardening | EMP Hardening | Rare | 1 | Batteries immune to EMP. Destroyed drones burst (radius 90, 1 damage) |
| cryo_shells | Cryo Shells | Rare | 1 | Enemies within 1.5× blast radius are slowed 40 % for 2 s |
| overclock | Overclock (trade-off) | Rare | 1 | Blast radius ×1.4, interceptor speed ×1.4, **ammo ×0.75** (red card frame) |

Synergy tags for card UI hints: `flak`, `plasma`, `rail`, `defense`, `economy`, `control`.

## 10. Game feel

| Effect | Spec |
|---|---|
| Screen shake | Trauma model: offset = 26 px · trauma² · noise. Rotation ±1.2°·trauma². Decay 1.6/s. Directional bias toward the impact vector for the first 120 ms. Trauma: city hit +0.55, battery hit +0.35, EMP +0.25, Bunker kill +0.2, boss pod or Lancer plate +0.4, Lancer beam +0.6, mini-boss kill +0.7 |
| Hit-stop (sim paused, VFX keep animating at 20 %) | City hit 90 ms · Bunker kill 60 ms · boss pod / Lancer plate 80 ms · mini-boss kill 120 ms · combo ≥ 4: 50 ms |
| Slow-mo finale | On the Carrier core kill / last kill of wave 15 (the mini-bosses get a mini-boss-kill hit-stop and shake, not the finale): sim scale **0.2 for 1.2 s real time**, camera zoom 1.0 → 1.35 toward the kill (ease in-out), chromatic pulse, music duck then swell |
| Explosions | One white flash frame, then an additive core gradient, a shockwave ring (shader), 24–40 sparks (CPUParticles2D) and a fading afterglow |
| Trails | Interceptors: thin bright line, alpha 0.9 → 0 over 0.8 s, tapered. Enemies: wider smoke in enemy colour, slower decay. Stealth: no trail while hidden |
| Popups | Combo text punches in (scale 1.6 → 1.0 in 120 ms), rises 40 px and fades |
| Cities | Collapse: wireframe falls and shatters into embers, windows go dark. Shield: hexagonal dome shimmer, cracks on absorb |
| Tension | ≤ 2 cities left: HUD alarm pulse, radar ping rate up, music intensity +1 |

## 11. Art direction: "neon vector command console"

- **Neon-tube strokes:** draw each vector path 3× additively, at widths 7 / 3.5 / 1.5 px and alpha 0.10 / 0.30 / 1.0. Antialiased.
- **Layers, back to front:** sky gradient → 3-layer parallax starfield → synthwave horizon grid (very subtle) → terrain → cities and silos → world (enemies, interceptors) → additive FX → *phosphor persistence buffer* (optional afterglow) → shockwave post → CRT post (toggle) → HUD.
- **Palette tokens** (in one `Palette` class, never inline hex):

| Token | Hex | Token | Hex |
|---|---|---|---|
| bg_top | #03050D | bg_horizon | #0A1030 |
| grid | #1B2A6B (α .35) | star | #CFE8FF |
| terrain_fill | #0B1533 | terrain_edge | #2F6BFF |
| city_line | #3DF5FF | city_window | #9CF7FF |
| city_dead | #2A3550 | silo_line | #7FD1FF |
| silo_emp | #FFD23D | silo_offline | #FF3B5C |
| flak | #3DF5FF | plasma | #B26BFF → #FF4FD8 |
| rail | #EAFBFF | enemy_icbm | #FF3B5C |
| enemy_mirv | #FFB020 | enemy_stealth | #9AA4B8 |
| enemy_bunker | #FF7A1A | enemy_emp | #7CFF6B |
| boss | #FF2E88 (Carrier) | blast_core | #FFFFFF → #FFE08A → #FF8A3D |
| hud_text | #E6FBFF | hud_warn | #FF3B5C |
| rarity_common | #9FB3C8 | rarity_uncommon | #3DF5FF |
| rarity_rare | #FFB020 | rarity_tradeoff | #FF3B5C |
| boss_lancer | #FF6F61 | boss_mothership | #B8FF3D |

- **Colour-safe mode:** enemies switch to orange/yellow (#FF9F1C / #FFD166) and the player stays blue/white. Shapes already differ per type.
- **Silhouettes:** cities are 3-tier skylines with antennas and window grids. Silos are trapezoids with a radar dish and an ammo rack. Enemies: ICBM arrowhead, MIRV tri-cluster, Stealth flat chevron, Bunker thick plated hexagon, EMP diamond with rotor arcs, Siege Lancer a long faceted lance with layered plates, Swarm Mothership a wide flat hull with an iris bay, Carrier a large faceted hull with 3 pods.
- **Typography:** `VectorFont` is a stroke font (A–Z, 0–9, `+-×%:./!?`) drawn with neon-tube strokes for the title, score, wave banners and combos. Small UI text uses Godot's built-in default font.
- **Allowed procedural textures:** `GradientTexture1D/2D`, `NoiseTexture2D` (FastNoiseLite), and `Image` buffers built in code. No files.

## 12. Audio: `AudioSynth` (autoload)

**Delivery.** Everything is synthesised in GDScript, then **baked into `AudioStreamWAV` buffers** (16-bit, 22 050 Hz mono). Baking is time-sliced at ≤ 4 ms per frame during boot and title. SFX are baked first and music after, with a progress signal for the title screen ("SYNTHESISING ▮▮▮▯"). On web, call `AudioServer.register_stream_as_sample()` for each baked stream. Web builds default to Sample playback, which doesn't run bus effects, so **reverb, filters and saturation are baked into the waveforms**. Optional: cache baked buffers to `user://cache/audio_<synth_version>.res` on native.
`AudioStreamGenerator` is allowed only as a native-only live-synth enhancement with `playback_type = Stream`, never on the critical path.

**Voices.** Oscillators (sine, saw, square, triangle, noise, FM pair), ADSR, pitch envelopes, one-pole LP/HP, bit-crush, soft-clip saturation, and a small comb/all-pass reverb (baked). Voice pool of 24 players with oldest-first stealing, per-SFX concurrency caps (explosions ≤ 4), per-SFX cooldowns, and ±5 % pitch randomisation. 2–4 baked variants for frequent sounds.

| SFX | Recipe sketch |
|---|---|
| launch_flak | Short noise hiss, HP sweep down, 120 ms |
| launch_plasma | Low saw "whoom" with LP sweep up, 300 ms |
| launch_rail | Dual square zaps, 5 ms apart, bright, 140 ms |
| blast_small | Noise burst + sine thump 90 → 40 Hz, 400 ms |
| blast_big | Sub-bass boom 55 → 28 Hz, distorted noise body, baked reverb tail, 1.2 s |
| plasma_burn | Crackling filtered-noise loop (loopable), 1.0 s |
| emp_crackle | Bit-crushed noise bursts plus high square chirps, 600 ms |
| ciws_laser | Fast descending square sweep, 90 ms |
| radar_ping | Sine blip 1.2 kHz with a baked echo. Rate rises as threats near cities |
| mirv_split | 3-note FM bell (A5 E6 A6), 350 ms |
| city_hit | Distorted crunch + rumble, 900 ms |
| shield_absorb | Glassy ring (FM, high ratio), 500 ms |
| combo_k | Rising arpeggio step per combo level (k = 2…8) |
| dry_click | Muted tick, 40 ms |
| lancer_charge | Rising detuned saw whine over the 6 s charge (pitch tracks charge progress; baked as a loop + riser) |
| lancer_beam | Thick FM blast with a noise tail, 900 ms |
| plate_break | Metallic clank + glass shards, 350 ms |
| bay_open | Pneumatic hiss + low servo sweep, 600 ms |
| ui_tap / card_pick / reroll | Short tonal blips |
| wave_start | Alarm sweep, two-tone |
| wave_clear | Major chord swell, 1.5 s |
| game_over | Descending detuned minor chord, 2.5 s |
| victory | Sustained major chord + arpeggio, 3 s |

**Music.** Procedural synthwave in A minor, **112 BPM, 4-bar loops** (≈ 8.57 s). Intensity loops 0–3 have equal length: 0 pad + bass · 1 + drums · 2 + arpeggio and hats · 3 + lead (boss/finale). All four start in the same frame and the director crossfades volumes based on threat (enemies alive, the nearest enemy's time-to-impact on a city, cities left, boss). Stingers for wave start/clear, game over and victory. Big explosions duck the music −4 dB for 250 ms. Audio unlocks on the first tap (title screen) on web.

## 13. UI screens & HUD

- **Title:** vector logo, attract mode (AutoPilot plays a live game behind the logo), buttons **DEPLOY**, **DAILY STRIKE**, **ENDLESS** (locked until the first victory), **RECORDS**, **SETTINGS**. The audio bake progress shows here.
- **HUD:** score (vector font), WAVE n/15, combo meter, a boss HP bar on boss waves (plates/pods as segments, Lancer charge meter, Mothership bay state), under each silo the ammo pips + reload arc + state (ready / armed / EMP countdown / offline), and a pause button top-right. Nothing interactive in the top-left 120 × 80.
- **Tally:** animated count-up per line, PERFECT banner.
- **Draft:** 3 large cards (≥ 300 × 420 logical): rarity frame colour, procedural vector icon per tag, name, effect text with real numbers from the defs, stack pips (II/III), reroll button. A selection animation morphs the card into an icon in the HUD upgrade strip.
- **Pause:** Resume / Settings / Abandon run.
- **Game Over / Victory:** score count-up, NEW RECORD flare, command review stats, Retry / Title. Victory unlocks Endless.
- **Initials top 10 (v3, D044):** a top-10 run lands on the board at once under the last initials, and the run-over screen offers three letter slots to rename it (tap top/bottom half, or arrows then type). The title alternates the logo with a HIGH SCORES board.
- **Settings:** CRT, phosphor afterglow, screen shake 0–100 %, reduce motion, reduce flashes, colour-safe mode, master / music / SFX volume, show FPS. All persisted.
- **First run:** 3 tap-through vector panels (fire, batteries, draft).
- Touch targets ≥ 88 logical px and ≥ 44 pt physical (phones scale UI up, §1). No hover-only information.

## 14. Accessibility & comfort

Reduce motion (shake ×0.25, no zoom punch, slow-mo keeps time scaling but no camera zoom). Reduce flashes (no full-screen white frames; shockwave chroma halved). Colour-safe palette. A volume slider per bus. Pause anywhere. Readable at arm's length on an 11" iPad.

## 15. Persistence: `user://neon_save.json`

```json
{
  "version": 1,
  "records": {"high_score": 0, "best_wave": 0, "runs": 0, "victories": 0, "best_combo": 0},
  "daily": {"date": "", "official_score": -1, "practice_best": 0, "streak": 0, "best_streak": 0, "last_official": ""},
  "unlocks": {"endless": false},
  "settings": {"crt": true, "afterglow": true, "shake": 1.0, "reduce_flashes": false, "reduce_motion": false,
               "color_safe": false, "master": 1.0, "music": 0.8, "sfx": 1.0, "show_fps": false},
  "history": [{"score": 0, "wave": 0, "victory": false, "seed": 0, "mode": "run", "utc": ""}],
  "profile": {"initials": "AAA"},
  "leaderboard": [{"initials": "AAA", "score": 0, "wave": 0, "mode": "run", "utc": ""}],
  "replay": [1, 0, 0, 0]
}
```

Atomic write (tmp + rename). Keep the last good copy as `neon_save.bak.json`. A v0 save (pre-release: a flat `{high_score, best_wave, runs, victories}`) migrates to v1; a file from a newer version is not trusted (backup, then defaults). Bad types fall back to the defaults key by key. A corrupt file loads the backup, otherwise defaults (never crash). `version` migration hook. History capped at 20. On web, `user://` persists via IndexedDB; check `OS.is_userfs_persistent()` and show a non-blocking note if false.

## 16. Performance budgets

| Budget | Target |
|---|---|
| Sim step (150 enemies, 40 explosions, 40 interceptors) | ≤ 1.0 ms on an M-series Mac (headless bench); assume 4× slower on web/iPad |
| Frame | 60 fps on iPad (A13+) and desktop Chrome/Safari; ≥ 58 fps average in the capture benchmark |
| Draw | Batched `_draw()` per layer; ≤ 250 draw calls typical |
| Allocation | No per-tick allocations in sim hot loops (pools, reused arrays) |
| Audio bake | ≤ 4 ms per frame slice; ≤ 3 s total on Mac |
| Web payload | `index.pck` ≤ 3 MB; interactive title ≤ 6 s on desktop broadband (cold) |

## 17. Balance targets (AutoPilot telemetry, 100 seeds per skill)

| Bot | Reaction | Aim σ | Strategy | Target outcome |
|---|---|---|---|---|
| Novice | 0.45 s | 22 px | Nearest threat, AUTO battery | Median game over at wave **4–7** |
| Veteran | 0.25 s | 10 px | Threat priority by time-to-impact, sensible battery choice | Median wave **10–13**, win rate **10–30 %** |
| Ace | 0.12 s | 4 px | Lead prediction, battery specialisation, good drafts | Win rate **60–85 %** |

**Battery choice (S2.7):** AUTO = the sim's rule. *Sensible* (Veteran) = AUTO, but Plasma when ≥ 2 other enemies sit inside its cloud, and Twin-Rail instead of Flak for armour. *Specialist* (Ace) = Plasma for bosses and for a target with ≥ 1 other enemy in the cloud, Twin-Rail for armour and Stealth, Flak otherwise. Any choice falls back to AUTO when the wanted battery isn't ready. The Novice ignores Stealth Gliders while they're hidden. Every bot fires at a boss only if it is damageable from the blast's first contact through the end of its growth. Telemetry: `docs/BALANCE.md`.

**Drafting (S3.6, D031):** the Novice takes the left-most card (an uninformed pick) and never rerolls. The Veteran scores cards by their raw numbers (ammo and blast size first). The Ace scores them by what wins runs (ammo-free defence such as CIWS, arcs and shields next to ammo and blast size), discounts stacks it already owns by 15 % each and rerolls an offer whose best card scores under 6. Both scoring styles add 3 to Rebuild City per destroyed city. Values live in `Catalog.BOT_CARD_VALUES_*`.

No single wave may cost the Veteran more than 3 cities on average (spike check), boss waves included. (Targets rescaled for the 15-wave run, D020.) Tune WaveDirector and enemy speeds first. Don't nerf upgrades to hit targets.

## 18. Out of scope for v1

Online leaderboards, accounts, IAP, Game Center, localisation, an iPhone-specific layout (v1 is universal but reuses the same playfield, D019), HDR output, haptics, gamepad (it may be added cheaply later).

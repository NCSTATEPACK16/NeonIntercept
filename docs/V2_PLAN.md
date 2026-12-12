# NEON INTERCEPT v2: "Cinematic" pass

_Branch `claude/wizardly-fermi-7y0rai`, cut from `main` after S4 was merged. It runs before S5 (D037)._
_All the S1–S4 rules still apply: zero external assets, typed GDScript, a pure sim, gl_compatibility, and a green verify before every commit._

## Research: what makes a neon arcade defense game feel cinematic

| Finding | Source | What v2 does with it |
|---|---|---|
| Hit-stop works at roughly 60–120 ms; held longer, it feels laggy. Trauma-squared shake reads well: light hits nudge, big hits kick. | DEV.to Godot screen-shake/hit-stop write-up; itch.io "juicy with simple effects" | We already have both (S4.3). v2 adds a **last-kill cam** (a short slow-mo plus a push-in on the final kill of each wave) instead of more shake. |
| Bright flashes, sparks, debris and camera shake are the core of the "impact" vocabulary. For big kills, add smoke and extra particles. | Wikipedia "Game feel"; Mega Cat juice guide | **Debris shards** in the enemy's own vector silhouette, **smoke rings** and a **white core flash** on every kill, scaled up for bunkers and bosses. |
| Explosions are layered and timed: a 2–3 frame flash, then a shockwave, burst and sparks, with smoke from the start that lingers. A flash held too long reads as a light source. | realtimevfx 18-layer breakdown; gamedev.net particle explosion article; ModDB "Kaboom" | A fixed **explosion timeline**: flash (2 frames), shock ring (0.25 s), shards (0.6–1.1 s), smoke (1.4 s). Plus a horizontal **anamorphic flare** streak, the film-lens cue. |
| Geometry Wars and Tempest 4000 stand out through contrast: simple shapes with bright flashes, and kills that "explode into sprinkles of neon artifacts". Their menus say little. | GamesRadar, GamesBeat and Shacknews reviews | Kills break into **their own line segments**: you see the MIRV's chevrons or the bunker's plates fly apart. The menu stays to a few words. |
| The genre's neon look is "an indie cliché", and the current commercial remake reviews as faithful but **thin** ("56 % recommend"; "lack of stages"). | GamesBeat T4K review; OpenCritic/Steam via the Recharged listings | Lean on what we have and the remakes don't: **wave title cards** with threat briefings, boss **WARNING** cards, a live **attract mode**, and a staged camera. |

Sources: [itch.io juice blog](https://itch.io/blog/1059831/making-a-game-feel-juicy-with-simple-effects) · [DEV: Godot 4 screen shake and hit stop](https://dev.to/saltmire/godot-4-screen-shake-and-hit-stop-in-one-script-11eh) · [Wikipedia: Game feel](https://Www.wikipedia.org/wiki/Game_feel) · [Mega Cat juice guide](https://megacatstudios.com/blogs/game-development/mega-cat-developer-juice-guide-v1-0-08-23-17) · [realtimevfx explosion breakdown](https://realtimevfx.com/t/stylized-frag-launcher-explosion-overwatch-inspiration-breakdown-posted/1894?page=2) · [gamedev.net particle explosion](https://gamedev.net/articles/visual-arts/make-a-particle-explosion-effect-r2701) · [ModDB: how we make explosions](https://www.moddb.com/features/kaboom-how-we-make-explosions-in-our-games) · [GamesRadar: Geometry Wars review](https://www.gamesradar.com/au/geometry-wars-retro-evolved-xbox-live-arcade-review/) · [GamesBeat: Tempest 4000 review](https://gamesbeat.com/tempest-4000-review-ataris-wireframe-shooter-glows-and-shrinks-in-4k/) · [Shacknews: Tempest 4000 review](https://www.shacknews.com/article/106195/tempest-4000-review-tube-trippin) · [Steam: Recharged listing](https://store.steampowered.com/app/1292010)

## Pillars
1. **Open like a film.** The game boots into a title over a live battle the bot is playing, with letterbox bars and a logo that scans in. One tap deploys.
2. **Every shot is an event.** A muzzle flare, launch smoke, a lock-on bracket at the aim point, and an anamorphic flare when the warhead pops.
3. **Every kill is a story.** The enemy breaks into its own vector shards, with a white core flash, a shock ring and a smoke ring. Big targets get more of each and a hit-stop.
4. **Waves have chapters.** Letterboxed title cards ("WAVE 04 · INBOUND: ICBM · MIRV"), boss WARNING cards, a last-kill slow-mo, and a "SECTOR SECURED" sweep.
5. **Comfort and performance are non-negotiable.** Reduce Motion drops the camera moves, and Reduce Flashes drops the flashes and flares. Everything draws through the batches: about 2 extra draw calls, per D036 and DESIGN §16.

## Milestones (tracked here, not in MILESTONES.json, to leave the harness alone)
- [x] **V2.1 Title + attract mode.** Boot → TITLE (WebHooks "TITLE"). The bot plays a live directed wave behind a letterbox. The logo scans in with a glint sweep and chroma split. Buttons: **DEPLOY** at 55 % height (the smoke tap), DAILY STRIKE, ENDLESS (locked). A records line and a "DEMO" tag. Enter/Space deploys. The attract run never records, never plays SFX and never shakes. Starting a run fades the title out over 0.6 s. Tests: boot shows TITLE; a tap on DEPLOY starts wave 1 (PLAYING on the page); the attract restarts on wave clear or game over without leaving TITLE; no shots are counted. G7 `boot` frame = title.
- [ ] **V2.2 Destruction.** A `DebrisLayer` (one NeonBatch) for kill shards in the enemy's silhouette colour, with spin, drag and gravity; a 2-frame white core flash; a shock ring; and smoke rings. Bosses and bunkers get ×2–3. Cities collapse into falling chunks. Tests: pool cap, shard counts per kind, everything dies out, Reduce Flashes removes the core flash. G7 `kill_closeup`.
- [ ] **V2.3 Shooting.** Launch smoke puffs and a 4-point muzzle flare at the silo. A lock-on bracket at the aim point that contracts until detonation. An anamorphic flare streak on every blast. Tests: one bracket per FIRED, cleared on its EXPLOSION; flares off under Reduce Flashes. G7 `launch_closeup`.
- [ ] **V2.4 Wave cinematics.** A `CinemaBars` overlay slides in for WAVE_INTRO. The title card types on: the wave number, then the threat brief from the WaveDirector plan, or "WARNING · <BOSS>" on red hazard bars. A **last-kill cam**: 0.45 s at 30 % speed with a 1.15× push-in on the final kill (skipped under Reduce Motion). A "SECTOR SECURED" sweep at WAVE_CLEAR. Tests: the threat-brief text, the kill-cam trigger and time scale, bars at 0 in combat. G7 `wave_card`, `boss_card`.
- [ ] **V2.5 HUD polish.** Score digits pulse on gain. A combo meter under the score. Wave progress pips. Low-ammo flicker. The game-over screen fades to grey with "CITIES LOST". Tests: the pure helpers. G7 `hud_closeup` re-reviewed.

Each milestone: code plus tests → `bash tools/verify.sh --quick` → `bash tools/verify.sh --session S4` (G0–G8, which is all v2 can run in the cloud) → read the G7 PNGs → commit `V2.n: …` → push.

## Out of scope (stays in S5)
RECORDS and SETTINGS screens, the pause overlay UI, the first-run how-to, ENLARGE WINDOW, iOS, release builds.

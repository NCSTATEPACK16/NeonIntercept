# DECISIONS (ADR-lite)
Append new entries at the bottom: `D### · title · date · decision · why · consequence`. Don't rewrite old entries; supersede them.

**D001 · Engine pin · 2026-12-10.** Godot 4.7.x stable (latest 4.7 patch). Don't use 4.8 dev/beta builds. *Why:* reproducible export templates and a stable web/iOS toolchain. *Consequence:* `.godot-version` = `4.7`; G0 enforces it.

**D002 · Renderer · 2026-12-10.** `gl_compatibility` on every platform. *Why:* web export is WebGL2-only, and the iOS simulator supports only Compatibility. One renderer means one shader dialect. *Consequence:* no HDR output (needs Forward+/Mobile). Bloom is done in our CRT shader, not WorldEnvironment.

**D003 · Web threading · 2026-12-10.** Single-threaded web export, wasm32. *Why:* no COOP/COEP requirement, better Safari/iPad behaviour, and wasm64 isn't safe on Safari. *Consequence:* audio mixing would run on the main thread, which is why D004 exists.

**D004 · Audio delivery · 2026-12-10.** Synthesise in GDScript, bake to `AudioStreamWAV`, play as web Samples. `AudioStreamGenerator` is a native-only optional extra. *Why:* web defaults to Sample playback, where bus effects don't apply; live generator streams on single-threaded web risk crackle. *Consequence:* effects are baked into buffers, and a time-sliced boot bake shows progress on the title screen.

**D005 · Deterministic sim · 2026-12-10.** Pure RefCounted sim, fixed 60 Hz step, seeded RNG, circle collision. No Area2D for gameplay. *Why:* fast, exact, reproducible tests; replays; bot gauntlets; Daily Strike fairness. *Consequence:* the presentation layer interpolates and drains events; G4 enforces purity.

**D006 · Touch routing · 2026-12-10.** Fire on ScreenTouch (multi-touch). Ignore mouse events with `device == DEVICE_ID_EMULATION`, and real-looking clicks within 600 ms of a touch (browser compatibility clicks). *Why:* keeps Control nodes working through emulation without double-firing in the playfield. *Consequence:* the acceptance test asserts one touch gives exactly one shot.

**D007 · Layout · 2026-12-10.** Logical 1440×1080, `canvas_items` + `expand`, any window size. *Why:* iPad is ~4:3, and iPadOS 26 deprecates UIRequiresFullScreen, so apps can be resized. *Consequence:* layout invariants are tested at multiple sizes; ENLARGE WINDOW appears when the window is smaller than 640×480 points.

**D008 · Data in code · 2026-12-10.** Tuning lives in `data/catalog.gd`, which builds Resource instances. No hand-authored `.tres`. *Why:* diffable, generator-friendly, matches the "never hand-edit scenes" rule. *Consequence:* DESIGN.md tables mirror the catalog.

**D009 · Run shape · 2026-12-10.** 10-wave run with the Orbital Carrier boss in wave 10; Endless unlocks after the first victory; Daily Strike is seeded by date. *Why:* the original prompt's "final wave" needed a defined climax and a win state. *Consequence:* the slow-mo finale is tied to the core kill.

**D010 · Loop mechanics · 2026-12-10.** Each session runs under a Claude Code `/goal` whose condition is provable from transcript output (verify PASS line, milestone count, clean git). Commit only on green. *Why:* the evaluator reads only the transcript. *Consequence:* the Turn Report and the final-turn ritual are mandatory.

**D011 · MCP scope · 2026-12-10.** godot-mcp-runtime is used for observation (run, screenshot, input, profile), never for authoring. *Why:* the builder script stays the single source of truth for scenes. *Consequence:* `stop_project` before each turn ends; G4 rejects a leftover McpBridge autoload.

**D012 · Battery hit rule · 2026-12-10.** A battery struck by a warhead is offline for the rest of the wave and rebuilt at the next wave. *Why:* classic rule and a clear stake. *Consequence:* tested in S1.3.

**D013 · Human-only actions · 2026-12-10.** Production Netlify deploys, signing, TestFlight uploads and installs are Bradner Team's. Loops may make **draft** deploys only. *Why:* irreversible or credentialed steps stay with a human.

**D014 · Product name · 2026-12-10.** Ship as **Neon Intercept**, subtitle **Arcade Missile Defense**. Bundle id `com.ncstatepack16.neonintercept`. *Why:* "Aegis" is a well-known defence trademark, and "Missile Command" belongs to Atari. *Consequence:* the code prefix is `NEON_`; no Atari terms in store metadata.

**D015 · Loop hosting · 2026-12-10.** Hybrid: S1–S4 run in Claude Code cloud sessions on the `NeonIntercept` environment (Linux; Godot headless, G7 on an Xvfb display at `:99`). S5 runs on the MacBook. *Why:* cloud sessions run unattended and in parallel with the Mac's day job; only G9 (Xcode + iOS simulators) truly needs macOS. *Consequence:* CLAUDE.md › Hosts describes both. The environment's setup script installs Godot, the Web templates, netlify-cli and `tools/web` deps. The Mac must use the same exact 4.7.x patch as the cloud.

**D016 · Push per session branch · 2026-12-10.** Supersedes "never push" (CLAUDE.md › Git, D010). Each session works on its own branch (`s1-first-light`, `s2-threat-matrix`, `s3-command-doctrine`, `s4-signal-and-noise`, `s5-launch`) cut from `origin/main`, and pushes after every green commit. Never push to `main`, never force, never rewrite pushed history. Bradner Team reviews and merges each branch to `main` at the human checkpoint. *Why:* cloud containers are discarded when a session ends, so unpushed commits would be lost. *Consequence:* each `/goal` gains a 4th proof command, `git log @{u}..HEAD`, which must print nothing.

**D017 · Apple Team ID committed · 2026-12-10.** `Q82SM8NY2Y` lives in `export_presets.cfg` (`application/app_store_team_id`). *Why:* a Team ID isn't a secret (it's embedded in every signed app), and committing it removes S5's only human blocker. *Consequence:* `.apple-team-id` is no longer needed. Signing credentials stay human-only.

**D018 · Owner name · 2026-12-10.** The human owner is **Bradner Team** (it replaced "John" in place across the kit, including D013's wording).

**D019 · Universal app · 2026-12-10.** Supersedes iPad-only (DESIGN §1, S5). v1 ships for iPhone **and** iPad with the same fit-and-centre 1440×1080 playfield, landscape-locked on iPhone. Touch targets are ≥ 44 pt physical on every device (phones scale UI up). ENLARGE WINDOW threshold drops from 640×480 to **568×320 points** so iPhone landscape (e.g. 844×390) is playable. The bundle id stays `com.ncstatepack16.neonintercept`. *Why:* more reach for little extra work, since the layout already handles any aspect. *Consequence:* new milestone S5.4 (iPhone sim in G9, phone layout tests); a phone-specific layout stays out of scope.

**D020 · 15-wave run with three bosses · 2026-12-10.** Supersedes D009. The run is 15 waves: **Siege Lancer** mini-boss at W5, **Swarm Mothership** mini-boss at W10, **Orbital Carrier** at W15 (finale). `B(w)=8+4w` continues to 68; boss-wave escorts use 60 % of it. Drafts after W1–14. Endless (waves 16+) repeats the 5/10/15 boss pattern with HP ×(1 + 0.5·cycle). Balance targets rescaled (DESIGN §17). *Why:* a longer arc with set-pieces gives builds time to come online. *Consequence:* new milestone S2.6 (mini-bosses), S2 skills/telemetry moves to S2.7, and new palette tokens and SFX.

**D021 · Netlify site · 2026-12-10.** Site `neon-intercept-ncsp16` (https://neon-intercept-ncsp16.netlify.app) was created in the planning session. Its id is in the cloud environment's `NETLIFY_SITE_ID`. The token is a proxy-injected network secret, never stored in the repo or env vars. Loops make draft deploys only (D013). On the Mac, `netlify link --id <NETLIFY_SITE_ID>` once.

**D022 · Turn caps · 2026-12-10.** S2 50 → 60 (mini-bosses), S5 55 → 62 (iPhone). Caps bound cost; they aren't targets.

**D023 · Frame-rate checks on real GPUs only · 2026-12-10.** The cloud's windowed renderer is Mesa llvmpipe (software GL), so the "≥ 58 fps" capture benchmark can't be measured there. S4.6 enforces the headless sim-step, draw-call and allocation budgets in the cloud and records fps as informational. The fps target is enforced on the Mac in S5.5. No verify gate changes.

**D024 · Deploy once, after S5 · 2026-12-10.** Supersedes the draft-deploy parts of D013 and D021. No loop runs any `netlify` command. After S5, Bradner Team and Claude deploy together following `docs/RELEASE_WEB.md`: a draft first for a device check, then production. *Why:* Bradner Team prefers to own the Netlify login (signing in with GitHub) and to ship one finished build. *Consequence:* human checkpoints play a web build exported and served locally on the Mac. The site `neon-intercept-ncsp16` and its id stay recorded for the final deploy. The cloud environment holds no Netlify token.

**D025 · Committed generated scenes with stable node ids; V-Sync warning allowlisted · 2026-12-10.** `scenes/*.tscn` are still generated only by `tools/build_scenes.gd`, but are now committed so a fresh clone's `--import` (G1) finds the main scene. Godot 4.6+ stamps a random `unique_id` on every packed node, so `_save_scene()` rewrites each id as a stable hash of the node's path; re-running the builder then leaves the tree clean. `tools/verify_allowlist.txt` gains one engine line, the llvmpipe/Xvfb "Could not set V-Sync mode" warning (a driver capability notice, no `res://`). *Why:* G1 failed on a fresh clone and G7 failed on a benign driver warning (STATE known issues). *Consequence:* no harness check was removed; the builder output is deterministic, which `git status --porcelain` after verify now proves.

**D026 · S2 branch cut from the S1 branch · 2026-12-10.** `s2-threat-matrix` was cut from `origin/s1-first-light` (which contains `origin/main`), not from `origin/main` as sessions/S2 says. *Why:* the S1 human checkpoint (merge to `main`) had not happened when S2 started, and S2 requires S1's code. *Consequence:* merging `s2-threat-matrix` into `main` also brings S1; merge S1 first (or merge S2 alone, which contains it).

**D027 · Boss-wave resupply · 2026-12-10.** While a boss is alive, every online battery regains 1 round (Twin-Rail: 1 salvo) every 4.0 s, up to its per-wave load (DESIGN §4, `Catalog.BOSS_RESUPPLY_SECONDS`). *Why:* a boss wave lasts until the boss dies, but magazines never refilled; the S2.7 gauntlet showed the Veteran losing all 6 cities at W10 on 9/10 seeds once dry, because the Swarm Mothership is damageable only 32 % of the time and launches minions forever. It was an obvious spike, not tuning. *Consequence:* W10 now costs 0 cities for every bot skill. Known exploit (stalling a boss to farm minions) is parked for S3/S4. No harness change.

**D028 · SaveStore autoload; tests and captures use throwaway saves; modes on the run-over screen · 2026-12-11.** `SaveStore` (platform/save_store.gd, no class_name so it doesn't shadow the autoload) wraps the pure, path-injectable `SaveGame` (platform/save_game.gd). `tests/run_tests.gd` and `tests/qa/capture.gd` now point it at `user://neon_save_tests.json` / `user://neon_save_qa.json` before anything runs (tests delete theirs first). *Why:* Main records every finished run, and acceptance tests and QA captures finish runs; they must never touch a developer's real save, and tests must start from a known state. This only adds isolation; no check was removed. Mode selection (DEPLOY / DAILY STRIKE / ENDLESS) lives on the Game Over / Victory screen until the S5 title: the boot flow still goes straight to PLAYING, which the web smoke test depends on. Endless starts at W1 and simply never ends in VICTORY (waves 16+ keep scaling). A Daily retry replays the day's seed (practice).

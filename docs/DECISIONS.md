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

**D013 · Human-only actions · 2026-12-10.** Production Netlify deploys, signing, TestFlight uploads and installs are John's. Loops may make **draft** deploys only. *Why:* irreversible or credentialed steps stay with a human.

**D014 · Product name · 2026-12-10.** Ship as **Neon Intercept**, subtitle **Arcade Missile Defense**. Bundle id `com.ncstatepack16.neonintercept`. *Why:* "Aegis" is a well-known defence trademark, and "Missile Command" belongs to Atari. *Consequence:* the code prefix is `NEON_`; no Atari terms in store metadata.

# Session S4 · SIGNAL & NOISE: shaders, game feel, procedural audio
Covers original **M4** and the audio + CRT parts of **M6**. This is the session that makes it look and sound expensive.
**Turn cap: 55** · Requires: S3 done · Gates required: **G0–G8** (G7 now also fails on any shader compile error)

## Paste into Claude Code (fresh session, auto mode on)
```
/goal Complete Session S4 of NEON INTERCEPT by following sessions/S4_SIGNAL_AND_NOISE.md together with CLAUDE.md, STATE.md and MILESTONES.json. The goal is met only when the latest turn contains the raw tool output of these four commands, run in this order after the final commit: (1) `bash tools/verify.sh --session S4`, whose last line starts with `NEON_VERIFY PASS session=S4`; (2) `python3 tools/milestones.py S4`, which prints `S4 6/6 done`; (3) `git status --porcelain`, which prints nothing; (4) `git log @{u}..HEAD`, which prints nothing (everything is pushed). A summary or claim without that raw output does not count. Constraints throughout: zero external assets (all visuals drawn or shaded, all audio synthesised in code), renderer stays gl_compatibility, no hand-edited .tscn files, no addons, push green commits only to this session's branch `s4-signal-and-noise` (never main, never force), no production deploy. If a turn prints `NEON_BLOCKED:` the goal is impossible. Alternatively the goal ends when the Turn Report shows Turn 55/55.
```

## Before you start
Confirm S3 is done. Read DESIGN §10–§12, §14 and §16. **Visual work loop for this session:** change → `verify --quick` → capture (G7) or MCP screenshot → **Read the PNGs** → critique in one line against the DESIGN checklist → iterate. Keep the best frames' paths in STATE.md.
**Branch:** `git fetch origin && git checkout -B s4-signal-and-noise origin/main`, then `git push -u origin s4-signal-and-noise` once so `@{u}` exists. Push after every green commit. Runs in a cloud session on the `NeonIntercept` environment (see CLAUDE.md › Hosts).

---

### S4.1 · Render stack, Palette, neon tubes, VectorFont
- Layer order per DESIGN §11, including parallax starfield and horizon grid. Additive `CanvasItemMaterial` for glow and FX. A neon-tube stroke helper (3-pass widths/alphas). All colours come from `Palette`.
- **Phosphor afterglow** (toggle): a feedback SubViewport (clear-mode never + per-frame translucent fade) that only receives the trails/FX layer, sized to the real window (crisp on Retina). Fall back gracefully when off.
- `VectorFont`: A–Z, 0–9 and `+-×%:./!?` as stroke glyphs. Used for title, score, wave banners and combos.
- Colour-safe palette variant behind a setting.
- **Capture scenarios** `title_logo`, `hud_closeup`, `wave3_mid`, `afterglow_on`, `afterglow_off`. Read them; it should look like a premium neon vector game, not debug lines.

### S4.2 · Shaders (Compatibility-safe)
- `shaders/shockwave.gdshader`: screen-space ring distortion + chromatic aberration. Up to **8 concurrent waves** via uniform arrays on one full-screen rect between world and HUD.
- `shaders/plasma.gdshader`: animated fbm fireball for the Plasma Nova cloud (flicker during hold, colour ramp #B26BFF → #FF4FD8).
- `shaders/crt.gdshader`: scanlines, mild vignette, subtle curvature (≤ 0.02), RGB mask, cheap bloom (threshold + few-tap blur), intensity uniform. Toggle in settings. Reduce Flashes halves the chroma and disables white flashes.
- G7 must report zero shader errors. Capture `blast_closeup`, `plasma_cloud`, `crt_on`, `crt_off`, `shockwave_multi`.
- Web: confirm through the smoke screenshot that shaders render in WebGL2 (`build/qa/web/smoke.png`).

### S4.3 · Motion & feel
- Trails (gradient alpha decay, taper, enemy smoke), sparks/debris (pooled `CPUParticles2D`), trauma camera shake (directional), the hit-stop table, the **slow-mo finale** (sim ×0.2 for 1.2 s real time, zoom 1.0 → 1.35 toward the kill, chroma pulse), combo popups (punch, rise, fade), city collapse, shield dome + crack, EMP sparks, low-city alarm pulse. Every value from DESIGN §10, respecting Reduce Motion.
- **Tests:** shake trauma decays to 0 within 2 s · hit-stop restores the sim scale exactly · the finale triggers once and restores scale and zoom · Reduce Motion multiplies shake by 0.25 and disables the zoom · VFX pools never exceed their caps during a gauntlet run.
- Capture `finale_slowmo` (mid-zoom) and `city_hit`.

### S4.4 · AudioSynth: SFX
- `audio/audio_synth.gd` autoload: oscillators, ADSR, pitch envelopes, one-pole LP/HP, bit-crush, soft-clip, baked comb/all-pass reverb. **Time-sliced baking ≤ 4 ms/frame** with a `bake_progress(0..1)` signal, SFX first. 16-bit 22 050 Hz mono `AudioStreamWAV`. `AudioServer.register_stream_as_sample()` on web. 24-player voice pool, stealing, per-SFX caps and cooldowns, ±5 % pitch.
- All SFX in DESIGN §12, with 2–4 variants for frequent ones. Wire them to sim events.
- **Tests (headless):** every SFX bakes · RMS above the threshold (not silent) · peak ≤ 0.98 (no clipping) · duration within ±10 % of spec · identical bytes for the same synth seed · the voice pool never exceeds 24 and respects caps under a 200-event burst · bake completes within the frame budget (assert max slice time).
- Web: smoke checks the console has no "doesn't support sample playback" warnings.

### S4.5 · Music director
- 4 equal-length 4-bar loops (A minor, 112 BPM), intensities 0–3, baked after the SFX. All start in the same frame, and volumes crossfade on a threat metric. Stingers (wave start/clear, game over, victory). Ducking on big blasts.
- Native-only option (behind a flag, off by default): a live bassline through `AudioStreamGenerator` (`playback_type = Stream`) with threat-modulated filter. Never on web.
- **Tests:** loop lengths equal to the sample · `loop_end` exact · deterministic intensity mapping for scripted threat inputs · ducking envelope restores.
- Listening check: render 20 s of the mix to `build/qa/audio_preview.wav` (debug-only tool script) and note in STATE.md that Bradner Team should listen to it. Put the exact command that renders it in STATE.md so Bradner Team can run it on the Mac (it's a generated build output, never committed).

### S4.6 · Settings integration + performance pass
- CRT, afterglow, shake slider, reduce flashes, colour-safe and volumes apply live and persist via SaveStore.
- Performance: use MCP profiling plus a capture benchmark (no `--fixed-fps`) at 1440×1080 and 2732×2048: average fps ≥ 58, sim step ≤ DESIGN §16 budget. **In the cloud** the windowed renderer is Mesa llvmpipe (software GL, D023): enforce the headless sim-step budget and the draw-call/allocation budgets there, record the windowed fps as informational with the renderer string, and leave the ≥ 58 fps check to S5.5 on the Mac. Pool and batch until you hit it. Record the numbers in `docs/PERF.md`.

---

## Out of scope for S4
Title / attract / menus polish, the iPad build, final balance. Park ideas.

## Human checkpoint after S4 (Bradner Team): the "wow" check
Review and merge the `s4-signal-and-noise` branch. On the Mac: `git pull`, `bash tools/verify.sh --gates G5` (web export), then `python3 -m http.server 8080 -d build/web` and open `http://<your-mac-ip>:8080` on a desktop browser, the iPad and an iPhone (D024: no Netlify until after S5). With sound on, on the iPad: does a Plasma Nova feel huge? Is the CRT tasteful or too much? Any motion discomfort? Render and listen to `build/qa/audio_preview.wav` with the command in STATE.md.

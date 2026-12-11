# PERF: performance budgets and measurements

DESIGN §16 sets the budgets. These are S4.6 measurements in the cloud container (Linux x86_64, Godot 4.7.2, `gl_compatibility`). Windowed rendering there is **Mesa llvmpipe** (software GL, D023), so the fps figures are for information only. The ≥ 58 fps check runs on the Mac in S5.5.

## How to measure

```bash
godot --path . --resolution 1440x1080 -s res://tools/perf_bench.gd
godot --path . --resolution 2732x2048 -s res://tools/perf_bench.gd
```

The tool prints `PERF ...` lines in this order:
1. The headless sim-step bench (`SimBench`).
2. Draw calls on the busy frozen QA frame (`chaos`, a W12 sky).
3. A 6 s live wave (Veteran AutoPilot at W12, no `--fixed-fps`): fps, worst frame, draw calls, primitives and object-count drift, plus the renderer string.

`tests/unit/test_perf_budget.gd` (G3) enforces the sim-step and allocation budgets on every verify.

## Sim step: budget ≤ 1.0 ms (150 enemies, 40 explosions, 40 interceptors)

| Build | avg | p95 | max | objects / tick |
|---|---|---|---|---|
| Before S4.6 | 2.50 ms | 2.76 ms | 5.3 ms | 0 |
| S4.6 (packed collision index) | **0.65–0.71 ms** | 0.69–1.07 ms | 0.9–1.7 ms | 0 |

- **Profile before:** blast-vs-enemy collision took 2.68 ms of a 2.8 ms step. Every explosion visited every enemy with a boss cast, a dictionary lookup and a call.
- **Fix (D036):** `BattleSim._index_enemies()` copies enemy x, y, radius and boss flags into packed arrays once per tick. `_collide()` rejects each enemy with a box test on those arrays before the exact circle test. Array order and kill order are unchanged; a test compares the hits with a brute-force run.
- **Allocation:** a steady sky allocates no objects per tick. `SimEvent`s exist only when something happens.

## Draw calls: budget ≤ 250 typical

| Frame | Before S4.6 | S4.6 |
|---|---|---|
| Busy W12 QA frame (`chaos`) | 245 (after the HUD fix), 809 at first | **59–64** |
| Live W12 wave, avg / max | 712 / 1218 | **56 / 69** |

How the calls came down:
- **`Neon.polyline` → `NeonBatch`.** Each `Neon.polyline` drew three antialiased `draw_polyline`s, and the compatibility renderer gives each polyline its own draw call. A single glyph stroke cost 3 calls, and the HUD score alone cost about 50. `NeonBatch` gathers strokes by pass and scale and draws them as antialiased `draw_multiline_colors`: 3 calls per scale per batch.
- **Which layers batch, and how:**
  - `VectorFont`: one batch per string. The HUD went from about 300 calls to about 20.
  - `StructuresLayer`: one neon batch, one window multiline, one thin-line multiline and rect dots. It went from about 230 calls to about 22.
  - `FxLayer`: rings, arcs and popup text in one batch. The afterglow's `FxEcho` mirror halves with it.
  - `EntityLayer`: trails and smoke (`LineBatch`), then body fills (`FillBatch`, one triangle array), then neon outlines, then details. It went from about 180 calls to 3.
- **What's left:** about 26 calls in Terrain and 9 in Backdrop, plus post passes of 1 call each. Fills that must sit under a specific stroke are still drawn immediately.

## Windowed fps (informational: llvmpipe software GL)

| Window | Renderer | avg fps | worst frame | primitives / frame |
|---|---|---|---|---|
| 1440×1080 | Mesa / llvmpipe (LLVM 20.1.2, 256 bits), opengl3 | 12.8 | 107 ms | ≈ 32 k |
| 2732×2048 | Mesa / llvmpipe (LLVM 20.1.2, 256 bits), opengl3 | 4.3 | 301 ms | ≈ 37 k |

Software rasterisation is fill-bound: the full-screen post passes (afterglow, shockwave, CRT) cost about 4.5 MB of pixels per pass at 2732×2048. These numbers say nothing about the iPad or desktop GPUs. S5.5 measures ≥ 58 fps on the Mac and the iPad simulator.

## Audio bake: budget ≤ 4 ms per slice, ≤ 3 s total on a Mac

- **SFX:** ≈ 1.45 s of work over ≈ 380 slices.
- **Music:** 4 layers × 189 000 samples, ≈ 1.8 s over ≈ 500 slices.
- **Slices:** every slice stops when elapsed time plus 1.5× the predicted next block would pass 4 ms, and always runs at least one block. Rare overruns to 4.7–5 ms come from container scheduler jitter (no single block takes over 1.2 ms). G3 bakes at a 2 ms slice and asserts every slice ≤ 4 ms.
- **Total:** about 3.2 s of bake work in the cloud; expect less on an M-series Mac. Bradner Team should confirm this at the S5 checkpoint.

## Web payload

`index.pck` is 330 KB, against a budget of ≤ 3 MB.

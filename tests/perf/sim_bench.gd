class_name SimBench
extends RefCounted
## DESIGN §16 sim-step benchmark: a BattleSim holding 150 enemies, 40 explosions and 40
## interceptors, stepped headless. Used by tests/unit/test_perf_budget.gd and tools/perf_bench.gd.

const ENEMIES := 150
const EXPLOSIONS := 40
const INTERCEPTORS := 40
const SEED := 16061
const WARMUP_TICKS := 10


## Builds the scene: enemies spread across the sky, explosions held low (so the population stays
## put while collisions are still tested every tick), interceptors on very long flights.
static func build() -> BattleSim:
	var sim := BattleSim.new(SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i: int in ENEMIES:
		var e := sim.spawn_enemy(sim.icbm_def, rng.randf_range(80.0, 1360.0), SimEnemy.TargetKind.CITY,
				i % Catalog.CITY_XS.size())
		e.pos.y += rng.randf_range(0.0, 260.0)
	for i: int in EXPLOSIONS:
		var at := Vector2(40.0 + 34.0 * float(i), rng.randf_range(880.0, 940.0))
		sim.add_explosion(at, 36.0, 0.2, 1000.0, 0.5, 1, 0, -1, 1.0)
	for i: int in INTERCEPTORS:
		var start := Vector2(200.0 + 25.0 * float(i), 1000.0)
		sim.interceptors.append(sim._make_interceptor(0, i % 3, start, Vector2(start.x, 600.0),
				1_000_000, false, Vector2.ZERO))
	sim.drain_events()
	return sim


## Steps `ticks` times (after a warm-up) and returns {avg_ms, max_ms, p95_ms, enemies,
## explosions, interceptors, objects_per_tick}. Events are drained every tick, as Main does.
static func run(ticks: int) -> Dictionary:
	var sim := build()
	for _i: int in WARMUP_TICKS:
		sim.step()
		sim.drain_events()
	var times := PackedFloat64Array()
	var objects_before := Performance.get_monitor(Performance.OBJECT_COUNT)
	for _i: int in ticks:
		var t := Time.get_ticks_usec()
		sim.step()
		sim.drain_events()
		times.append(float(Time.get_ticks_usec() - t) / 1000.0)
	var objects_after := Performance.get_monitor(Performance.OBJECT_COUNT)
	var sum := 0.0
	var worst := 0.0
	for v: float in times:
		sum += v
		worst = maxf(worst, v)
	var sorted := times.duplicate()
	sorted.sort()
	return {
		"avg_ms": sum / float(ticks),
		"max_ms": worst,
		"p95_ms": sorted[mini(int(float(ticks) * 0.95), ticks - 1)],
		"enemies": sim.enemies.size(),
		"explosions": sim.explosions.size(),
		"interceptors": sim.interceptors.size(),
		"objects_per_tick": (objects_after - objects_before) / float(ticks),
	}

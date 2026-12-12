extends NeonTestCase
## S4.6: DESIGN §16 budgets that hold headless. One sim step with 150 enemies, 40 explosions and
## 40 interceptors stays within 1.0 ms on average, and a steady sky allocates no objects per tick.

## DESIGN §16: sim step ≤ 1.0 ms (stated for an M-series Mac; enforced on the cloud CPU too).
const SIM_STEP_BUDGET_MS := 1.0
const TICKS := 120


func test_sim_step_within_budget() -> void:
	var best := INF
	var last: Dictionary = {}
	# Best of three runs: a noisy neighbour can slow one run; the budget is about the sim.
	for _run: int in 3:
		last = SimBench.run(TICKS)
		best = minf(best, float(last["avg_ms"]))
	expect_eq(last["enemies"], SimBench.ENEMIES, "the bench holds 150 enemies throughout")
	expect_eq(last["explosions"], SimBench.EXPLOSIONS, "and 40 explosions")
	expect_eq(last["interceptors"], SimBench.INTERCEPTORS, "and 40 interceptors")
	expect_lt(best, SIM_STEP_BUDGET_MS, "sim step %.3f ms within the %.1f ms budget" % [best, SIM_STEP_BUDGET_MS])
	expect_true(float(last["objects_per_tick"]) <= 0.0,
			"no per-tick allocations in a steady sky (%.2f objects/tick)" % float(last["objects_per_tick"]))


func test_collision_index_matches_the_exact_test() -> void:
	# The packed-index box pre-test must never change who gets hit: compare against a brute force.
	var sim := SimBench.build()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for e: SimEnemy in sim.enemies:
		e.pos = Vector2(rng.randf_range(0.0, 1440.0), rng.randf_range(0.0, 1000.0))
	var x := SimExplosion.new()
	x.pos = Vector2(720.0, 500.0)
	x.radius_now = 180.0
	x.damage = 0
	var expected: Array[int] = []
	for e: SimEnemy in sim.enemies:
		if x.touches(e.pos, e.radius):
			expected.append(e.id)
	sim.explosions.clear()
	sim._index_enemies()
	sim._collide(x)
	var hit: Array[int] = []
	for k: Variant in x.hit_set.keys():
		hit.append(int(k))
	hit.sort()
	expected.sort()
	expect_gt(float(expected.size()), 5.0, "the probe blast touches several enemies")
	expect_eq(hit, expected, "same hits as the exact circle test")

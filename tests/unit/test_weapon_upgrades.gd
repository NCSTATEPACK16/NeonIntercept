extends NeonTestCase
## S3.2: the 9 weapon & stat upgrades (DESIGN §9). One focused test per upgrade asserting the exact
## numeric effect inside the sim, plus stacking for the 3-stack ones.

const FLAK := 0
const PLASMA := 1
const RAIL := 2
const TARGET := Vector2(720.0, 500.0)


func _sim(ids: Array[StringName]) -> BattleSim:
	var sim := BattleSim.new(11)
	for id: StringName in ids:
		expect_true(sim.apply_upgrade(Catalog.upgrade(id)), "apply %s" % id)
	sim.start_wave(1, [] as Array[SimSpawn])
	return sim


func _stack(id: StringName, n: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for _i: int in n:
		out.append(id)
	return out


## Fires once and steps until the first explosion appears; returns it (null on timeout).
func _first_blast(sim: BattleSim, battery: int, at: Vector2 = TARGET) -> SimExplosion:
	sim.fire(at, battery)
	for _i: int in 600:
		sim.step()
		if not sim.explosions.is_empty():
			return sim.explosions[0]
	return null


func _dummy(sim: BattleSim, at: Vector2, def: EnemyDef = null) -> SimEnemy:
	var e := sim.spawn_enemy(def if def != null else Catalog.icbm(), at.x, SimEnemy.TargetKind.CITY, 0)
	e.pos = at
	e.speed = 0.0
	return e


func test_wider_warheads_stacks_multiply() -> void:
	for n: int in [1, 2, 3]:
		var sim := _sim(_stack(&"wide_warheads", n))
		var mult := pow(1.25, float(n))
		var x := _first_blast(sim, FLAK)
		expect_near(x.max_radius, 64.0 * mult, 0.001, "Flak radius at %d stacks" % n)
		expect_near(sim.batteries[PLASMA].def.blast_radius, 118.0 * mult, 0.001, "Plasma radius at %d stacks" % n)
		expect_near(sim.batteries[RAIL].def.blast_radius, 40.0 * mult, 0.001, "Rail radius at %d stacks" % n)


func test_rapid_loaders_stacks_multiply() -> void:
	for n: int in [0, 1, 2, 3]:
		var sim := _sim(_stack(&"rapid_loaders", n))
		sim.fire(TARGET, FLAK)
		sim.step()
		var want := roundi(0.22 * pow(0.8, float(n)) / BattleSim.DT)
		expect_eq(sim.batteries[FLAK].cooldown_ticks, want - 1, "Flak cooldown at %d stacks (one tick elapsed)" % n)
	expect_eq(roundi(1.10 * 0.8 / BattleSim.DT), _sim(_stack(&"rapid_loaders", 1)).cooldown_ticks_for(PLASMA),
		"Plasma cooldown 1.10 × 0.8")


func test_deep_magazines_stacks_add() -> void:
	for n: int in [1, 2, 3]:
		var sim := _sim(_stack(&"deep_magazines", n))
		expect_eq(sim.batteries[FLAK].ammo, 14 + 3 * n, "Flak ammo at %d stacks" % n)
		expect_eq(sim.batteries[PLASMA].ammo, 6 + 3 * n, "Plasma ammo at %d stacks" % n)
		expect_eq(sim.batteries[RAIL].ammo, 8 + 2 * n, "Rail salvos at %d stacks" % n)


func test_hot_propellant_stacks_multiply() -> void:
	for n: int in [0, 1, 3]:
		var sim := _sim(_stack(&"hot_propellant", n))
		sim.fire(TARGET, FLAK)
		sim.step()
		var it := sim.interceptors[0]
		var d := sim.batteries[FLAK].launch_point().distance_to(TARGET)
		expect_eq(it.flight_ticks, maxi(1, roundi(d / (1500.0 * pow(1.25, float(n))) / BattleSim.DT)),
			"Flak flight ticks at %d stacks" % n)


func test_overclock_trade_off() -> void:
	var sim := _sim([&"overclock"] as Array[StringName])
	expect_near(sim.batteries[FLAK].def.blast_radius, 64.0 * 1.4, 0.001, "radius ×1.4")
	expect_near(sim.batteries[RAIL].def.speed, 1150.0 * 1.4, 0.001, "speed ×1.4")
	expect_eq(sim.batteries[FLAK].ammo, 11, "Flak 14 × 0.75 = 10.5 → 11")
	expect_eq(sim.batteries[PLASMA].ammo, 5, "Plasma 6 × 0.75 = 4.5 → 5")
	expect_eq(sim.batteries[RAIL].ammo, 6, "Rail 8 × 0.75 = 6")


func test_plasma_afterburn_hold_and_radius() -> void:
	for n: int in [1, 2]:
		var sim := _sim(_stack(&"plasma_afterburn", n))
		var x := _first_blast(sim, PLASMA)
		expect_near(x.max_radius, 118.0 * pow(1.2, float(n)), 0.001, "cloud radius at %d stacks" % n)
		expect_near(x.hold, 1.4 + 0.7 * float(n), 0.0001, "cloud hold at %d stacks" % n)
		# The cloud is still at full size 0.30 + 1.4 + 0.7n − a few ticks after it formed.
		var full_ticks := roundi((0.30 + 1.4 + 0.7 * float(n)) / BattleSim.DT) - 3
		sim.run_ticks(full_ticks - x.age_ticks)
		expect_near(x.radius_now, x.max_radius, 0.001, "still at full size late in the extended hold")
	expect_near(_sim([] as Array[StringName]).batteries[FLAK].def.hold, 0.15, 0.0001, "Flak hold untouched")


func test_rail_overcharge_three_warheads_and_double_score() -> void:
	var sim := _sim([&"rail_overcharge"] as Array[StringName])
	_dummy(sim, TARGET)
	sim.fire(TARGET, RAIL)
	sim.step()
	expect_eq(sim.interceptors.size(), 3, "3 warheads")
	var family := sim.interceptors[0].family_id
	var flight := sim.interceptors[0].flight_ticks
	for it: SimInterceptor in sim.interceptors:
		expect_eq(it.family_id, family, "one family")
		expect_eq(it.flight_ticks, flight, "identical flight time")
	var mids := 0
	for it: SimInterceptor in sim.interceptors:
		if not it.curved:
			mids += 1
	expect_eq(mids, 1, "one straight middle warhead")
	var kills := 0
	var points := 0
	var blasts := 0
	for _i: int in flight + 30:
		sim.step()
		for e: SimEvent in sim.drain_events():
			if e.type == SimEvent.Type.ENEMY_DESTROYED:
				kills += 1
				points = e.points
			elif e.type == SimEvent.Type.EXPLOSION:
				blasts += 1
	expect_eq(blasts, 3, "3 explosion instances, same tick")
	expect_eq(kills, 1, "one kill")
	expect_eq(points, 50, "ICBM 25 × Rail ×2.0 at wave 1")


func test_cluster_flak_bomblets() -> void:
	var sim := _sim([&"cluster_flak"] as Array[StringName])
	# An enemy just outside the main blast, on the bomblet ring straight above the centre.
	var victim := _dummy(sim, TARGET + Vector2(0.0, -80.0))
	var x := _first_blast(sim, FLAK)
	expect_eq(sim.scheduled.size(), 3, "3 bomblets queued")
	var delay := roundi(0.15 / BattleSim.DT)
	var born := sim.tick - 1
	for b: SimExplosion in sim.scheduled:
		expect_near(b.max_radius, 64.0 * 0.4, 0.001, "bomblet radius 40 %")
		expect_near(b.pos.distance_to(x.pos), 50.0, 0.001, "on the 50 px ring")
		expect_eq(b.family_id, x.family_id, "bomblets share the family")
		expect_eq(b.due_tick, born + delay, "0.15 s later")
	sim.run_ticks(delay - 1)
	expect_eq(sim.explosions.size(), 1, "not yet")
	sim.step()
	expect_eq(sim.explosions.size(), 4, "the bomblets went off")
	expect_eq(sim.scheduled.size(), 0, "queue drained")
	sim.run_ticks(30)
	expect_false(victim.alive, "a bomblet caught the enemy the main blast missed")
	var plain := _sim([] as Array[StringName])
	_first_blast(plain, FLAK)
	expect_eq(plain.scheduled.size(), 0, "no bomblets without the upgrade")
	var rail := _sim([&"cluster_flak"] as Array[StringName])
	_first_blast(rail, RAIL)
	expect_eq(rail.scheduled.size(), 0, "only Flak throws bomblets")


func test_cryo_shells_slow_nearby_enemies() -> void:
	var sim := _sim([&"cryo_shells"] as Array[StringName])
	# Flak radius 64: within 1.5 × 64 = 96 px is slowed; 120 px is not. Both outside the blast.
	var near := sim.spawn_enemy(Catalog.icbm(), TARGET.x, SimEnemy.TargetKind.CITY, 0)
	near.pos = TARGET + Vector2(0.0, 90.0)
	var far := sim.spawn_enemy(Catalog.icbm(), TARGET.x - 120.0, SimEnemy.TargetKind.CITY, 0)
	far.pos = TARGET + Vector2(-120.0, 0.0)
	var speed := near.speed
	near.speed = 0.0
	far.speed = 0.0
	_first_blast(sim, FLAK)
	near.speed = speed
	far.speed = speed
	# Slowed from the detonation tick on: one of its 120 slow ticks has already been spent.
	expect_eq(near.slow_ticks, roundi(2.0 / BattleSim.DT) - 1, "2 s of slow")
	expect_eq(far.slow_ticks, 0, "outside 1.5 × radius: not slowed")
	var before_near := near.pos
	var before_far := far.pos
	sim.step()
	expect_near(near.pos.distance_to(before_near), speed * BattleSim.DT * 0.6, 0.001, "moves at 60 %")
	expect_near(far.pos.distance_to(before_far), speed * BattleSim.DT, 0.001, "full speed")
	sim.run_ticks(roundi(2.0 / BattleSim.DT))
	expect_false(near.is_slowed(), "thawed after 2 s (%d left, alive %s)" % [near.slow_ticks, near.alive])

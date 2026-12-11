extends NeonTestCase
## S3.3: the 7 defensive systems (DESIGN §9), one focused test per system: City Energy Shields,
## Auto-CIWS, Chain-Lightning Arcs, Proximity Fuzes, EMP Hardening, Overwatch Radar, Rebuild City.

const FLAK := 0


func _sim(ids: Array[StringName]) -> BattleSim:
	var sim := BattleSim.new(23)
	for id: StringName in ids:
		expect_true(sim.apply_upgrade(Catalog.upgrade(id)), "apply %s" % id)
	sim.start_wave(1, [] as Array[SimSpawn])
	sim.drain_events()
	return sim


func _dummy(sim: BattleSim, at: Vector2, def: EnemyDef = null) -> SimEnemy:
	var e := sim.spawn_enemy(def if def != null else Catalog.icbm(), at.x, SimEnemy.TargetKind.CITY, 0)
	e.pos = at
	e.speed = 0.0
	var bunker := e as SimBunker
	if bunker != null:
		bunker.track = at
	return e


func _maybe(id: StringName, on: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	if on:
		out.append(id)
	return out


func _events(sim: BattleSim, type: SimEvent.Type) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for e: SimEvent in sim.peek_events():
		if e.type == type:
			out.append(e)
	return out


func test_city_shield_absorbs_exactly_one_hit() -> void:
	var sim := _sim([&"city_shields"] as Array[StringName])
	for c: SimCity in sim.cities:
		expect_eq(c.shield, 1, "city %d charged at wave start" % c.index)
	sim.strike_city(0)
	expect_true(sim.cities[0].alive, "the shield absorbed the first hit")
	expect_eq(sim.cities[0].shield, 0, "charge spent")
	expect_eq(_events(sim, SimEvent.Type.SHIELD_ABSORB).size(), 1, "SHIELD_ABSORB")
	expect_true(sim.wave_perfect, "an absorbed hit is not a city hit")
	sim.strike_city(0)
	expect_false(sim.cities[0].alive, "the second hit falls")
	sim.strike_city(1)
	sim.start_wave(2, [] as Array[SimSpawn])
	expect_eq(sim.cities[1].shield, 1, "recharged at wave start")
	expect_eq(sim.cities[0].shield, 0, "no shield on rubble")
	var two := _sim([&"city_shields", &"city_shields"] as Array[StringName])
	two.strike_city(3)
	two.strike_city(3)
	expect_true(two.cities[3].alive, "2 stacks absorb 2 hits")
	two.strike_city(3)
	expect_false(two.cities[3].alive, "and the third falls")
	# A real warhead impact goes through the same path.
	var impact := _sim([&"city_shields"] as Array[StringName])
	var icbm := impact.spawn_enemy(Catalog.icbm(), 420.0, SimEnemy.TargetKind.CITY, 1)
	icbm.pos = impact.cities[1].target_point() + Vector2(0.0, -2.0)
	impact.run_ticks(5)
	expect_true(impact.cities[1].alive, "a shielded city survives a warhead")


func test_ciws_kills_low_threat_and_ignores_high() -> void:
	var sim := _sim([&"ciws_turret"] as Array[StringName])
	var mount := BattleSim.turret_mount(0)
	var low := _dummy(sim, mount + Vector2(40.0, -90.0))
	var high := _dummy(sim, Vector2(mount.x, 780.0))
	var far := _dummy(sim, Vector2(mount.x + 300.0, 900.0))
	expect_lt(high.pos.distance_to(mount), 260.0, "the high one is in range, only above y 840")
	sim.step()
	expect_false(low.alive, "CIWS killed the low ICBM")
	expect_eq(_events(sim, SimEvent.Type.CIWS_SHOT).size(), 1, "one tracer")
	sim.run_ticks(200)
	expect_true(high.alive, "ignores a threat above y 840")
	expect_true(far.alive, "ignores a threat beyond 260 px")
	# 1 shot / 0.6 s from one turret; a second stack adds a second turret.
	var paced := _sim([&"ciws_turret"] as Array[StringName])
	var a := _dummy(paced, mount + Vector2(-30.0, -80.0))
	var b := _dummy(paced, mount + Vector2(30.0, -80.0))
	paced.step()
	expect_eq(int(not a.alive) + int(not b.alive), 1, "one kill on the first tick")
	paced.run_ticks(roundi(0.6 / BattleSim.DT) - 1)
	expect_true(a.alive != b.alive, "still one: the turret is reloading")
	paced.step()
	expect_false(a.alive or b.alive, "second shot 0.6 s later")
	var twin := _sim([&"ciws_turret", &"ciws_turret"] as Array[StringName])
	var left := _dummy(twin, BattleSim.turret_mount(0) + Vector2(0.0, -80.0))
	var right := _dummy(twin, BattleSim.turret_mount(1) + Vector2(60.0, -80.0))
	twin.step()
	expect_false(left.alive or right.alive, "two turrets fire in the same tick")
	expect_eq(twin.mods.turret_count(), 2, "two turrets")


func test_chain_arcs_range_unhit_and_one_chain() -> void:
	var sim := _sim([&"chain_arcs"] as Array[StringName])
	var a := _dummy(sim, Vector2(500.0, 500.0))
	var armoured := _dummy(sim, Vector2(507.0, 505.0), Catalog.bunker())
	var b := _dummy(sim, Vector2(600.0, 500.0))
	var c := _dummy(sim, Vector2(700.0, 500.0))
	var d := _dummy(sim, Vector2(800.0, 500.0))
	var out_of_range := _dummy(sim, Vector2(500.0, 660.0))
	var x := sim.add_explosion(a.pos, 6.0, 0.02, 0.05, 0.05, 1, 0, FLAK, 1.0)
	sim.step()
	var arcs := _events(sim, SimEvent.Type.ARC)
	expect_false(a.alive, "the blast killed A")
	expect_eq(armoured.hp, 1, "the blast also hit the Bunker (not killed)")
	expect_false(b.alive, "the arc jumped 100 px to B (not to the Bunker the blast already hit)")
	expect_false(c.alive, "B's kill chained once more, to C")
	expect_true(d.alive, "no third jump: arcs chain once")
	expect_true(out_of_range.alive, "160 px is beyond the 140 px arc range")
	expect_eq(arcs.size(), 2, "two arcs")
	if arcs.size() == 2:
		expect_eq(arcs[0].value, 1, "first generation")
		expect_eq(arcs[1].value, 2, "second generation")
		expect_eq(arcs[0].family_id, x.family_id, "arcs share the blast's family (combo)")
	var kills: Array[SimEvent] = _events(sim, SimEvent.Type.ENEMY_DESTROYED)
	expect_eq(kills.size(), 3, "three kills")
	if kills.size() == 3:
		expect_eq(kills[2].value, 3, "the third kill of the family scores ×3")
	# +1 arc per stack.
	var two := _sim([&"chain_arcs", &"chain_arcs"] as Array[StringName])
	var src := _dummy(two, Vector2(500.0, 500.0))
	var n1 := _dummy(two, Vector2(560.0, 500.0), Catalog.bunker())
	var n2 := _dummy(two, Vector2(440.0, 500.0), Catalog.bunker())
	two.add_explosion(src.pos, 6.0, 0.02, 0.05, 0.05, 1, 0, FLAK, 1.0)
	two.step()
	expect_eq(_events(two, SimEvent.Type.ARC).size(), 2, "2 stacks: 2 arcs from one kill")
	expect_eq(n1.hp + n2.hp, 2, "each armoured neighbour took 1")


func test_proximity_fuze_detonates_on_a_near_pass() -> void:
	var start := Vector2(Catalog.BATTERY_XS[FLAK], Catalog.LAUNCH_Y)
	var target := Vector2(900.0, 250.0)
	var mid := start.lerp(target, 0.5)
	var side := (target - start).orthogonal().normalized()
	for fuzed: bool in [true, false]:
		var sim := _sim(_maybe(&"proximity_fuzes", fuzed))
		var e := _dummy(sim, mid + side * 21.0)
		sim.fire(target, FLAK)
		var tripped: SimEvent = null
		for _i: int in 90:
			sim.step()
			for ev: SimEvent in sim.drain_events():
				if ev.type == SimEvent.Type.FUZED:
					tripped = ev
		if fuzed:
			expect_true(tripped != null, "the fuze tripped")
			if tripped != null:
				expect_lt(tripped.pos.distance_to(e.pos), 28.0 + 0.001, "within 28 px of the enemy")
				expect_gt(tripped.pos.distance_to(target), 100.0, "well short of the target")
			expect_false(e.alive, "the early blast killed it")
		else:
			expect_true(tripped == null, "no fuze without the upgrade")
			expect_true(e.alive, "the interceptor flew past")


func test_emp_hardening_immunity_and_drone_burst() -> void:
	var sim := _sim([&"emp_hardening"] as Array[StringName])
	sim.apply_emp(FLAK)
	expect_eq(sim.batteries[FLAK].emp_ticks, 0, "a hardened battery ignores EMP")
	expect_eq(_events(sim, SimEvent.Type.EMP_BLOCKED).size(), 1, "EMP_BLOCKED")
	var diver := sim.spawn_enemy(Catalog.emp_drone(), -20.0, SimEnemy.TargetKind.BATTERY, -1, 200.0) as SimDrone
	diver.diving = true
	diver.target_index = 1
	diver.target_point = sim.batteries[1].launch_point()
	diver.pos = diver.target_point + Vector2(0.0, -20.0)
	sim.run_ticks(10)
	expect_true(diver not in sim.enemies, "the drone reached the silo and was consumed")
	expect_true(sim.batteries[1].is_ready(), "the Plasma battery is still ready")
	for hardened: bool in [true, false]:
		var s2 := _sim(_maybe(&"emp_hardening", hardened))
		var drone := s2.spawn_enemy(Catalog.emp_drone(), 500.0, SimEnemy.TargetKind.BATTERY, -1, 400.0) as SimDrone
		drone.speed = 0.0
		var bystander := _dummy(s2, drone.pos + Vector2(60.0, 0.0))
		s2.add_explosion(drone.pos, 20.0, 0.02, 0.05, 0.05, 1, 0, FLAK, 1.0)
		s2.run_ticks(30)
		expect_false(drone.alive, "drone destroyed")
		expect_eq(not bystander.alive, hardened, "the 90 px drone burst kills the bystander only when hardened")


func test_overwatch_radar_reveals_stealth() -> void:
	var sim := _sim([] as Array[StringName])
	var g := sim.spawn_enemy(Catalog.stealth(), 600.0, SimEnemy.TargetKind.CITY, 2, 300.0) as SimGlider
	g.age_ticks = roundi(Catalog.STEALTH_VISIBLE_SECONDS / BattleSim.DT) + 5
	expect_false(g.is_visible(), "hidden in its radar gap without the upgrade")
	sim.apply_upgrade(Catalog.upgrade(&"overwatch_radar"))
	expect_true(g.is_visible(), "radar reveals gliders already in the air")
	expect_false(g.is_shimmering(), "no shimmer when revealed")
	var later := sim.spawn_enemy(Catalog.stealth(), 900.0, SimEnemy.TargetKind.CITY, 4, 300.0) as SimGlider
	later.age_ticks = g.age_ticks
	expect_true(later.is_visible(), "and every new glider")
	expect_true(sim.mods.radar, "predicted paths are drawn from mods.radar")


func test_rebuild_restores_exactly_one_city() -> void:
	var sim := _sim([] as Array[StringName])
	sim.cities[1].alive = false
	sim.cities[3].alive = false
	expect_eq(sim.cities_alive(), 4, "two down")
	sim.apply_upgrade(Catalog.upgrade(&"rebuild_city"))
	expect_eq(sim.cities_alive(), 5, "exactly one restored")
	expect_true(sim.cities[1].alive and not sim.cities[3].alive, "the lowest-index one")
	expect_eq(sim.cities[1].rebuilt_tick, sim.tick, "rise animation starts now")
	expect_eq(_events(sim, SimEvent.Type.CITY_REBUILT).size(), 1, "CITY_REBUILT")
	# It is a target again: a warhead aimed at it destroys it.
	var icbm := sim.spawn_enemy(Catalog.icbm(), 420.0, SimEnemy.TargetKind.CITY, 1)
	icbm.pos = sim.cities[1].target_point() + Vector2(0.0, -2.0)
	sim.run_ticks(5)
	expect_false(sim.cities[1].alive, "the rebuilt city is back in the target pool")
	var none := _sim([] as Array[StringName])
	none.apply_upgrade(Catalog.upgrade(&"rebuild_city"))
	expect_eq(none.cities_alive(), 6, "nothing to rebuild: no change")

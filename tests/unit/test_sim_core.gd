extends NeonTestCase
## S1.2: deterministic sim core. Flight time, radius curve, hit test, once-per-instance damage,
## determinism.

const FLAK := 0
const PLASMA := 1
const RAIL := 2


func _quiet_sim(seed_value: int = 7) -> BattleSim:
	return BattleSim.new(seed_value)


## Places a motionless dummy enemy (speed 0) at `at`.
func _dummy(sim: BattleSim, at: Vector2, hp: int = 1) -> SimEnemy:
	var enemy := sim.spawn_enemy(sim.icbm_def, at.x, SimEnemy.TargetKind.CITY, 0)
	enemy.pos = at
	enemy.speed = 0.0
	enemy.hp = hp
	return enemy


func _first_event(events: Array[SimEvent], type: SimEvent.Type) -> SimEvent:
	for e: SimEvent in events:
		if e.type == type:
			return e
	return null


func test_flight_time_is_distance_over_speed() -> void:
	for battery: int in [FLAK, PLASMA, RAIL]:
		var sim := _quiet_sim()
		var target := Vector2(600.0, 300.0)
		var start := sim.batteries[battery].launch_point()
		sim.fire(target, battery)
		var fired_tick := sim.tick
		var exploded_at := -1
		for _i: int in 600:
			sim.step()
			var e := _first_event(sim.drain_events(), SimEvent.Type.EXPLOSION)
			if e != null:
				exploded_at = sim.tick
				expect_true(e.pos.is_equal_approx(target), "battery %d detonates exactly at the target" % battery)
				break
		var expected := start.distance_to(target) / sim.batteries[battery].def.speed / BattleSim.DT
		expect_near(float(exploded_at - fired_tick), expected, 1.0, "battery %d flight ticks" % battery)


func test_radius_curve_samples() -> void:
	var r := 100.0
	var g := 0.25
	var h := 0.15
	var f := 0.35
	expect_near(SimExplosion.radius_at(0.0, r, g, h, f), 0.0, 0.001, "t=0")
	expect_near(SimExplosion.radius_at(g * 0.5, r, g, h, f), r * (1.0 - pow(0.5, 3.0)), 0.001, "mid-grow easeOutCubic")
	expect_near(SimExplosion.radius_at(g, r, g, h, f), r, 0.001, "end of grow")
	expect_near(SimExplosion.radius_at(g + h * 0.5, r, g, h, f), r, 0.001, "hold")
	expect_near(SimExplosion.radius_at(g + h + f * 0.5, r, g, h, f), r * 0.75, 0.001, "mid-fade easeInQuad")
	expect_near(SimExplosion.radius_at(g + h + f, r, g, h, f), 0.0, 0.001, "end of fade")
	expect_near(SimExplosion.radius_at(g + h + f + 1.0, r, g, h, f), 0.0, 0.001, "after the end")
	# The flak def follows the same curve in the sim.
	var sim := _quiet_sim()
	var def := sim.weapons[FLAK]
	var x := sim.add_explosion(Vector2(700.0, 300.0), def.blast_radius, def.grow, def.hold, def.fade, 1, 0, FLAK, 1.0)
	var grow_ticks := roundi(def.grow / BattleSim.DT)
	sim.run_ticks(grow_ticks)
	expect_near(x.radius_now, def.blast_radius, 0.01, "flak radius at end of grow")


func _hit_case(offset: float) -> bool:
	var sim := _quiet_sim()
	var def := sim.weapons[FLAK]
	var center := Vector2(700.0, 400.0)
	var x := sim.add_explosion(center, def.blast_radius, def.grow, def.hold, def.fade, 1, 0, FLAK, 1.0)
	# Jump into the hold phase so radius_now == R on the next tick.
	x.age_ticks = roundi(def.grow / BattleSim.DT) + 1
	var enemy := _dummy(sim, center + Vector2(def.blast_radius + sim.icbm_def.radius + offset, 0.0))
	sim.step()
	return not enemy.alive


func test_hit_inside_radius_miss_one_px_outside() -> void:
	expect_true(_hit_case(0.0), "enemy exactly at r + enemy_r is hit")
	expect_true(_hit_case(-3.0), "enemy inside is hit")
	expect_false(_hit_case(1.0), "enemy 1 px outside is missed")


func test_one_instance_damages_an_enemy_once() -> void:
	var sim := _quiet_sim()
	var def := sim.weapons[PLASMA]
	var center := Vector2(700.0, 400.0)
	var enemy := _dummy(sim, center, 5)
	sim.add_explosion(center, def.blast_radius, def.grow, def.hold, def.fade, 1, 0, PLASMA, 1.0)
	sim.run_ticks(roundi(def.lifetime() / BattleSim.DT) + 5)
	expect_eq(enemy.hp, 4, "a whole cloud lifetime deals its damage once")
	expect_true(sim.explosions.is_empty(), "explosion removed after its lifecycle")
	# A second instance hits again.
	sim.add_explosion(center, def.blast_radius, def.grow, def.hold, def.fade, 1, 0, PLASMA, 1.0)
	sim.run_ticks(roundi(def.lifetime() / BattleSim.DT) + 5)
	expect_eq(enemy.hp, 3, "a different instance damages again")


func test_kill_scores_and_emits_events() -> void:
	var sim := _quiet_sim()
	var enemy := _dummy(sim, Vector2(700.0, 400.0))
	sim.drain_events()
	sim.add_explosion(enemy.pos, 64.0, 0.25, 0.15, 0.35, 1, 0, FLAK, 1.0)
	sim.run_ticks(5)
	var events := sim.drain_events()
	expect_true(_first_event(events, SimEvent.Type.ENEMY_HIT) != null, "ENEMY_HIT emitted")
	var kill := _first_event(events, SimEvent.Type.ENEMY_DESTROYED)
	if expect_true(kill != null, "ENEMY_DESTROYED emitted"):
		expect_eq(kill.points, sim.icbm_def.points, "base points")
	expect_eq(sim.score, sim.icbm_def.points, "score credited")


func test_icbm_impact_destroys_city() -> void:
	var sim := _quiet_sim()
	var enemy := sim.spawn_enemy(sim.icbm_def, Catalog.CITY_XS[2], SimEnemy.TargetKind.CITY, 2)
	var travel := enemy.pos.distance_to(enemy.target_point) / enemy.speed / BattleSim.DT
	sim.run_ticks(ceili(travel) + 2)
	expect_false(sim.cities[2].alive, "targeted city destroyed")
	expect_eq(sim.cities_alive(), 5, "other cities intact")


func _scripted_run(seed_value: int) -> int:
	var sim := BattleSim.new(seed_value)
	sim.start_directed_wave(1)
	var script_rng := RandomNumberGenerator.new()
	script_rng.seed = 424242
	for i: int in 40:
		var at_tick := 30 + i * 60
		var aim := Vector2(script_rng.randf_range(80.0, 1360.0), script_rng.randf_range(150.0, 800.0))
		sim.queue_command(FireCommand.new(at_tick, (i % 4) - 1, aim))
	sim.run_ticks(3000)
	return sim.state_hash()


func test_determinism_same_seed_same_hash() -> void:
	var a := _scripted_run(1234)
	var b := _scripted_run(1234)
	expect_eq(a, b, "same seed + same commands -> same state_hash after 3000 ticks")
	var c := _scripted_run(5678)
	expect_true(a != c, "a different seed gives a different state_hash")


func test_catalog_matches_design() -> void:
	var w := Catalog.weapons()
	expect_eq(w.size(), 3, "three batteries")
	expect_eq(w[FLAK].ammo, 14, "flak ammo")
	expect_eq(w[PLASMA].hold, 1.40, "plasma hold")
	expect_eq(w[RAIL].warheads, 2, "rail warheads")
	var icbm := Catalog.icbm()
	expect_eq(icbm.hp, 1, "icbm hp")
	expect_eq(icbm.radius, 6.0, "icbm radius")
	expect_eq(icbm.speed, 60.0, "icbm speed")
	expect_eq(icbm.points, 25, "icbm points")
	expect_eq(Catalog.wave_budget(1), 24, "B(1)")
	expect_near(Catalog.enemy_speed_scale(1), 2.6, 0.0001, "speed scale W1 (D029)")
	expect_near(Catalog.enemy_speed_scale(20), 4.5, 0.0001, "speed scale W20")
	expect_near(Catalog.enemy_speed_scale(60), 6.0, 0.0001, "speed scale cap")

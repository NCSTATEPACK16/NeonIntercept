extends NeonTestCase
## S2.4: scoring, combos, wave tally and run stats (DESIGN §8). Exact scores for scripted scenarios.

const FLAK := 0
const PLASMA := 1
const RAIL := 2


func _dummy(sim: BattleSim, at: Vector2, def: EnemyDef = null) -> SimEnemy:
	var d := def if def != null else Catalog.icbm()
	var e := sim.spawn_enemy(d, at.x, SimEnemy.TargetKind.CITY, 0)
	e.pos = at
	e.speed = 0.0
	return e


func _kills(sim: BattleSim, ticks: int) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for _i: int in ticks:
		sim.step()
		for e: SimEvent in sim.drain_events():
			if e.type == SimEvent.Type.ENEMY_DESTROYED:
				out.append(e)
	return out


func test_single_kill_at_wave_three() -> void:
	var sim := BattleSim.new(1)
	sim.wave = 3
	_dummy(sim, Vector2(500.0, 500.0))
	sim.fire(Vector2(500.0, 500.0), FLAK)
	var kills := _kills(sim, 120)
	expect_eq(kills.size(), 1, "one kill")
	expect_eq(sim.score, 30, "25 x m(3)=1.2")
	if not kills.is_empty():
		expect_eq(kills[0].points, 30, "event points")
		expect_eq(kills[0].value, 1, "first kill of its family")


func test_triple_combo_in_one_plasma_cloud() -> void:
	var sim := BattleSim.new(2)
	sim.wave = 1
	for dx: float in [-30.0, 0.0, 30.0]:
		_dummy(sim, Vector2(700.0 + dx, 450.0))
	sim.fire(Vector2(700.0, 450.0), PLASMA)
	var kills := _kills(sim, 200)
	expect_eq(kills.size(), 3, "three kills")
	var combos: Array[int] = []
	for k: SimEvent in kills:
		combos.append(k.value)
	expect_eq(combos, [1, 2, 3] as Array[int], "k = 1, 2, 3")
	expect_eq(sim.score, 25 + 50 + 75, "25 x1 + 25 x2 + 25 x3")
	expect_eq(sim.stats.best_combo, 3, "best combo")


func test_twin_rail_double_kill() -> void:
	var sim := BattleSim.new(3)
	sim.wave = 1
	_dummy(sim, Vector2(1000.0, 400.0))
	_dummy(sim, Vector2(1012.0, 404.0))
	sim.fire(Vector2(1006.0, 402.0), RAIL)
	var kills := _kills(sim, 120)
	expect_eq(kills.size(), 2, "two kills")
	if kills.size() == 2:
		expect_eq(kills[0].family_id, kills[1].family_id, "both warheads share one family")
		expect_eq(kills[0].points, 38, "25 x1.5 x1 = 37.5 -> 38")
		expect_eq(kills[1].points, 75, "25 x1.5 x2 = 75")
	expect_eq(sim.score, 113, "Twin-Rail double kill")


func test_combo_caps_at_eight() -> void:
	var sim := BattleSim.new(4)
	sim.wave = 1
	for k: int in 10:
		_dummy(sim, Vector2(640.0 + float(k % 5) * 30.0, 420.0 + float(k / 5) * 30.0))
	sim.add_explosion(Vector2(700.0, 435.0), 118.0, 0.30, 1.40, 0.40, 2, 0, PLASMA, 1.0)
	var kills := _kills(sim, 30)
	expect_eq(kills.size(), 10, "ten kills")
	expect_eq(sim.score, 25 * (1 + 2 + 3 + 4 + 5 + 6 + 7 + 8 + 8 + 8), "k capped at x8")
	expect_eq(sim.stats.best_combo, 8, "best combo capped")


func test_separate_shots_do_not_combo() -> void:
	var sim := BattleSim.new(5)
	sim.wave = 2
	_dummy(sim, Vector2(300.0, 400.0))
	_dummy(sim, Vector2(900.0, 400.0))
	sim.fire(Vector2(300.0, 400.0), FLAK)
	sim.run_ticks(30)
	sim.fire(Vector2(900.0, 400.0), FLAK)
	var kills := _kills(sim, 120)
	expect_eq(sim.score, 28 + 28, "two families, k=1 each: 25 x1.1 = 27.5 -> 28")
	expect_eq(sim.stats.best_combo, 1, "no combo")


func test_tally_with_four_cities_and_seven_ammo() -> void:
	var sim := BattleSim.new(6)
	var icbm := Catalog.icbm()
	var plan: Array[SimSpawn] = [SimSpawn.new(0, icbm, Catalog.CITY_XS[0], SimEnemy.TargetKind.CITY, 0),
		SimSpawn.new(0, icbm, Catalog.CITY_XS[1], SimEnemy.TargetKind.CITY, 1)]
	sim.start_wave(4, plan)
	sim.batteries[FLAK].ammo = 7
	sim.batteries[PLASMA].ammo = 0
	sim.batteries[RAIL].ammo = 0
	var tally: WaveTally = null
	for _i: int in 3000:
		sim.step()
		for e: SimEvent in sim.drain_events():
			if e.type == SimEvent.Type.WAVE_TALLY:
				tally = sim.last_tally
		if tally != null:
			break
	if not expect_true(tally != null, "wave tallied at clear"):
		return
	expect_eq(tally.cities, 4, "4 cities")
	expect_eq(tally.ammo, 7, "7 unused ammo")
	expect_eq(tally.city_points, 520, "4 x 100 x 1.3")
	expect_eq(tally.ammo_points, 46, "7 x 5 x 1.3 = 45.5 -> 46")
	expect_false(tally.perfect, "cities were hit: not perfect")
	expect_eq(tally.total, 566, "tally total")
	expect_eq(sim.score, 566, "score = tally (no kills)")


func test_perfect_wave() -> void:
	var sim := BattleSim.new(7)
	var plan: Array[SimSpawn] = [SimSpawn.new(0, Catalog.icbm(), 500.0, SimEnemy.TargetKind.CITY, 2)]
	sim.start_wave(3, plan)
	sim.step()
	var e := sim.enemies[0]
	sim.fire(e.predict(40, BattleSim.DT), FLAK)
	var tally: WaveTally = null
	for _i: int in 3000:
		sim.step()
		for ev: SimEvent in sim.drain_events():
			if ev.type == SimEvent.Type.WAVE_TALLY:
				tally = sim.last_tally
		if tally != null:
			break
	if not expect_true(tally != null, "wave tallied"):
		return
	expect_true(tally.perfect, "PERFECT")
	expect_eq(tally.perfect_points, 600, "500 x 1.2")
	expect_eq(tally.city_points, 720, "6 x 100 x 1.2")
	expect_eq(tally.ammo, 27, "one shot used")
	expect_eq(tally.ammo_points, 162, "27 x 5 x 1.2")
	expect_eq(sim.score, 30 + 720 + 162 + 600, "kill + tally")
	expect_eq(sim.stats.perfect_waves, 1, "perfect waves stat")


func test_offline_battery_breaks_perfect_but_emp_does_not() -> void:
	var sim := BattleSim.new(8)
	sim.start_wave(1, [] as Array[SimSpawn])
	sim.apply_emp(FLAK)
	expect_true(sim.wave_perfect, "an EMP is not a hit")
	sim.set_battery_offline(RAIL)
	expect_false(sim.wave_perfect, "a battery knocked offline breaks PERFECT")


func test_stats() -> void:
	var sim := BattleSim.new(9)
	sim.wave = 1
	_dummy(sim, Vector2(300.0, 400.0))
	_dummy(sim, Vector2(1000.0, 400.0))
	_dummy(sim, Vector2(1012.0, 404.0))
	sim.fire(Vector2(300.0, 400.0), FLAK)
	sim.run_ticks(30)
	sim.fire(Vector2(1006.0, 402.0), RAIL)
	sim.run_ticks(30)
	sim.fire(Vector2(700.0, 100.0), PLASMA)
	sim.run_ticks(200)
	var st := sim.stats
	expect_eq(st.shots, 3, "3 shots")
	expect_eq(st.hits, 2, "2 shots hit")
	expect_near(st.accuracy(), 2.0 / 3.0, 0.0001, "accuracy")
	expect_eq(st.kills, 3, "3 kills")
	expect_eq(st.intercepts_by_battery, [1, 0, 2] as Array[int], "intercepts by battery")
	expect_eq(st.best_combo, 2, "best combo")


func test_mirv_points() -> void:
	var sim := BattleSim.new(10)
	sim.wave = 1
	var mirv := _dummy(sim, Vector2(400.0, 300.0), Catalog.mirv())
	mirv.aux = 486.0
	_dummy(sim, Vector2(900.0, 600.0), Catalog.mirv_child())
	sim.add_explosion(Vector2(400.0, 300.0), 64.0, 0.25, 0.15, 0.35, 1, 0, FLAK, 1.0)
	sim.add_explosion(Vector2(900.0, 600.0), 64.0, 0.25, 0.15, 0.35, 1, 0, FLAK, 1.0)
	sim.run_ticks(10)
	expect_eq(sim.score, 75 + 25, "MIRV 75 pre-split, warhead 25")


func test_hud_count_up_and_labels() -> void:
	var shown := 0.0
	var frames := 0
	while shown < 1000.0 and frames < 600:
		var before := shown
		shown = Hud.count_up(shown, 1000.0, 1.0 / 60.0)
		expect_true(shown >= before, "counts up monotonically")
		frames += 1
	expect_eq(shown, 1000.0, "reaches the score")
	expect_true(frames > 10 and frames < 120, "takes a visible moment (%d frames)" % frames)
	expect_eq(Hud.count_up(500.0, 200.0, 0.016), 200.0, "a lower score (new run) snaps")
	expect_eq(FxLayer.combo_label(2), "DOUBLE", "k=2")
	expect_eq(FxLayer.combo_label(3), "TRIPLE", "k=3")
	expect_eq(FxLayer.combo_label(4), "×4", "k=4")
	expect_eq(FxLayer.combo_label(8), "×8", "k=8")
	var t := WaveTally.compute(3, 6, 27, true)
	expect_eq(Hud.tally_text(t), "CITIES 6 +720  ·  AMMO 27 +162  ·  PERFECT +600", "tally text")

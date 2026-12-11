extends NeonTestCase
## S2.1: WaveDirector (DESIGN §7). Budget, unlock schedule, ICBM floor, pacing, final push,
## determinism of the spawn list, wave-clear detection.

const SEEDS: Array[int] = [1, 2, 3, 1983, 99991]


func _spent(def: WaveDef) -> int:
	return def.spent_budget()


func test_budget_per_wave() -> void:
	expect_eq(Catalog.wave_budget(1), 24, "B(1)")
	expect_eq(Catalog.wave_budget(15), 164, "B(15)")
	for wave: int in range(1, 16):
		for s: int in SEEDS:
			var def := WaveDirector.build(s, wave)
			expect_eq(def.budget, 14 + 10 * wave, "B(%d)" % wave)
			var escort := def.budget
			if def.boss != null:
				escort = floori(float(def.budget) * 0.6)
			expect_eq(def.escort_budget, escort, "escort budget w%d" % wave)
			expect_eq(_spent(def), def.escort_budget, "spends the whole escort budget w%d seed %d" % [wave, s])


func test_unlock_schedule() -> void:
	var expected := {1: [&"icbm"], 2: [&"icbm", &"mirv"], 3: [&"icbm", &"mirv", &"emp_drone"],
		4: [&"icbm", &"mirv", &"emp_drone", &"stealth"],
		5: [&"icbm", &"mirv", &"emp_drone", &"stealth", &"bunker"]}
	for wave: int in expected.keys():
		var ids: Array = []
		for d: EnemyDef in WaveDirector.unlocked(wave):
			ids.append(d.id)
		expect_eq(ids, expected[wave], "unlocked at wave %d" % wave)
	var costs := {&"icbm": 1, &"mirv": 3, &"emp_drone": 2, &"stealth": 2, &"bunker": 3}
	for d: EnemyDef in Catalog.threat_roster():
		expect_eq(d.threat_cost, costs[d.id], "cost of %s" % d.id)
	# No plan ever contains an enemy before its unlock wave.
	for s: int in range(1, 41):
		for wave: int in range(1, 6):
			for sp: SimSpawn in WaveDirector.build(s, wave).spawns:
				if not sp.def.is_boss() and not check(sp.def.unlock_wave <= wave,
						"%s spawned in wave %d (seed %d)" % [sp.def.id, wave, s]):
					return


func test_icbm_floor_in_waves_two_to_four() -> void:
	for s: int in range(1, 31):
		for wave: int in [2, 3, 4]:
			var def := WaveDirector.build(s, wave)
			var icbm_cost := def.count_of(EnemyDef.Kind.ICBM)
			expect_true(float(icbm_cost) >= 0.5 * float(def.escort_budget),
				"ICBMs are >= 50%% of the budget (wave %d seed %d: %d of %d)" % [wave, s, icbm_cost, def.escort_budget])


func test_same_seed_same_spawn_list() -> void:
	for wave: int in [1, 4, 9, 15]:
		var a := WaveDirector.build(1983, wave).serialize()
		var b := WaveDirector.build(1983, wave).serialize()
		expect_eq(a, b, "identical serialised WaveDef for wave %d" % wave)
	# Independent of anything else the sim has done with its own RNG.
	var sim := BattleSim.new(1983)
	for _i: int in 50:
		sim.rng.randi()
	sim.start_directed_wave(3)
	expect_eq(sim.spawns_remaining(), WaveDirector.build(1983, 3).spawns.size(), "sim uses the same plan")


func test_different_seed_differs() -> void:
	for wave: int in [1, 5, 12]:
		var a := WaveDirector.build(1983, wave).serialize()
		var b := WaveDirector.build(1984, wave).serialize()
		expect_true(a != b, "different seeds give different plans (wave %d)" % wave)


func test_pacing_salvos_and_final_push() -> void:
	var spread := roundi(Catalog.SALVO_SPREAD_SECONDS / BattleSim.DT)
	for s: int in SEEDS:
		for wave: int in [1, 6, 15]:
			var def := WaveDirector.build(s, wave)
			var first := 1 if def.boss != null else 0
			var push := def.final_push_start
			# Salvos: consecutive spawns 'spread' apart; between salvos at least the salvo gap.
			var size := 1
			for i: int in range(first + 1, push):
				var d := def.spawns[i].tick - def.spawns[i - 1].tick
				if d == spread:
					size += 1
				else:
					expect_true(size >= 1 and size <= Catalog.SALVO_MAX, "salvo size %d" % size)
					expect_true(d >= roundi(Catalog.salvo_gap(wave) / BattleSim.DT), "gap between salvos")
					size = 1
			expect_true(size <= Catalog.SALVO_MAX, "last salvo size")
			# Final push: ≥ 20 % of the escort budget, after a lull of at least 2 s.
			var push_cost := 0
			for i: int in range(push, def.spawns.size()):
				push_cost += def.spawns[i].def.threat_cost
			expect_true(float(push_cost) >= 0.2 * float(def.escort_budget), "final push holds >= 20%% (w%d)" % wave)
			if push > first:
				var lull := def.spawns[push].tick - def.spawns[push - 1].tick
				expect_true(lull >= roundi(2.0 / BattleSim.DT), "lull >= 2 s before the final push (w%d: %d ticks)" % [wave, lull])
			for i: int in range(1, def.spawns.size()):
				expect_true(def.spawns[i].tick >= def.spawns[i - 1].tick, "spawn ticks are sorted")
	expect_true(Catalog.salvo_gap(1) > Catalog.salvo_gap(15), "salvo gap shrinks")
	expect_near(Catalog.salvo_gap(1), 3.0, 0.0001, "gap W1")
	expect_near(Catalog.salvo_gap(15), 1.4, 0.0001, "gap W15")


func test_speed_scaling_applies_to_spawns() -> void:
	var def := WaveDirector.build(7, 6)
	expect_near(def.speed_scale, 3.1, 0.0001, "W6 speed x3.10")
	var sim := BattleSim.new(7)
	sim.start_wave_def(def)
	sim.run_ticks(def.spawns[0].tick + 1)
	expect_true(not sim.enemies.is_empty(), "first spawn arrived")
	var e := sim.enemies[0]
	expect_near(e.speed, e.def.speed * 3.1, 0.001, "enemy speed scaled")


func test_wave_clear_detection() -> void:
	var sim := BattleSim.new(5)
	var icbm := Catalog.icbm()
	var plan: Array[SimSpawn] = [SimSpawn.new(10, icbm, 300.0, SimEnemy.TargetKind.CITY, 0)]
	sim.start_wave(1, plan)
	sim.run_ticks(5)
	expect_true(sim.wave_active, "not clear before everything has spawned")
	sim.run_ticks(10)
	expect_eq(sim.enemies.size(), 1, "spawned")
	var e := sim.enemies[0]
	sim.fire(e.predict(30, BattleSim.DT), 0)
	var cleared_at := -1
	var killed_at := -1
	for _i: int in 600:
		sim.step()
		for ev: SimEvent in sim.drain_events():
			if ev.type == SimEvent.Type.ENEMY_DESTROYED:
				killed_at = ev.tick
			if ev.type == SimEvent.Type.WAVE_CLEAR:
				cleared_at = ev.tick
		if cleared_at >= 0:
			break
	expect_true(killed_at >= 0, "enemy intercepted")
	expect_true(cleared_at >= killed_at, "WAVE_CLEAR after the last enemy is gone")
	expect_false(sim.wave_active, "wave inactive after clear")
	# A live interceptor keeps the wave open.
	var sim2 := BattleSim.new(5)
	sim2.start_wave(1, [] as Array[SimSpawn])
	sim2.fire(Vector2(700.0, 200.0), 0)
	sim2.step()
	expect_true(sim2.wave_active, "an interceptor in flight keeps the wave open")

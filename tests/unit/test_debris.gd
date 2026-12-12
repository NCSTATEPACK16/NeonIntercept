extends NeonTestCase
## V2.2 destruction: kills shatter into their own outline, everything dies out, the pools are
## capped, Reduce Flashes drops the core flash, and frozen time freezes the debris.


func _layer() -> DebrisLayer:
	var layer := DebrisLayer.new()
	spawn(layer)
	return layer


func _kill(kind: EnemyDef.Kind, at: Vector2 = Vector2(400.0, 300.0)) -> SimEvent:
	var e := SimEvent.new()
	e.type = SimEvent.Type.ENEMY_DESTROYED
	e.pos = at
	e.kind = kind
	return e


func test_kill_shatters_into_its_outline() -> void:
	var layer := _layer()
	await wait_frames(1)
	for kind: EnemyDef.Kind in [EnemyDef.Kind.ICBM, EnemyDef.Kind.MIRV, EnemyDef.Kind.BUNKER, EnemyDef.Kind.STEALTH,
			EnemyDef.Kind.EMP_DRONE, EnemyDef.Kind.MIRV_CHILD]:
		layer.clear()
		layer.on_events([_kill(kind)] as Array[SimEvent])
		expect_eq(layer.shards.size(), DebrisLayer.shard_count_for(kind), "shards for kind %d" % kind)
		expect_gt(float(layer.shards.size()), 3.0, "kind %d breaks into several pieces" % kind)
		expect_eq(layer.rings.size(), 2, "shock + smoke ring for kind %d" % kind)
	expect_gt(float(DebrisLayer.shard_count_for(EnemyDef.Kind.BUNKER)),
		float(DebrisLayer.shard_count_for(EnemyDef.Kind.ICBM)), "a bunker throws more than an ICBM")


func test_shards_fly_outward_and_die_out() -> void:
	var layer := _layer()
	await wait_frames(1)
	layer.age_scale = 0.0
	var at := Vector2(500.0, 400.0)
	layer.on_events([_kill(EnemyDef.Kind.BUNKER, at)] as Array[SimEvent])
	var before: Array[float] = []
	for s: DebrisLayer.Shard in layer.shards:
		before.append(s.pos.distance_to(at))
	layer.advance(0.1)
	var outward := 0
	for i: int in layer.shards.size():
		if layer.shards[i].pos.distance_to(at) > before[i]:
			outward += 1
	expect_gt(float(outward), float(layer.shards.size()) * 0.7, "most shards move away from the blast")
	layer.advance(3.0)
	expect_eq(layer.active(), 0, "every shard, ring and flash is gone after 3 s")


func test_pools_are_capped() -> void:
	var layer := _layer()
	await wait_frames(1)
	layer.age_scale = 0.0
	var events: Array[SimEvent] = []
	for i: int in 200:
		events.append(_kill(EnemyDef.Kind.BUNKER, Vector2(10.0 * float(i), 300.0)))
	layer.on_events(events)
	expect_true(layer.shards.size() <= DebrisLayer.MAX_SHARDS, "shards capped")
	expect_true(layer.rings.size() <= DebrisLayer.MAX_RINGS, "rings capped")
	expect_true(layer.flashes.size() <= DebrisLayer.MAX_FLASHES, "flashes capped")


func test_reduce_flashes_drops_the_core_flash() -> void:
	var layer := _layer()
	await wait_frames(1)
	layer.age_scale = 0.0
	var saved := FxSettings.reduce_flashes
	FxSettings.reduce_flashes = false
	layer.on_events([_kill(EnemyDef.Kind.ICBM)] as Array[SimEvent])
	expect_eq(layer.flashes.size(), 1, "a core flash normally")
	layer.clear()
	FxSettings.reduce_flashes = true
	layer.on_events([_kill(EnemyDef.Kind.ICBM)] as Array[SimEvent])
	expect_eq(layer.flashes.size(), 0, "no core flash under Reduce Flashes")
	expect_gt(float(layer.shards.size()), 0.0, "shards still fly")
	FxSettings.reduce_flashes = saved


func test_frozen_time_freezes_debris_and_rubble_falls() -> void:
	var layer := _layer()
	await wait_frames(1)
	layer.age_scale = 0.0
	var city := SimEvent.new()
	city.type = SimEvent.Type.CITY_DESTROYED
	city.pos = Vector2(300.0, 900.0)
	layer.on_events([city] as Array[SimEvent])
	expect_eq(layer.shards.size(), DebrisLayer.RUBBLE, "a city throws rubble")
	var first := layer.shards[0].pos
	await wait_frames(3)
	expect_eq(layer.shards[0].pos, first, "age_scale 0 freezes the debris")
	layer.advance(1.0)
	var fallen := 0
	for s: DebrisLayer.Shard in layer.shards:
		if s.vel.y > 0.0:
			fallen += 1
	expect_eq(fallen, layer.shards.size(), "after 1 s all rubble is falling back")


func test_launch_muzzle_and_smoke() -> void:
	var layer := _layer()
	await wait_frames(1)
	layer.age_scale = 0.0
	var saved := FxSettings.reduce_flashes
	FxSettings.reduce_flashes = false
	layer.launch(Vector2(150.0, 980.0), Palette.FLAK)
	expect_eq(layer.flares.size(), 1, "one muzzle star")
	expect_eq(layer.flares[0].kind, DebrisLayer.FlareKind.MUZZLE, "it is a muzzle star")
	expect_eq(layer.rings.size(), DebrisLayer.LAUNCH_PUFFS, "launch smoke puffs")
	for r: DebrisLayer.Ring in layer.rings:
		expect_lt(r.drift.y, 0.0, "smoke drifts up")
	layer.flare(Vector2(400.0, 500.0), 150.0, Palette.FLAK)
	expect_eq(layer.flares.size(), 2, "a blast adds an anamorphic flare")
	layer.clear()
	FxSettings.reduce_flashes = true
	layer.launch(Vector2(150.0, 980.0), Palette.FLAK)
	layer.flare(Vector2(400.0, 500.0), 150.0, Palette.FLAK)
	expect_eq(layer.flares.size(), 0, "no flares under Reduce Flashes")
	expect_eq(layer.rings.size(), DebrisLayer.LAUNCH_PUFFS, "smoke still puffs")
	FxSettings.reduce_flashes = saved
	layer.advance(2.0)
	expect_eq(layer.active(), 0, "launch effects die out")


func test_lock_bracket_closes_in() -> void:
	var t := Vector2(300.0, 300.0)
	var open := EntityLayer.lock_bracket(t, 0.0)
	var shut := EntityLayer.lock_bracket(t, 1.0)
	expect_eq(open.size(), 4, "four corners")
	expect_near(shut[0][1].distance_to(t), EntityLayer.LOCK_SIZE * sqrt(2.0), 0.01, "locked corners at LOCK_SIZE")
	expect_near(open[0][1].distance_to(t), EntityLayer.LOCK_SIZE * EntityLayer.LOCK_OPEN * sqrt(2.0), 0.01,
		"open corners at LOCK_OPEN × LOCK_SIZE")
	expect_lt(EntityLayer.lock_bracket(t, 0.5)[0][1].distance_to(t), open[0][1].distance_to(t), "closing in")
	# Locked: the corners sit square on the diagonals.
	expect_near(absf(shut[0][1].x - t.x), absf(shut[0][1].y - t.y), 0.01, "square when locked")

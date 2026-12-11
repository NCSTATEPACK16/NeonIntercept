extends NeonTestCase
## S2.2: MIRV Splitter + Bunker Buster (DESIGN §6).

const FLAK := 0
const PLASMA := 1
const RAIL := 2


func _events_of(events: Array[SimEvent], type: SimEvent.Type) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for e: SimEvent in events:
		if e.type == type:
			out.append(e)
	return out


func _mirv(sim: BattleSim, x: float, split_y: float, city: int = 2) -> SimEnemy:
	return sim.spawn_enemy(Catalog.mirv(), x, SimEnemy.TargetKind.CITY, city, split_y)


func test_split_at_the_split_line() -> void:
	for split_y: float in [443.0, 486.0, 529.0]:
		var sim := BattleSim.new(11)
		sim.wave = 9  # faster: stresses the ±2 px bound
		var m := _mirv(sim, 380.0, split_y)
		var crossed_tick := -1
		var split_event: SimEvent = null
		for _i: int in 3000:
			var y_before := m.pos.y
			var t := sim.tick
			sim.step()
			if crossed_tick < 0 and y_before < split_y and (m.pos.y >= split_y or not m.alive):
				crossed_tick = t
			var splits := _events_of(sim.drain_events(), SimEvent.Type.MIRV_SPLIT)
			if not splits.is_empty():
				split_event = splits[0]
				break
		if not expect_true(split_event != null, "MIRV split (line %.0f)" % split_y):
			continue
		expect_true(absi(split_event.tick - crossed_tick) <= 1, "split within ±1 tick of crossing (%d vs %d)" % [split_event.tick, crossed_tick])
		expect_eq(split_event.value, 3, "three warheads")
		expect_eq(split_event.enemy_id, m.id, "event names the parent")
		expect_false(m.alive, "parent removed")
		expect_eq(sim.enemies.size(), 3, "three children in play")
		for c: SimEnemy in sim.enemies:
			expect_eq(c.def.kind, EnemyDef.Kind.MIRV_CHILD, "child kind")
			# The parent may overshoot the line by up to one tick of travel before it splits.
			var step := Catalog.mirv().speed * Catalog.enemy_speed_scale(9) * BattleSim.DT
			expect_near(c.pos.y, split_y, maxf(2.0, step + 0.5), "child starts on the split line")
			expect_near(c.speed, Catalog.mirv().speed * 1.25 * Catalog.enemy_speed_scale(9), 0.001, "child speed x1.25")


func test_children_have_distinct_targets_and_diverging_headings() -> void:
	var checked := 0
	for seed_value: int in range(1, 25):
		for x: float in [40.0, 300.0, 720.0, 1100.0, 1400.0]:
			var sim := BattleSim.new(seed_value)
			var m := _mirv(sim, x, 486.0 + float(seed_value % 7) * 6.0 - 18.0, seed_value % 6)
			for _i: int in 3000:
				sim.step()
				if not m.alive:
					break
			if not check(sim.enemies.size() == 3, "3 children (seed %d x %.0f)" % [seed_value, x]):
				continue
			var keys: Dictionary = {}
			for c: SimEnemy in sim.enemies:
				keys[Vector2i(c.target_kind, c.target_index)] = true
			expect_eq(keys.size(), 3, "3 distinct targets")
			for a: int in 3:
				for b: int in range(a + 1, 3):
					var ha := sim.enemies[a].heading().angle()
					var hb := sim.enemies[b].heading().angle()
					expect_gt(rad_to_deg(absf(angle_difference(ha, hb))), 5.0, "pairwise heading difference")
			checked += 1
	expect_eq(checked, 120, "every case split")


func test_pre_split_kill_releases_nothing() -> void:
	var sim := BattleSim.new(3)
	var m := _mirv(sim, 600.0, 486.0)
	sim.run_ticks(120)
	expect_true(m.pos.y < 486.0, "still above the split line")
	sim.add_explosion(m.pos, 64.0, 0.25, 0.15, 0.35, 1, 0, FLAK, 1.0)
	var events: Array[SimEvent] = []
	for _i: int in 2000:
		sim.step()
		events.append_array(sim.drain_events())
	expect_false(m.alive, "MIRV destroyed")
	expect_eq(_events_of(events, SimEvent.Type.MIRV_SPLIT).size(), 0, "no split")
	expect_eq(sim.enemies.size(), 0, "no children")
	var kills := _events_of(events, SimEvent.Type.ENEMY_DESTROYED)
	expect_eq(kills.size(), 1, "one kill")
	if not kills.is_empty():
		expect_eq(kills[0].points, 75, "pre-split MIRV base points")


func _bunker(sim: BattleSim, at: Vector2) -> SimEnemy:
	var b := sim.spawn_enemy(Catalog.bunker(), at.x, SimEnemy.TargetKind.BATTERY, FLAK, 0.0)
	b.speed = 0.0
	var bunker := b as SimBunker
	bunker.track = at
	bunker.pos = at
	return b


func test_bunker_flak_twice() -> void:
	var sim := BattleSim.new(4)
	var b := _bunker(sim, Vector2(500.0, 500.0))
	expect_eq(b.hp, 2, "bunker hp 2")
	sim.add_explosion(b.pos, 64.0, 0.25, 0.15, 0.35, 1, 0, FLAK, 1.0)
	sim.run_ticks(60)  # the whole lifetime: one instance overlapping for many ticks
	expect_eq(b.hp, 1, "one Flak instance -> hp 1")
	expect_true(b.alive, "still alive")
	expect_true(b.is_damaged(), "cracked after the first hit")
	sim.add_explosion(b.pos, 64.0, 0.25, 0.15, 0.35, 1, 0, FLAK, 1.0)
	sim.run_ticks(5)
	expect_false(b.alive, "second instance destroys it")


func _fire_and_resolve(battery: int) -> SimEnemy:
	var sim := BattleSim.new(5)
	var b := _bunker(sim, Vector2(720.0, 420.0))
	sim.fire(b.pos, battery)
	sim.run_ticks(120)
	return b


func test_bunker_one_plasma_kills() -> void:
	var b := _fire_and_resolve(PLASMA)
	expect_false(b.alive, "one Plasma (damage 2) destroys a Bunker Buster")


func test_bunker_one_rail_salvo_kills() -> void:
	var b := _fire_and_resolve(RAIL)
	expect_false(b.alive, "one Twin-Rail salvo (2 instances) destroys a Bunker Buster")


func test_bunker_one_flak_shot_cracks() -> void:
	var b := _fire_and_resolve(FLAK)
	expect_true(b.alive, "one Flak shot leaves it alive")
	expect_eq(b.hp, 1, "hp 1 after one Flak shot")


func test_bunker_wobble() -> void:
	var sim := BattleSim.new(6)
	var b := sim.spawn_enemy(Catalog.bunker(), 300.0, SimEnemy.TargetKind.CITY, 4, 0.0) as SimBunker
	var max_off := 0.0
	for _i: int in 600:
		sim.step()
		var off := (b.pos - b.track).length()
		max_off = maxf(max_off, off)
		var line_dist := Geometry2D.get_closest_point_to_segment(b.track, b.origin, b.target_point).distance_to(b.track)
		if not check(line_dist < 0.01, "track stays on the straight line"):
			return
	expect_lt(max_off, 6.0 + 0.001, "wobble within ±6 px")
	expect_gt(max_off, 4.0, "wobble is visible")

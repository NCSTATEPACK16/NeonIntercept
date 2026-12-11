extends NeonTestCase
## S2.6: Siege Lancer (W5) and Swarm Mothership (W10) (DESIGN §6/§7).

const FLAK := 0


func _blast(sim: BattleSim, at: Vector2, radius: float = 4.0, damage: int = 1) -> Array[SimEvent]:
	sim.add_explosion(at, radius, 0.05, 0.05, 0.05, damage, 0, FLAK, 1.0)
	var out: Array[SimEvent] = []
	for _i: int in 12:
		sim.step()
		out.append_array(sim.drain_events())
	return out


func _count(events: Array[SimEvent], type: SimEvent.Type) -> int:
	var n := 0
	for e: SimEvent in events:
		if e.type == type:
			n += 1
	return n


func _lancer(sim: BattleSim, holding: bool = true) -> SimLancer:
	var l := sim.spawn_enemy(Catalog.lancer(), 720.0, SimEnemy.TargetKind.CITY, -1, 1.0) as SimLancer
	if holding:
		l.pos = Vector2(720.0, Catalog.LANCER_HOLD_Y)
	return l


func _mothership(sim: BattleSim) -> SimMothership:
	var m := sim.spawn_enemy(Catalog.mothership(), 720.0, SimEnemy.TargetKind.CITY, -1, 1.0) as SimMothership
	m.pos = Vector2(720.0, Catalog.MOTHERSHIP_Y)
	m.entering = false
	m.cycle_tick = 0
	return m


# ---------------------------------------------------------------- Siege Lancer

func test_lancer_parts_from_design() -> void:
	var sim := BattleSim.new(1)
	var l := _lancer(sim)
	var hps: Array[int] = []
	for p: BossPart in l.parts:
		hps.append(p.hp)
	expect_eq(hps, [3, 2, 2, 4] as Array[int], "front 3, flanks 2 + 2, core 4")
	expect_eq(l.parts[0].points, 300, "plate points")
	expect_eq(l.core().points, 1500, "core points")
	expect_eq(l.core().radius, 22.0, "core radius")


func test_lancer_descends_and_holds() -> void:
	var sim := BattleSim.new(2)
	var l := _lancer(sim, false)
	expect_true(l.pos.y < 0.0, "enters from above")
	var start_y := l.pos.y
	sim.step()
	expect_near(l.pos.y - start_y, 18.0 / 60.0, 0.0001, "descends at 18 px/s")
	sim.run_ticks(60 * 40)
	expect_true(l.holding, "reached its hold line")
	expect_near(l.pos.y, 420.0, 0.001, "holds at y 420")
	expect_near(l.pos.x, 720.0, 0.001, "top centre")


func test_flanks_and_core_immune_while_front_stands() -> void:
	var sim := BattleSim.new(3)
	var l := _lancer(sim)
	var events := _blast(sim, l.part_pos(l.parts[SimLancer.FLANK_LEFT]))
	events.append_array(_blast(sim, l.part_pos(l.parts[SimLancer.FLANK_RIGHT])))
	expect_eq(l.parts[SimLancer.FLANK_LEFT].hp, 2, "left flank immune")
	expect_eq(l.parts[SimLancer.FLANK_RIGHT].hp, 2, "right flank immune")
	expect_true(_count(events, SimEvent.Type.BOSS_DEFLECT) >= 2, "deflections reported")
	_blast(sim, l.part_pos(l.core()))
	expect_eq(l.core().hp, 4, "core immune")
	for _i: int in 3:
		_blast(sim, l.part_pos(l.parts[SimLancer.FRONT]))
	expect_true(l.parts[SimLancer.FRONT].is_broken(), "front plate breaks first")
	_blast(sim, l.part_pos(l.parts[SimLancer.FLANK_LEFT]))
	expect_eq(l.parts[SimLancer.FLANK_LEFT].hp, 1, "flanks take damage once the front is gone")


func test_core_immune_while_any_plate_stands() -> void:
	var sim := BattleSim.new(4)
	var l := _lancer(sim)
	l.parts[SimLancer.FRONT].hp = 0
	l.parts[SimLancer.FLANK_LEFT].hp = 0
	_blast(sim, l.part_pos(l.core()))
	expect_eq(l.core().hp, 4, "core immune while the right flank stands")
	var events := _blast(sim, l.part_pos(l.parts[SimLancer.FLANK_RIGHT]))
	events.append_array(_blast(sim, l.part_pos(l.parts[SimLancer.FLANK_RIGHT])))
	expect_eq(_count(events, SimEvent.Type.BOSS_PLATE_BROKEN), 1, "plate broken event")
	_blast(sim, l.part_pos(l.core()))
	expect_eq(l.core().hp, 3, "core takes damage with every plate gone")


func test_charge_resets_on_damage() -> void:
	var sim := BattleSim.new(5)
	var l := _lancer(sim)
	sim.step()
	expect_true(l.is_charging(), "charging at its hold line")
	sim.run_ticks(200)
	expect_eq(l.charge_ticks, 200, "charge tick counter")
	var target := l.target_city
	sim.add_explosion(l.part_pos(l.parts[SimLancer.FRONT]), 4.0, 0.05, 0.05, 0.05, 1, 0, FLAK, 1.0)
	sim.step()
	sim.step()
	expect_true(l.charge_ticks <= 1, "damage resets the charge (got %d)" % l.charge_ticks)
	expect_eq(l.target_city, target, "same target")
	# A deflected blast is not damage.
	l.parts[SimLancer.FRONT].hp = 3
	sim.run_ticks(50)
	var before := l.charge_ticks
	sim.add_explosion(l.part_pos(l.core()), 4.0, 0.05, 0.05, 0.05, 1, 0, FLAK, 1.0)
	sim.run_ticks(2)
	expect_eq(l.charge_ticks, before + 2, "an immune hit doesn't reset the charge")
	expect_eq(sim.cities_alive(), 6, "no city lost yet")


func test_uninterrupted_charge_kills_exactly_its_target() -> void:
	var sim := BattleSim.new(6)
	var l := _lancer(sim)
	var target := -1
	var beam_city := -1
	var destroyed: Array[int] = []
	for _i: int in 362:
		sim.step()
		for e: SimEvent in sim.drain_events():
			match e.type:
				SimEvent.Type.LANCER_CHARGE_START:
					if target < 0:
						target = e.city
				SimEvent.Type.LANCER_BEAM:
					beam_city = e.city
				SimEvent.Type.CITY_DESTROYED:
					destroyed.append(e.city)
	expect_true(target >= 0, "charge started")
	expect_eq(beam_city, target, "the beam hits the charged city")
	expect_eq(destroyed, [target] as Array[int], "exactly one city destroyed, the targeted one")
	expect_eq(sim.cities_alive(), 5, "five left")
	expect_true(l.is_charging() and l.target_city != target, "a new charge at a living city")
	expect_true(sim.cities[l.target_city].alive, "new target is alive")


# ---------------------------------------------------------------- Swarm Mothership

func test_mothership_from_design() -> void:
	var sim := BattleSim.new(7)
	var m := _mothership(sim)
	expect_eq(m.core().hp, 8, "core 8")
	expect_eq(m.core().radius, 26.0, "bay radius 26")
	expect_eq(m.core().points, 3000, "points")
	expect_eq(SimMothership.closed_ticks(), 204, "closed 3.4 s")
	expect_eq(SimMothership.open_ticks(), 96, "open 1.6 s")


func test_closed_bay_takes_no_damage() -> void:
	var sim := BattleSim.new(8)
	var m := _mothership(sim)
	m.speed = 0.0
	var events := _blast(sim, m.part_pos(m.core()), 30.0, 2)
	expect_false(m.bay_open, "bay closed")
	expect_eq(m.core().hp, 8, "an explosion overlapping the closed bay deals 0")
	expect_eq(_count(events, SimEvent.Type.BOSS_DEFLECT), 1, "deflected")
	sim.run_ticks(SimMothership.closed_ticks() - m.cycle_tick + 1)
	expect_true(m.bay_open, "bay open")
	_blast(sim, m.part_pos(m.core()), 30.0, 2)
	expect_eq(m.core().hp, 6, "an open bay takes the instance's damage")


func test_bay_cycle_cadence_and_alternating_payloads() -> void:
	var sim := BattleSim.new(9)
	var m := _mothership(sim)
	sim.drain_events()
	var opens: Array[int] = []
	var closes: Array[int] = []
	var payloads: Array[String] = []
	for _i: int in 3 * 300 + 10:
		sim.step()
		var spawned := PackedStringArray()
		for e: SimEvent in sim.drain_events():
			match e.type:
				SimEvent.Type.BAY_OPEN:
					opens.append(e.tick)
				SimEvent.Type.BAY_CLOSE:
					closes.append(e.tick)
				SimEvent.Type.ENEMY_SPAWNED:
					spawned.append(EnemyDef.Kind.keys()[e.value])
		if not spawned.is_empty():
			payloads.append(",".join(spawned))
	expect_eq(opens.size(), 3, "three bay cycles")
	expect_eq(closes.size(), 3, "three closes")
	for k: int in opens.size():
		expect_eq(opens[k] + 1, 204 + k * 300, "opens on the 204th step (3.4 s closed), then every 5.0 s")
		if k < closes.size():
			expect_eq(closes[k] - opens[k], 96, "open for 1.6 s")
	expect_eq(payloads, ["EMP_DRONE,EMP_DRONE,EMP_DRONE", "STEALTH,STEALTH", "EMP_DRONE,EMP_DRONE,EMP_DRONE"] as Array[String],
		"launches as the bay opens: 3 drones / 2 gliders, alternating")
	var drones := 0
	var gliders := 0
	for e: SimEnemy in sim.enemies:
		if e is SimDrone:
			drones += 1
		elif e is SimGlider:
			gliders += 1
	expect_true(drones + gliders >= 1, "minions in play")


func test_mothership_bounces() -> void:
	var sim := BattleSim.new(10)
	var m := _mothership(sim)
	var flips := 0
	var last := m.direction
	for _i: int in 60 * 90:
		sim.step()
		if m.direction != last:
			flips += 1
			last = m.direction
		if not check(m.pos.x >= Catalog.MOTHERSHIP_HALF_WIDTH - 0.01 and m.pos.x <= Catalog.FIELD_SIZE.x - Catalog.MOTHERSHIP_HALF_WIDTH + 0.01, "inside the edges"):
			return
	expect_true(flips >= 2, "bounced (%d)" % flips)


# ---------------------------------------------------------------- boss waves

func test_boss_slots() -> void:
	expect_eq(WaveDirector.build(1, 5).boss.kind, EnemyDef.Kind.LANCER, "W5 Siege Lancer")
	expect_eq(WaveDirector.build(1, 10).boss.kind, EnemyDef.Kind.MOTHERSHIP, "W10 Swarm Mothership")
	expect_eq(WaveDirector.build(1, 15).boss.kind, EnemyDef.Kind.CARRIER, "W15 Orbital Carrier")
	expect_eq(WaveDirector.build(1, 20).boss.kind, EnemyDef.Kind.LANCER, "endless repeats: W20 Lancer")
	expect_eq(WaveDirector.build(1, 5).escort_budget, 38, "W5 escorts 60% of 64")
	expect_eq(WaveDirector.build(1, 10).escort_budget, 68, "W10 escorts 60% of 114")


func _clears_only_after_boss(wave: int) -> void:
	var sim := BattleSim.new(11)
	sim.start_directed_wave(wave)
	var boss: SimBoss = null
	var guard := 0
	# Remove every escort and minion as it appears; leave the boss alone.
	while guard < 60 * 120:
		sim.step()
		sim.drain_events()
		guard += 1
		for e: SimEnemy in sim.enemies:
			if e is SimBoss:
				boss = e as SimBoss
		var i := 0
		while i < sim.enemies.size():
			if not (sim.enemies[i] is SimBoss):
				sim.enemies[i].alive = false
				sim.enemies.remove_at(i)
			else:
				i += 1
		if sim.spawns_remaining() == 0 and boss != null and guard > 60 * 10:
			break
	expect_true(boss != null, "W%d boss spawned" % wave)
	expect_true(sim.wave_active, "W%d isn't clear while the boss lives" % wave)
	boss.core().hp = 1
	for p: BossPart in boss.parts:
		if not p.is_core:
			p.hp = 0
	if boss is SimMothership:
		var m := boss as SimMothership
		m.bay_open = true
		m.cycle_tick = SimMothership.closed_ticks() + 1
	sim.add_explosion(boss.part_pos(boss.core()), 10.0, 0.05, 0.05, 0.05, 1, 0, FLAK, 1.0)
	var cleared := false
	for _i: int in 60:
		sim.step()
		for e: SimEvent in sim.drain_events():
			if e.type == SimEvent.Type.WAVE_CLEAR:
				cleared = true
		var i := 0
		while i < sim.enemies.size():
			if not (sim.enemies[i] is SimBoss):
				sim.enemies.remove_at(i)
			else:
				i += 1
	expect_false(boss.alive, "W%d boss defeated" % wave)
	expect_true(cleared, "W%d clears once the boss is dead" % wave)


func test_boss_waves_clear_only_after_the_boss_dies() -> void:
	_clears_only_after_boss(5)
	_clears_only_after_boss(10)

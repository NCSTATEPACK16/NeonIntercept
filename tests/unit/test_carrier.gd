extends NeonTestCase
## S2.5: Orbital Carrier (DESIGN §6) and the boss slot in the WaveDirector.

const FLAK := 0


func _carrier(sim: BattleSim, at: Vector2 = Vector2(720.0, 300.0), hold_still: bool = true) -> SimCarrier:
	var c := sim.spawn_enemy(Catalog.carrier(), at.x, SimEnemy.TargetKind.CITY, -1, 1.0) as SimCarrier
	c.pos = at
	c.entering = false
	if hold_still:
		c.speed = 0.0
		c.launch_ticks = 1_000_000
	return c


func _blast(sim: BattleSim, at: Vector2, radius: float = 8.0, damage: int = 1) -> void:
	sim.add_explosion(at, radius, 0.05, 0.05, 0.05, damage, 0, FLAK, 1.0)
	sim.run_ticks(12)


func _events(sim: BattleSim, ticks: int) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for _i: int in ticks:
		sim.step()
		out.append_array(sim.drain_events())
	return out


func test_parts_from_design() -> void:
	var sim := BattleSim.new(1)
	var c := _carrier(sim)
	expect_eq(c.parts.size(), 4, "3 pods + core")
	for k: int in 3:
		expect_eq(c.parts[k].hp, 2, "pod hp 2")
		expect_eq(c.parts[k].points, 500, "pod points")
	expect_eq(c.core().hp, 6, "core hp 6")
	expect_eq(c.core().points, 2500, "core points")
	expect_true(c.is_shielded(), "shielded at start")


func test_pods_required_before_core_damage() -> void:
	var sim := BattleSim.new(2)
	var c := _carrier(sim)
	var core_at := c.part_pos(c.core())
	for _i: int in 3:
		_blast(sim, core_at, 8.0)
	expect_eq(c.core().hp, 6, "shielded core takes no damage")
	expect_true(c.parts[1].is_broken(), "the centre pod under the core took the hits")
	for k: int in [0, 2]:
		_blast(sim, c.part_pos(c.parts[k]), 4.0)
		expect_eq(c.core().hp, 6, "core still shielded while pod %d stands" % k)
		_blast(sim, c.part_pos(c.parts[k]), 4.0)
	expect_eq(c.pods_alive(), 0, "all pods down")
	expect_false(c.is_shielded(), "shield drops")
	_blast(sim, core_at, 8.0)
	expect_eq(c.core().hp, 5, "core takes damage once unshielded")


func test_last_pod_blast_does_not_reach_core() -> void:
	var sim := BattleSim.new(3)
	var c := _carrier(sim)
	c.parts[0].hp = 0
	c.parts[2].hp = 0
	c.parts[1].hp = 1
	_blast(sim, c.part_pos(c.core()), 40.0, 2)
	expect_true(c.parts[1].is_broken(), "last pod broken")
	expect_eq(c.core().hp, 6, "the same blast doesn't hurt the core")
	_blast(sim, c.part_pos(c.core()), 40.0, 2)
	expect_eq(c.core().hp, 4, "a new blast does")


func test_launch_cadence_and_payloads() -> void:
	var kinds: Dictionary = {}
	for seed_value: int in [4, 5, 6]:
		var sim := BattleSim.new(seed_value)
		var c := _carrier(sim, Vector2(720.0, Catalog.CARRIER_Y), false)
		var launches: Array[int] = []
		var events := _events(sim, 60 * 40)
		for i: int in events.size():
			var e := events[i]
			if e.type != SimEvent.Type.BOSS_LAUNCH:
				continue
			launches.append(e.tick)
			var spawned: Array[EnemyDef.Kind] = []
			for j: int in range(maxi(0, i - 4), i):
				if events[j].type == SimEvent.Type.ENEMY_SPAWNED and events[j].tick == e.tick:
					spawned.append(events[j].value as EnemyDef.Kind)
			if e.value == 1:
				expect_eq(spawned, [EnemyDef.Kind.MIRV] as Array[EnemyDef.Kind], "single launch is a MIRV")
			else:
				expect_eq(e.value, 2, "or two drones")
				expect_eq(spawned, [EnemyDef.Kind.EMP_DRONE, EnemyDef.Kind.EMP_DRONE] as Array[EnemyDef.Kind], "two EMP drones")
			kinds[e.value] = true
		expect_true(launches.size() >= 6, "launches keep coming (%d in 40 s)" % launches.size())
		for k: int in range(1, launches.size()):
			var gap := launches[k] - launches[k - 1]
			expect_true(gap >= 240 and gap <= 360, "launch gap %d ticks within 4–6 s" % gap)
		expect_true(c.alive, "carrier alive")
	expect_eq(kinds.size(), 2, "both payloads seen")


func test_bounces_at_the_edges() -> void:
	var sim := BattleSim.new(7)
	var c := _carrier(sim, Vector2(1200.0, Catalog.CARRIER_Y), false)
	c.launch_ticks = 1_000_000
	var flips := 0
	var last_dir := c.direction
	for _i: int in 60 * 80:
		sim.step()
		if not check(c.pos.x >= Catalog.CARRIER_HALF_WIDTH - 0.01 and c.pos.x <= Catalog.FIELD_SIZE.x - Catalog.CARRIER_HALF_WIDTH + 0.01,
				"stays inside the edges"):
			return
		if c.direction != last_dir:
			flips += 1
			last_dir = c.direction
	expect_true(flips >= 2, "bounced at both edges (%d)" % flips)
	expect_near(c.pos.y, Catalog.CARRIER_Y, 0.001, "crosses at y 90")


func test_enters_from_the_top() -> void:
	var sim := BattleSim.new(8)
	var c := sim.spawn_enemy(Catalog.carrier(), 720.0, SimEnemy.TargetKind.CITY, -1, -1.0) as SimCarrier
	expect_true(c.pos.y < 0.0, "starts above the field")
	expect_true(c.entering, "entering")
	sim.run_ticks(300)
	expect_false(c.entering, "reached its line")
	expect_near(c.pos.y, 90.0, 0.001, "y 90")
	expect_eq(c.direction, -1.0, "aux picks the first direction")


func test_defeat_scores_and_finale() -> void:
	var sim := BattleSim.new(9)
	sim.wave = 15
	var c := _carrier(sim)
	var events: Array[SimEvent] = []
	for k: int in 3:
		for _i: int in 2:
			sim.add_explosion(c.part_pos(c.parts[k]), 4.0, 0.05, 0.05, 0.05, 1, 0, FLAK, 1.0)
			events.append_array(_events(sim, 12))
	for _i: int in 6:
		sim.add_explosion(c.part_pos(c.core()), 4.0, 0.05, 0.05, 0.05, 1, 0, FLAK, 1.0)
		events.append_array(_events(sim, 12))
	var broke := 0
	var finale := 0
	var defeated := 0
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.BOSS_PLATE_BROKEN:
				broke += 1
				expect_eq(e.points, 1200, "pod 500 x m(15)=2.4")
			SimEvent.Type.FINALE:
				finale += 1
			SimEvent.Type.BOSS_DEFEATED:
				defeated += 1
	expect_eq(broke, 3, "three pods broke")
	expect_eq(finale, 1, "FINALE on the core kill")
	expect_eq(defeated, 1, "BOSS_DEFEATED")
	expect_false(c.alive, "carrier gone")
	expect_eq(sim.enemies.size(), 0, "removed")
	expect_eq(sim.score, 3 * 1200 + 6000, "pods + core 2500 x 2.4")


func test_boss_slot_and_escort_budget() -> void:
	var w15 := WaveDirector.build(1983, 15)
	expect_true(w15.boss != null and w15.boss.kind == EnemyDef.Kind.CARRIER, "W15 = Orbital Carrier")
	expect_eq(w15.escort_budget, 98, "escorts use 60% of B(15)=164")
	expect_eq(w15.count_of(EnemyDef.Kind.CARRIER), 1, "one carrier spawn")
	expect_eq(w15.spawns[0].def.kind, EnemyDef.Kind.CARRIER, "the carrier comes first")
	expect_true(WaveDirector.build(1983, 14).boss == null, "W14 has no boss")
	expect_eq(Catalog.boss_hp_scale(15), 1.0, "no HP scaling in the run")
	expect_eq(Catalog.boss_hp_scale(30), 1.5, "endless cycle 1: x1.5")
	var sim := BattleSim.new(10)
	sim.wave = 30
	var c := sim.spawn_enemy(Catalog.carrier(), 720.0, SimEnemy.TargetKind.CITY, -1, 1.0) as SimCarrier
	expect_eq(c.parts[0].hp, 3, "pod hp 2 x1.5")
	expect_eq(c.core().hp, 9, "core hp 6 x1.5")

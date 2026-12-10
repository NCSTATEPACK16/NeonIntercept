extends NeonTestCase
## S2.3: Stealth Glider + EMP Drone (DESIGN §6).

const FLAK := 0
const PLASMA := 1
const RAIL := 2
const EMP_TICKS := 360


func _events_of(events: Array[SimEvent], type: SimEvent.Type) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for e: SimEvent in events:
		if e.type == type:
			out.append(e)
	return out


func _glider(sim: BattleSim, x: float, city: int, offset: float) -> SimGlider:
	return sim.spawn_enemy(Catalog.stealth(), x, SimEnemy.TargetKind.CITY, city, offset) as SimGlider


func _drone(sim: BattleSim, from_left: bool, band_y: float = 220.0) -> SimDrone:
	var x := -Catalog.DRONE_EDGE_MARGIN if from_left else Catalog.FIELD_SIZE.x + Catalog.DRONE_EDGE_MARGIN
	return sim.spawn_enemy(Catalog.emp_drone(), x, SimEnemy.TargetKind.BATTERY, -1, band_y) as SimDrone


# ---------------------------------------------------------------- Stealth Glider

func test_radar_cycle_schedule() -> void:
	expect_eq(SimGlider.cycle_ticks(), 144, "2.4 s cycle")
	var visible := {0: true, 40: true, 83: true, 84: false, 100: false, 131: false, 143: false, 144: true, 227: true, 228: false}
	var shimmer := {83: false, 84: false, 131: false, 132: true, 143: true, 144: false, 276: true}
	var sim := BattleSim.new(1)
	var g := _glider(sim, 200.0, 4, 300.0)
	expect_true(g.is_visible(), "visible on spawn")
	for _i: int in 300:
		if visible.has(g.age_ticks):
			expect_eq(g.is_visible(), visible[g.age_ticks], "visible at age %d" % g.age_ticks)
		if shimmer.has(g.age_ticks):
			expect_eq(g.is_shimmering(), shimmer[g.age_ticks], "shimmer at age %d" % g.age_ticks)
		sim.step()


func test_glide_is_a_curve_to_its_city() -> void:
	for offset: float in [216.0, -300.0, 432.0]:
		var sim := BattleSim.new(2)
		var g := _glider(sim, 1350.0, 1, offset)
		var max_dev := 0.0
		var events: Array[SimEvent] = []
		for _i: int in 4000:
			sim.step()
			events.append_array(sim.drain_events())
			if not g.alive:
				break
			var on_chord := Geometry2D.get_closest_point_to_segment(g.pos, g.origin, g.target_point)
			max_dev = maxf(max_dev, on_chord.distance_to(g.pos))
			if not check(g.pos.x >= 0.0 and g.pos.x <= Catalog.FIELD_SIZE.x, "stays on the playfield"):
				return
		expect_false(g.alive, "glider arrived")
		expect_false(sim.cities[1].alive, "its city is destroyed")
		expect_gt(max_dev, absf(offset) * 0.3, "the path bows away from the straight line (offset %.0f)" % offset)


func test_glider_moves_at_constant_speed() -> void:
	var sim := BattleSim.new(3)
	var g := _glider(sim, 300.0, 5, 400.0)
	var last := g.pos
	for i: int in 200:
		sim.step()
		if i > 0:
			expect_near(last.distance_to(g.pos), g.speed * BattleSim.DT, 0.05, "step length")
		last = g.pos


func test_hidden_glider_still_dies_in_a_blast() -> void:
	var sim := BattleSim.new(4)
	var g := _glider(sim, 700.0, 3, 250.0)
	while g.is_visible():
		sim.step()
	expect_false(g.is_visible(), "hidden now")
	sim.add_explosion(g.pos, 64.0, 0.25, 0.15, 0.35, 1, 0, FLAK, 1.0)
	sim.run_ticks(3)
	expect_false(g.alive, "a hidden glider is still collidable")


# ---------------------------------------------------------------- EMP Drone

func test_drone_stays_in_band_and_exits_without_a_target() -> void:
	var sim := BattleSim.new(5)
	for b: SimBattery in sim.batteries:
		b.offline = true
	var d := _drone(sim, true, 180.0)
	var events: Array[SimEvent] = []
	for _i: int in 1200:
		sim.step()
		events.append_array(sim.drain_events())
		if not d.alive:
			break
		if not check(d.pos.y >= Catalog.DRONE_BAND_TOP and d.pos.y <= Catalog.DRONE_BAND_BOTTOM,
				"drone y %.1f inside the EMP band" % d.pos.y):
			return
		expect_false(d.diving, "never dives with no valid battery")
	expect_false(d.alive, "drone left")
	expect_eq(_events_of(events, SimEvent.Type.ENEMY_EXITED).size(), 1, "exited by the far side")
	expect_eq(_events_of(events, SimEvent.Type.BATTERY_EMP).size(), 0, "disabled nothing")
	expect_gt(d.pos.x, Catalog.FIELD_SIZE.x, "left by the right edge")


func test_zigzag_shape() -> void:
	var sim := BattleSim.new(6)
	for b: SimBattery in sim.batteries:
		b.offline = true
	var d := _drone(sim, false, 230.0)
	var lo := INF
	var hi := -INF
	for _i: int in 96:  # one 1.6 s period
		sim.step()
		lo = minf(lo, d.pos.y)
		hi = maxf(hi, d.pos.y)
	expect_near(hi - lo, 80.0, 1.0, "zig-zag amplitude 40 px")
	expect_lt(d.pos.x, Catalog.FIELD_SIZE.x, "moving left")


func test_dive_triggers_only_when_aligned() -> void:
	for from_left: bool in [true, false]:
		var sim := BattleSim.new(7)
		var d := _drone(sim, from_left)
		var dove := false
		for _i: int in 1200:
			sim.step()
			if d.diving:
				var b := sim.batteries[d.target_index]
				expect_lt(absf(b.x() - d.pos.x), 24.0, "aligned at the dive")
				expect_eq(d.target_index, FLAK if from_left else RAIL, "first live battery on its way")
				dove = true
				break
			for b: SimBattery in sim.batteries:
				if not check(absf(b.x() - d.pos.x) >= 24.0, "no dive while not aligned"):
					return
		expect_true(dove, "drone dived")


func test_arrival_disables_for_six_seconds_then_restores() -> void:
	var sim := BattleSim.new(8)
	var d := _drone(sim, true)
	var arrived_tick := -1
	for _i: int in 1500:
		sim.step()
		for e: SimEvent in sim.drain_events():
			if e.type == SimEvent.Type.DRONE_ARRIVED:
				arrived_tick = e.tick
				expect_eq(e.battery, FLAK, "Flak hit")
		if arrived_tick >= 0:
			break
	if not expect_true(arrived_tick >= 0, "drone arrived"):
		return
	expect_false(d.alive, "drone consumed")
	var flak := sim.batteries[FLAK]
	expect_true(flak.is_emp_disabled(), "Flak disabled")
	expect_eq(flak.ammo, 14, "keeps its ammo")
	expect_false(flak.offline, "not offline")
	expect_true(sim.auto_battery(Vector2(140.0, 500.0)) != FLAK, "AUTO skips the disabled battery")
	expect_eq(sim.choose_battery(Vector2(140.0, 500.0), FLAK), sim.auto_battery(Vector2(140.0, 500.0)), "armed falls back")
	var disabled := 0
	while flak.is_emp_disabled() and disabled < 1000:
		sim.step()
		disabled += 1
	expect_true(absi(disabled - EMP_TICKS) <= 1, "disabled for 360 ticks (±1), got %d" % disabled)
	expect_true(flak.is_ready(), "auto-restored")
	expect_true(sim.cities_alive() == 6, "no cities harmed")


func test_drone_skips_a_disabled_battery() -> void:
	var sim := BattleSim.new(9)
	sim.apply_emp(FLAK)
	var d := _drone(sim, true)
	for _i: int in 1200:
		sim.step()
		if d.diving:
			break
	expect_true(d.diving, "dived")
	expect_eq(d.target_index, PLASMA, "passes the disabled Flak and dives at Plasma")


func test_drone_killed_mid_dive_disables_nothing() -> void:
	var sim := BattleSim.new(10)
	var d := _drone(sim, true)
	while not d.diving:
		sim.step()
	sim.run_ticks(20)
	expect_true(d.alive and d.diving, "mid-dive")
	sim.add_explosion(d.pos, 64.0, 0.25, 0.15, 0.35, 1, 0, PLASMA, 1.0)
	var events: Array[SimEvent] = []
	for _i: int in 400:
		sim.step()
		events.append_array(sim.drain_events())
	expect_false(d.alive, "drone destroyed")
	expect_eq(_events_of(events, SimEvent.Type.BATTERY_EMP).size(), 0, "no EMP")
	expect_false(sim.batteries[FLAK].is_emp_disabled(), "Flak fine")

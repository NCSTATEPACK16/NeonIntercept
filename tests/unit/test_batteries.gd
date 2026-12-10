extends NeonTestCase
## S1.3: Flak, Plasma Nova and Twin-Rail behaviour, AUTO selection, arming, EMP and offline.

const FLAK := 0
const PLASMA := 1
const RAIL := 2


func _events_of(events: Array[SimEvent], type: SimEvent.Type) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for e: SimEvent in events:
		if e.type == type:
			out.append(e)
	return out


func _dummy(sim: BattleSim, at: Vector2, hp: int = 1) -> SimEnemy:
	var enemy := sim.spawn_enemy(sim.icbm_def, at.x, SimEnemy.TargetKind.CITY, 0)
	enemy.pos = at
	enemy.speed = 0.0
	enemy.hp = hp
	return enemy


func test_battery_params_match_catalog() -> void:
	var sim := BattleSim.new(1)
	var expected := [
		[&"flak", 14, 0.22, 1500.0, 64.0, 0.25, 0.15, 0.35, 1, 1, 140.0],
		[&"plasma", 6, 1.10, 560.0, 118.0, 0.30, 1.40, 0.40, 2, 1, 720.0],
		[&"rail", 8, 0.55, 1150.0, 40.0, 0.18, 0.10, 0.25, 1, 2, 1300.0],
	]
	for i: int in 3:
		var d := sim.batteries[i].def
		var row: Array = expected[i]
		var actual := [d.id, d.ammo, d.cooldown, d.speed, d.blast_radius, d.grow, d.hold, d.fade, d.damage,
			d.warheads, d.silo_x]
		for k: int in row.size():
			expect_eq(actual[k], row[k], "%s field %d" % [d.id, k])
		expect_eq(sim.batteries[i].ammo, d.ammo, "%s starts full" % d.id)
	expect_eq(sim.batteries[RAIL].def.kill_score_mult, 1.5, "rail kill multiplier")


func test_cooldown_blocks_fire_until_elapsed() -> void:
	var sim := BattleSim.new(1)
	sim.fire(Vector2(140.0, 300.0), FLAK)
	sim.step()
	var flak := sim.batteries[FLAK]
	expect_false(flak.is_ready(), "flak cooling down after a shot")
	var cd := sim.cooldown_ticks_for(FLAK)
	expect_eq(cd, roundi(0.22 * 60.0), "flak cooldown ticks")
	# Firing armed during cooldown falls back to AUTO (another battery), never the cooling one.
	sim.fire(Vector2(140.0, 300.0), FLAK)
	sim.step()
	var fired := _events_of(sim.drain_events(), SimEvent.Type.FIRED)
	expect_eq(fired.size(), 2, "two shots fired")
	expect_eq(fired[1].battery, PLASMA, "fallback to the nearest ready battery")
	expect_true(fired[1].flag, "FIRED marks the fallback")
	expect_eq(flak.ammo, 13, "cooling flak didn't spend ammo")
	sim.run_ticks(cd)
	expect_true(flak.is_ready(), "flak ready once the cooldown elapsed")


func test_empty_magazine() -> void:
	var sim := BattleSim.new(1)
	var plasma := sim.batteries[PLASMA]
	plasma.ammo = 1
	sim.fire(Vector2(720.0, 300.0), PLASMA)
	sim.step()
	expect_eq(plasma.ammo, 0, "last round spent")
	sim.run_ticks(sim.cooldown_ticks_for(PLASMA) + 1)
	expect_false(plasma.is_ready(), "empty battery is not ready after cooldown")
	sim.drain_events()
	sim.fire(Vector2(720.0, 300.0), PLASMA)
	sim.step()
	var fired := _events_of(sim.drain_events(), SimEvent.Type.FIRED)
	expect_eq(fired.size(), 1, "shot still fires")
	expect_true(fired[0].battery != PLASMA, "but from another battery")
	for b: SimBattery in sim.batteries:
		b.ammo = 0
	sim.fire(Vector2(720.0, 300.0))
	sim.step()
	var events := sim.drain_events()
	expect_eq(_events_of(events, SimEvent.Type.FIRED).size(), 0, "nothing fires with every magazine empty")
	expect_eq(_events_of(events, SimEvent.Type.DRY_FIRE).size(), 1, "DRY_FIRE emitted")


func test_auto_selection_scenarios() -> void:
	var sim := BattleSim.new(1)
	expect_eq(sim.auto_battery(Vector2(100.0, 300.0)), FLAK, "A: far left -> flak")
	expect_eq(sim.auto_battery(Vector2(700.0, 300.0)), PLASMA, "B: centre -> plasma")
	expect_eq(sim.auto_battery(Vector2(1350.0, 300.0)), RAIL, "C: far right -> rail")
	expect_eq(sim.auto_battery(Vector2(430.0, 300.0)), FLAK, "D: |dx| tie flak/plasma -> more ammo (flak 14 > 6)")
	sim.batteries[FLAK].ammo = 3
	expect_eq(sim.auto_battery(Vector2(430.0, 300.0)), PLASMA, "E: tie, plasma now has more ammo")
	sim.batteries[FLAK].ammo = 14
	sim.batteries[FLAK].cooldown_ticks = 5
	expect_eq(sim.auto_battery(Vector2(100.0, 300.0)), PLASMA, "F: flak cooling -> next nearest (plasma)")
	sim.batteries[FLAK].cooldown_ticks = 0
	sim.apply_emp(PLASMA)
	expect_eq(sim.auto_battery(Vector2(720.0, 300.0)), FLAK, "G: plasma EMP'd, flak/rail tie -> more ammo (flak)")
	expect_true(sim.batteries[PLASMA].is_emp_disabled(), "EMP flag set")
	sim.set_battery_offline(RAIL)
	expect_eq(sim.auto_battery(Vector2(1300.0, 300.0)), FLAK, "H: rail offline, plasma EMP'd -> flak")
	sim.batteries[FLAK].ammo = 0
	expect_eq(sim.auto_battery(Vector2(1300.0, 300.0)), -1, "I: nothing ready")
	sim.run_ticks(roundi(Catalog.EMP_DISABLE_SECONDS / BattleSim.DT))
	expect_false(sim.batteries[PLASMA].is_emp_disabled(), "EMP wears off after 6 s")
	expect_eq(sim.batteries[PLASMA].ammo, 6, "EMP keeps the ammo")
	expect_eq(sim.auto_battery(Vector2(1300.0, 300.0)), PLASMA, "J: EMP over -> plasma again")


func test_armed_battery_and_selector() -> void:
	var weapons := Catalog.weapons()
	var sel := BatterySelector.new()
	expect_eq(sel.armed, BatterySelector.AUTO, "starts on AUTO")
	sel.arm(RAIL)
	expect_eq(sel.armed, RAIL, "arm rail")
	sel.arm(RAIL)
	expect_eq(sel.armed, BatterySelector.AUTO, "same silo again -> AUTO")
	sel.arm(FLAK)
	sel.set_auto()
	expect_eq(sel.armed, BatterySelector.AUTO, "Q -> AUTO")
	expect_eq(BatterySelector.silo_at(Vector2(150.0, 980.0), weapons), FLAK, "tap on the flak silo")
	expect_eq(BatterySelector.silo_at(Vector2(720.0, 1040.0), weapons), PLASMA, "tap on the plasma silo")
	expect_eq(BatterySelector.silo_at(Vector2(1300.0, 600.0), weapons), -1, "sky tap is not a silo")
	expect_eq(BatterySelector.silo_at(Vector2(420.0, 980.0), weapons), -1, "city is not a silo")
	var sim := BattleSim.new(1)
	sel.arm(RAIL)
	sim.queue_command(sel.command_for(Vector2(100.0, 300.0), sim.tick))
	sim.step()
	var fired := _events_of(sim.drain_events(), SimEvent.Type.FIRED)
	expect_eq(fired[0].battery, RAIL, "armed rail fires even though flak is nearer")
	expect_false(fired[0].flag, "no fallback")


func test_plasma_cloud_hold_timing() -> void:
	var sim := BattleSim.new(1)
	var def := sim.weapons[PLASMA]
	var center := Vector2(720.0, 400.0)
	var cloud := sim.add_explosion(center, def.blast_radius, def.grow, def.hold, def.fade, def.damage, 0, PLASMA, 1.0)
	var early := _dummy(sim, center + Vector2(400.0, 0.0))
	var late := _dummy(sim, center + Vector2(-400.0, 0.0))
	var entry_ticks := roundi((def.grow + 1.3) / BattleSim.DT)
	sim.run_ticks(entry_ticks - 1)
	expect_true(early.alive, "outside the cloud, untouched")
	early.pos = center + Vector2(20.0, 0.0)
	sim.step()
	expect_false(early.alive, "ICBM entering at hold t=1.3 s is destroyed")
	expect_eq(cloud.damage, 2, "plasma damage 2")
	sim.run_ticks(roundi(def.lifetime() / BattleSim.DT))
	expect_false(sim.explosions.has(cloud), "cloud has ended")
	late.pos = center
	sim.step()
	expect_true(late.alive, "ICBM arriving after the cloud ends survives")


func test_plasma_hits_each_entrant_once() -> void:
	var sim := BattleSim.new(1)
	var def := sim.weapons[PLASMA]
	var center := Vector2(720.0, 400.0)
	var a := _dummy(sim, center, 5)
	var b := _dummy(sim, center + Vector2(30.0, 0.0), 5)
	sim.add_explosion(center, def.blast_radius, def.grow, def.hold, def.fade, def.damage, 0, PLASMA, 1.0)
	sim.run_ticks(roundi(def.lifetime() / BattleSim.DT) + 2)
	expect_eq(a.hp, 3, "entrant A takes 2 once")
	expect_eq(b.hp, 3, "entrant B takes 2 once")


func test_twin_rail_salvo_converges_and_kills_two_hp() -> void:
	var sim := BattleSim.new(1)
	var target := Vector2(1000.0, 350.0)
	var dummy := _dummy(sim, target, 2)
	sim.fire(target, RAIL)
	sim.step()
	expect_eq(sim.interceptors.size(), 2, "two warheads")
	var w0 := sim.interceptors[0]
	var w1 := sim.interceptors[1]
	expect_eq(w0.flight_ticks, w1.flight_ticks, "identical flight time")
	expect_eq(w0.family_id, w1.family_id, "same family")
	var chord := (target - w0.start).normalized()
	var a0 := rad_to_deg(chord.angle_to((w0.control - w0.start).normalized()))
	var a1 := rad_to_deg(chord.angle_to((w1.control - w1.start).normalized()))
	expect_near(absf(a0), 14.0, 0.01, "warhead A launches at 14 deg")
	expect_near(a0, -a1, 0.01, "warheads mirrored")
	var mid0 := w0.position_at(0.5)
	var mid1 := w1.position_at(0.5)
	expect_true(mid0.distance_to(mid1) > 20.0, "the pair really diverge mid-flight")
	sim.drain_events()
	var explosions := 0
	for _i: int in 200:
		sim.step()
		var ev := _events_of(sim.drain_events(), SimEvent.Type.EXPLOSION)
		if not ev.is_empty():
			explosions = ev.size()
			break
	expect_eq(explosions, 2, "both warheads detonate in the same tick")
	sim.run_ticks(5)
	expect_false(dummy.alive, "two rail instances kill a 2-HP target")
	expect_eq(sim.score, roundi(25.0 * 1.5), "rail kill scores x1.5")


func test_battery_hit_goes_offline_until_next_wave() -> void:
	var sim := BattleSim.new(3)
	sim.start_wave(1, [] as Array[SimSpawn])
	var enemy := sim.spawn_enemy(sim.icbm_def, 720.0, SimEnemy.TargetKind.BATTERY, PLASMA)
	var travel := enemy.pos.distance_to(enemy.target_point) / enemy.speed / BattleSim.DT
	sim.run_ticks(ceili(travel) + 2)
	var plasma := sim.batteries[PLASMA]
	expect_true(plasma.offline, "hit battery offline")
	expect_eq(plasma.ammo, 0, "remaining ammo lost")
	expect_false(plasma.is_ready(), "offline battery not ready")
	expect_eq(sim.auto_battery(Vector2(720.0, 300.0)) != PLASMA, true, "AUTO skips offline battery")
	sim.start_wave(2, [] as Array[SimSpawn])
	expect_false(plasma.offline, "rebuilt at the next wave start")
	expect_eq(plasma.ammo, 6, "and reloaded")

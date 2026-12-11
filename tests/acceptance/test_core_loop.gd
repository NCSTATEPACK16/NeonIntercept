extends NeonTestCase
## S1.5 acceptance: boot Main.tscn, arm each battery by touch, intercept incoming ICBMs with all
## three, let scripted ICBMs destroy every city, and reach GAME_OVER (state machine + WebHooks).
## Also: one touch fires exactly one interceptor; two touch indices fire two.

const FLAK := 0
const PLASMA := 1
const RAIL := 2
const SEED := 4242
const LEAD_TICKS := 4
const ENGAGE_Y := 380.0
const CITY_WAVE_TICK := 900

var _events: Array[SimEvent] = []


## World (playfield) point → window pixels, the space Input.parse_input_event expects.
func _to_window(main: Main, world: Vector2) -> Vector2:
	return main.get_viewport().get_final_transform() * (main.get_canvas_transform() * world)


func _collect(events: Array[SimEvent]) -> void:
	_events.append_array(events)


func _count(type: SimEvent.Type) -> int:
	var n := 0
	for e: SimEvent in _events:
		if e.type == type:
			n += 1
	return n


func _touch(main: Main, world: Vector2, index: int = 0, pressed: bool = true) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.pressed = pressed
	ev.position = _to_window(main, world)
	Input.parse_input_event(ev)


func _tap(main: Main, world: Vector2, index: int = 0) -> void:
	_touch(main, world, index, true)
	_touch(main, world, index, false)
	Input.flush_buffered_events()
	await wait_frames(1)


func _click(main: Main, world: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.device = 0
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = _to_window(main, world)
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	await wait_frames(1)


func _boot(plan: Array[SimSpawn]) -> Main:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if main == null:
		return null
	await wait_frames(2)
	main.run.auto_step = false
	main.run.start_run(SEED, plan)
	_events.clear()
	main.run.sim_events.connect(_collect)
	return main


## Aims where `enemy` will be when an interceptor from `battery` arrives (plus a few ticks of growth).
func _lead(sim: BattleSim, battery: int, enemy: SimEnemy) -> Vector2:
	var b := sim.batteries[battery]
	var guess := enemy.pos
	for _i: int in 3:
		var flight := roundi(b.launch_point().distance_to(guess) / b.def.speed / BattleSim.DT)
		guess = enemy.pos + enemy.heading() * enemy.speed * BattleSim.DT * float(flight + LEAD_TICKS)
	return guess


func _advance_until(main: Main, predicate: Callable, limit: int) -> bool:
	for _i: int in limit:
		if predicate.call():
			return true
		main.run.advance_ticks(1)
	return bool(predicate.call())


func test_core_loop_intercepts_then_game_over() -> void:
	var icbm := Catalog.icbm()
	var plan: Array[SimSpawn] = [
		SimSpawn.new(0, icbm, 200.0, SimEnemy.TargetKind.CITY, 0),
		SimSpawn.new(0, icbm, 720.0, SimEnemy.TargetKind.CITY, 3),
		SimSpawn.new(0, icbm, 1250.0, SimEnemy.TargetKind.CITY, 5),
	]
	for city: int in Catalog.CITY_XS.size():
		plan.append(SimSpawn.new(CITY_WAVE_TICK + city * 20, icbm, Catalog.CITY_XS[city], SimEnemy.TargetKind.CITY, city))
	var main := await _boot(plan)
	if not expect_true(main != null, "Main boots"):
		return
	expect_eq(main.run.state, RunController.State.PLAYING, "TITLE stub starts the run")
	expect_eq(WebHooks.last_state, "PLAYING", "WebHooks PLAYING")
	var sim := main.run.sim
	main.run.advance_ticks(2)
	expect_eq(sim.enemies.size(), 3, "three incoming ICBMs")
	var targets: Array[SimEnemy] = []
	targets.assign(sim.enemies)
	expect_true(_advance_until(main, func() -> bool: return targets[0].pos.y >= ENGAGE_Y, 900), "ICBMs descend")
	var order: Array[int] = [FLAK, PLASMA, RAIL]
	for i: int in order.size():
		var battery := order[i]
		await _tap(main, Vector2(sim.batteries[battery].x(), 1000.0))
		expect_eq(main.run.selector.armed, battery, "touching silo %d arms it" % battery)
		await _tap(main, _lead(sim, battery, targets[i]))
		main.run.advance_ticks(1)
	var fired_batteries: Dictionary = {}
	for e: SimEvent in _events:
		if e.type == SimEvent.Type.FIRED:
			fired_batteries[e.battery] = true
			expect_false(e.flag, "armed battery %d fired without fallback" % e.battery)
	expect_eq(fired_batteries.size(), 3, "all three batteries fired")
	expect_eq(main.shots_fired(), 3, "three shots")
	expect_true(_advance_until(main, func() -> bool: return _count(SimEvent.Type.ENEMY_DESTROYED) >= 3, 240),
		"all three ICBMs intercepted")
	expect_eq(sim.score, 25 + 25 + roundi(25.0 * 1.5), "score = base points, Rail kill x1.5")
	expect_eq(sim.cities_alive(), 6, "no city lost to the intercepted wave")
	expect_true(_advance_until(main, func() -> bool: return main.run.state == RunController.State.GAME_OVER, 2400),
		"scripted ICBMs destroy every city -> GAME_OVER")
	expect_eq(_count(SimEvent.Type.CITY_DESTROYED), 6, "six CITY_DESTROYED events")
	expect_eq(_count(SimEvent.Type.GAME_OVER), 1, "one GAME_OVER event")
	expect_eq(sim.cities_alive(), 0, "no cities left")
	expect_eq(WebHooks.last_state, "GAME_OVER", "WebHooks GAME_OVER")
	# Shots are refused after game over; a tap after the retry delay restarts.
	await _tap(main, Vector2(720.0, 400.0))
	main.run.advance_ticks(1)
	expect_eq(main.run.state, RunController.State.GAME_OVER, "tap during the retry delay doesn't restart")
	main.run.advance_ticks(roundi(Catalog.RETRY_DELAY_SECONDS / BattleSim.DT))
	await _tap(main, Vector2(720.0, 400.0))
	expect_eq(main.run.state, RunController.State.WAVE_INTRO, "tap after game over restarts into the wave intro")
	expect_eq(main.run.wave_number, 1, "restart begins at wave 1")
	main.run.advance_ticks(roundi(Catalog.WAVE_INTRO_SECONDS / BattleSim.DT))
	expect_eq(main.run.state, RunController.State.PLAYING, "tap after game over restarts")
	expect_true(main.run.sim != sim, "fresh sim")
	expect_eq(main.run.sim.cities_alive(), 6, "cities rebuilt")
	expect_eq(WebHooks.last_state, "PLAYING", "WebHooks PLAYING again")


func test_wave_clear_then_next_wave() -> void:
	var icbm := Catalog.icbm()
	var plan: Array[SimSpawn] = [SimSpawn.new(0, icbm, 300.0, SimEnemy.TargetKind.CITY, 0)]
	var main := await _boot(plan)
	if main == null:
		fail("Main boots")
		return
	expect_true(_advance_until(main, func() -> bool: return main.run.state == RunController.State.WAVE_CLEAR, 1500),
		"wave clears when everything spawned has resolved")
	expect_eq(WebHooks.last_state, "PLAYING", "WAVE_CLEAR still reads PLAYING on the page")
	expect_true(_advance_until(main, func() -> bool: return main.run.state == RunController.State.DRAFT, 400),
		"the tally leads to the draft")
	expect_true(main.run.pick(0), "take a card (the draft waits for the player since S3.4)")
	expect_true(_advance_until(main, func() -> bool: return main.run.sim.wave == 2, 400), "next wave starts")
	expect_eq(main.run.state, RunController.State.PLAYING, "back to PLAYING")


func test_one_touch_fires_exactly_one_interceptor() -> void:
	var main := await _boot([] as Array[SimSpawn])
	if main == null:
		fail("Main boots")
		return
	main.run.start_run(SEED)
	await _tap(main, Vector2(500.0, 300.0))
	main.run.advance_ticks(1)
	expect_eq(main.shots_fired(), 1, "one touch -> one shot (its emulated mouse event is ignored)")
	await _click(main, Vector2(500.0, 300.0))
	main.run.advance_ticks(1)
	expect_eq(main.shots_fired(), 1, "browser compatibility click within 600 ms is ignored")
	_touch(main, Vector2(300.0, 300.0), 0)
	_touch(main, Vector2(1100.0, 300.0), 1)
	Input.flush_buffered_events()
	await wait_frames(1)
	main.run.advance_ticks(1)
	expect_eq(main.shots_fired(), 3, "two simultaneous touch indices fire two")
	_touch(main, Vector2(300.0, 300.0), 0, false)
	_touch(main, Vector2(1100.0, 300.0), 1, false)
	Input.flush_buffered_events()
	await wait_frames(1)
	main.run.advance_ticks(1)
	expect_eq(main.shots_fired(), 3, "releases never fire")
	expect_eq(WebHooks.last_shots, 3, "__NEON_SHOTS mirrors the sim's FIRED events")

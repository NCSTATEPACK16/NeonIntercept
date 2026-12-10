extends NeonTestCase
## S2.5: the run flow WAVE_INTRO → PLAYING → WAVE_CLEAR → TALLY → DRAFT → next wave, the W15
## Carrier finale into VICTORY, and the WebHooks states the page sees.

const SEED := 2025

var _states: Array[RunController.State] = []
var _hooks: PackedStringArray = PackedStringArray()


func _on_state(s: RunController.State) -> void:
	_states.append(s)
	_hooks.append(WebHooks.last_state)


func _controller() -> RunController:
	var run := RunController.new()
	run.auto_step = false
	run.state_changed.connect(_on_state)
	_states.clear()
	_hooks = PackedStringArray()
	return run


## A "hand of god" defender: blasts every non-boss threat once it is on screen and chips at the
## boss's vulnerable part, so the flow can be driven without a bot.
func _defend(sim: BattleSim) -> void:
	for e: SimEnemy in sim.enemies:
		if e.pos.y <= 0.0 or e.pos.x < 0.0 or e.pos.x > Catalog.FIELD_SIZE.x:
			continue
		var boss := e as SimBoss
		if boss == null:
			sim.add_explosion(e.pos, 20.0, 0.05, 0.05, 0.05, 5, 0, 0, 1.0)
		elif sim.tick % 20 == 0:
			sim.add_explosion(e.pos + boss.aim_offset(), 6.0, 0.05, 0.05, 0.05, 1, 0, 0, 1.0)


func test_wave_flow_states_and_hooks() -> void:
	var run := _controller()
	run.start_run(SEED)
	expect_eq(run.state, RunController.State.WAVE_INTRO, "a run opens with the wave intro")
	expect_eq(WebHooks.last_state, "PLAYING", "intro reads PLAYING on the page")
	expect_eq(run.sim.wave, 0, "combat hasn't started")
	expect_eq(run.wave_number, 1, "introducing wave 1")
	var guard := 0
	while run.wave_number < 3 and guard < 20000:
		_defend(run.sim)
		run.advance_ticks(1)
		guard += 1
	var expected: Array[RunController.State] = [RunController.State.WAVE_INTRO, RunController.State.PLAYING,
		RunController.State.WAVE_CLEAR, RunController.State.TALLY, RunController.State.DRAFT,
		RunController.State.WAVE_INTRO, RunController.State.PLAYING, RunController.State.WAVE_CLEAR,
		RunController.State.TALLY, RunController.State.DRAFT, RunController.State.WAVE_INTRO]
	expect_eq(_states, expected, "state order over two waves")
	expect_eq(_hooks, PackedStringArray(["PLAYING", "PLAYING", "PLAYING", "PLAYING", "DRAFT", "PLAYING", "PLAYING",
		"PLAYING", "PLAYING", "DRAFT", "PLAYING"]), "WebHooks states")
	expect_eq(run.sim.stats.waves_cleared, 2, "two tallies")
	run.free()


func test_shots_refused_during_tally_and_draft() -> void:
	var run := _controller()
	run.start_run(SEED, [SimSpawn.new(0, Catalog.icbm(), 300.0, SimEnemy.TargetKind.CITY, 0)])
	var guard := 0
	while run.state != RunController.State.TALLY and guard < 5000:
		_defend(run.sim)
		run.advance_ticks(1)
		guard += 1
	expect_eq(run.state, RunController.State.TALLY, "reached the tally")
	run.handle_tap(Vector2(700.0, 300.0))
	run.advance_ticks(1)
	expect_eq(run.shots_fired(), 0, "no shot during the tally")
	run.free()


func test_carrier_finale_then_victory() -> void:
	var run := _controller()
	run.start_run(SEED, [] as Array[SimSpawn], 15)
	var finale := false
	var finale_wave_active := false
	var guard := 0
	var carrier_seen := false
	while not run.is_run_over() and guard < 60 * 300:
		_defend(run.sim)
		for e: SimEnemy in run.sim.enemies:
			if e is SimCarrier:
				carrier_seen = true
		run.advance_ticks(1)
		if not finale and run.sim.stats.kills > 0:
			var any_carrier := false
			for e: SimEnemy in run.sim.enemies:
				if e is SimCarrier:
					any_carrier = true
			if carrier_seen and not any_carrier:
				finale = true
				finale_wave_active = run.state == RunController.State.PLAYING
		guard += 1
	expect_true(carrier_seen, "W15 brings the Orbital Carrier")
	expect_true(finale, "the carrier was destroyed")
	expect_true(finale_wave_active, "the wave was still in combat when the carrier fell")
	expect_eq(run.state, RunController.State.VICTORY, "VICTORY after the core kill and the wave clear")
	expect_eq(WebHooks.last_state, "VICTORY", "WebHooks VICTORY")
	var tail: Array[RunController.State] = []
	tail.assign(_states.slice(_states.size() - 3))
	expect_eq(tail, [RunController.State.WAVE_CLEAR, RunController.State.TALLY, RunController.State.VICTORY] as Array[RunController.State],
		"clear → tally → victory")
	run.handle_tap(Vector2(700.0, 300.0))
	expect_eq(run.state, RunController.State.VICTORY, "tap during the retry delay doesn't restart")
	run.advance_ticks(roundi(Catalog.RETRY_DELAY_SECONDS / BattleSim.DT))
	run.handle_tap(Vector2(700.0, 300.0))
	expect_eq(run.state, RunController.State.WAVE_INTRO, "tap after victory starts a new run")
	expect_eq(run.wave_number, 1, "from wave 1")
	run.free()


func test_finale_event_is_emitted() -> void:
	var run := _controller()
	var seen: Array[SimEvent.Type] = []
	run.sim_events.connect(func(events: Array[SimEvent]) -> void:
		for e: SimEvent in events:
			if e.type == SimEvent.Type.FINALE or e.type == SimEvent.Type.BOSS_DEFEATED:
				seen.append(e.type))
	run.start_run(SEED, [] as Array[SimSpawn], 15)
	var guard := 0
	while not run.is_run_over() and guard < 60 * 300:
		_defend(run.sim)
		run.advance_ticks(1)
		guard += 1
	expect_eq(seen, [SimEvent.Type.FINALE, SimEvent.Type.BOSS_DEFEATED] as Array[SimEvent.Type], "FINALE then BOSS_DEFEATED, once")
	run.free()

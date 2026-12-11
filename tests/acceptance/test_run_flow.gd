extends NeonTestCase
## S2.5: the run flow WAVE_INTRO → PLAYING → WAVE_CLEAR → TALLY → DRAFT → next wave, the W15
## Carrier finale into VICTORY, and the WebHooks states the page sees.
## S3.4: the original harness flow through Main and the real UI: wave 1 → tally → draft → a touch on
## a specific card → the upgrade is in the Modifiers and live → wave 2 → city losses → GAME_OVER.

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
	var waited := false
	while run.wave_number < 3 and guard < 20000:
		if run.state == RunController.State.DRAFT:
			if not waited:
				# The draft waits for the player: it never continues on its own.
				run.advance_ticks(600)
				expect_eq(run.state, RunController.State.DRAFT, "the draft waits for a pick")
				waited = true
			expect_true(run.pick(0), "pick card 1")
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


# ---------------------------------------------------------------- S3.4 through Main and the UI

## A run seed whose first draft (all cities standing) offers Wider Warheads: the draft has its own
## RNG, so this only depends on the seed.
func _seed_offering(id: StringName) -> int:
	for candidate: int in range(1, 500):
		for d: UpgradeDef in Draft.new(candidate).offer(Modifiers.new(), 0):
			if d.id == id:
				return candidate
	return -1


func _touch_screen(main: Main, at: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressed
	ev.position = main.get_viewport().get_final_transform() * at
	Input.parse_input_event(ev)


func test_wave1_draft_touch_upgrade_wave2_then_game_over() -> void:
	var seed_value := _seed_offering(&"wide_warheads")
	if not expect_gt(float(seed_value), 0.0, "found a seed whose first draft offers Wider Warheads"):
		return
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(2)
	var run := main.run
	run.auto_step = false
	run.state_changed.connect(_on_state)
	_states.clear()
	_hooks = PackedStringArray()
	run.start_run(seed_value)
	var guard := 0
	# Wave 1 by injected commands: fire a Flak shot at every threat once it is low enough.
	var shot_at: Dictionary = {}
	while run.state != RunController.State.WAVE_CLEAR and guard < 60 * 60:
		for e: SimEnemy in run.sim.enemies:
			if e.pos.y > 300.0 and not shot_at.has(e.id):
				shot_at[e.id] = true
				run.sim.queue_command(FireCommand.new(run.sim.tick, FireCommand.AUTO, e.predict(30, BattleSim.DT)))
		run.advance_ticks(1)
		guard += 1
	expect_eq(run.state, RunController.State.WAVE_CLEAR, "wave 1 cleared")
	expect_eq(run.sim.wave, 1, "it was wave 1")
	expect_eq(run.sim.cities_alive(), 6, "no city lost (the draft has no Rebuild rule in play)")
	while run.state != RunController.State.DRAFT and guard < 60 * 80:
		run.advance_ticks(1)
		guard += 1
	expect_true(_states.has(RunController.State.TALLY), "TALLY came first")
	expect_eq(run.state, RunController.State.DRAFT, "DRAFT")
	expect_eq(WebHooks.last_state, "DRAFT", "WebHooks DRAFT")
	await wait_frames(2)
	var offer := run.sim.draft.current
	var index := -1
	for i: int in offer.size():
		if offer[i].id == &"wide_warheads":
			index = i
	if not expect_true(index >= 0, "Wider Warheads is on the table"):
		return
	expect_true(main.draft_screen.visible, "the draft screen is up")
	expect_eq(main.draft_screen.cards[index].def.id, &"wide_warheads", "its card shows it")
	var card_rect := Rect2(main.draft_screen.cards[index].position, DraftCard.SIZE)
	expect_true(card_rect.size.x >= 300.0 and card_rect.size.y >= 420.0, "cards are at least 300 × 420")
	var radius_before := run.sim.batteries[0].def.blast_radius
	_touch_screen(main, main.draft_screen.card_center(index), true)
	_touch_screen(main, main.draft_screen.card_center(index), false)
	Input.flush_buffered_events()
	await wait_frames(2)
	expect_eq(run.sim.mods.stacks_of(&"wide_warheads"), 1, "the touched card's upgrade is in the Modifiers")
	expect_eq(run.sim.mods.stack_list.size(), 1, "exactly one upgrade taken (no double pick)")
	expect_near(run.sim.mods.blast_mult, 1.25, 0.0001, "blast multiplier ×1.25")
	expect_near(run.sim.batteries[0].def.blast_radius, radius_before * 1.25, 0.001, "Flak blast radius grew")
	expect_eq(run.state, RunController.State.WAVE_INTRO, "on to the next wave intro")
	expect_eq(run.wave_number, 2, "wave 2 is next")
	while run.state != RunController.State.PLAYING and guard < 60 * 90:
		run.advance_ticks(1)
		guard += 1
	expect_eq(run.sim.wave, 2, "wave 2 started")
	expect_eq(WebHooks.last_state, "PLAYING", "WebHooks PLAYING")
	run.sim.fire(Vector2(400.0, 400.0), 0)
	var blast: SimExplosion = null
	for _i: int in 120:
		run.advance_ticks(1)
		for x: SimExplosion in run.sim.explosions:
			if x.owner_battery == 0:
				blast = x
		if blast != null:
			break
	if expect_true(blast != null, "a wave-2 Flak blast"):
		expect_near(blast.max_radius, 64.0 * 1.25, 0.001, "the live blast is 64 × 1.25 = 80 px")
	for city: int in Catalog.CITY_XS.size():
		run.sim.strike_city(city)
	run.advance_ticks(1)
	expect_eq(run.state, RunController.State.GAME_OVER, "every city lost: GAME_OVER")
	expect_eq(WebHooks.last_state, "GAME_OVER", "WebHooks GAME_OVER")


func test_draft_keys_and_reroll_button() -> void:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(2)
	var run := main.run
	run.auto_step = false
	run.start_run(SEED, [SimSpawn.new(0, Catalog.icbm(), 300.0, SimEnemy.TargetKind.CITY, 0)])
	var guard := 0
	while run.state != RunController.State.DRAFT and guard < 5000:
		_defend(run.sim)
		run.advance_ticks(1)
		guard += 1
	expect_eq(run.state, RunController.State.DRAFT, "reached the draft")
	await wait_frames(1)
	var before := run.sim.draft.current.duplicate()
	var reroll_at := main.draft_screen.reroll_rect.get_center()
	expect_eq(main.draft_screen.hit(reroll_at), DraftScreen.HIT_REROLL, "the reroll button is hit-testable")
	expect_true(main.draft_screen.reroll_rect.size.y >= 88.0, "reroll button ≥ 88 px tall")
	_touch_screen(main, reroll_at, true)
	Input.flush_buffered_events()
	await wait_frames(1)
	expect_eq(run.sim.draft.rerolls_left, 0, "touching REROLL used the reroll")
	expect_eq(run.state, RunController.State.DRAFT, "still drafting")
	expect_eq(run.sim.draft.current.size(), 3, "a full new offer")
	expect_eq(run.sim.draft.drafts, 1, "the reroll re-dealt the same draft")
	expect_eq(before.size(), 3, "the first offer was full")
	var key := InputEventAction.new()
	key.action = &"restart"
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await wait_frames(1)
	expect_eq(run.sim.draft.rerolls_left, 0, "R with no reroll left changes nothing")
	var third := run.sim.draft.current[2]
	var pick_key := InputEventAction.new()
	pick_key.action = &"arm_rail"
	pick_key.pressed = true
	Input.parse_input_event(pick_key)
	Input.flush_buffered_events()
	await wait_frames(2)
	expect_eq(run.sim.mods.stacks_of(third.id), 1, "key 3 took the third card")
	expect_eq(run.state, RunController.State.WAVE_INTRO, "and the run moved on")
	expect_eq(run.selector.armed, -1, "draft keys don't arm batteries")

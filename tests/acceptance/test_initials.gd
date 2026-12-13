extends NeonTestCase
## v3.3 (D044): a top-10 run lands on the board at game over under the last initials. The run-over
## screen shows the initials editor: taps on a slot and keys rename the entry (saved at once), R
## still retries until the editor has keyboard focus, and Enter releases it.


func _touch_screen(main: Main, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressed
		ev.position = main.get_viewport().get_final_transform() * at
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _key(keycode: Key, unicode: int = 0) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.unicode = unicode if pressed else 0
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _lose_with(main: Main, score: int) -> void:
	main.run.sim.score = score
	for c: int in Catalog.CITY_XS.size():
		main.run.sim.strike_city(c)
	main.run.advance_ticks(1 + roundi(Catalog.RETRY_DELAY_SECONDS / BattleSim.DT))


func _board_initials(rank: int) -> String:
	return str((SaveStore.game.leaderboard()[rank] as Dictionary)["initials"])


func test_initials_entry_after_a_top_ten_run() -> void:
	SaveStore.use_path(SaveStore.path)
	SaveStore.game = SaveGame.new()
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(2)
	main.run.auto_step = false
	main.start_mode(RunModes.Mode.RUN)
	_lose_with(main, 0)
	expect_eq(int(main.mode_panel.last_result["rank"]), -1, "a zero run doesn't rank")
	expect_true(main.mode_panel.entry == null, "no editor")
	main.start_mode(RunModes.Mode.RUN)
	_lose_with(main, 4200)
	await wait_frames(1)
	expect_eq(int(main.mode_panel.last_result["rank"]), 0, "ranked first")
	expect_true(main.mode_panel.editing(), "the editor is up")
	expect_eq(_board_initials(0), "AAA", "on the board already, default initials")
	# v3.4 (D046): the new best run's replay is saved for the title.
	var saved := ReplayLog.decode(SaveStore.game.replay())
	if expect_true(saved != null, "the best run's replay is saved"):
		expect_eq(saved.run_seed, main.run.sim.run_seed, "under the run's seed")
		expect_eq(saved.mode, RunModes.Mode.RUN, "and mode")
	expect_true(main.run.attract_replay != null, "and handed to the attract")
	# Top half of the first slot steps A -> B and saves.
	var slot := main.mode_panel.slot_rect(0)
	_touch_screen(main, slot.get_center() - Vector2(0.0, slot.size.y * 0.3))
	await wait_frames(1)
	expect_eq(main.run.state, RunController.State.GAME_OVER, "a slot tap doesn't retry")
	expect_eq(_board_initials(0), "BAA", "tap renamed the entry")
	var disk := SaveGame.new()
	disk.load_from(SaveStore.path)
	expect_eq(str((disk.leaderboard()[0] as Dictionary)["initials"]), "BAA", "and saved it")
	# Bottom half steps down.
	_touch_screen(main, main.mode_panel.slot_rect(1).get_center() + Vector2(0.0, slot.size.y * 0.3))
	await wait_frames(1)
	expect_eq(_board_initials(0), "B9A", "down from A wraps to 9")
	# Focused (by the taps): letters type from the cursor (slot 1) and R types instead of retrying.
	_key(KEY_LEFT)
	_key(KEY_R, "R".unicode_at(0))
	_key(KEY_E, "E".unicode_at(0))
	_key(KEY_X, "X".unicode_at(0))
	await wait_frames(1)
	expect_eq(main.run.state, RunController.State.GAME_OVER, "R typed, no retry")
	expect_eq(_board_initials(0), "REX", "typed initials saved")
	_key(KEY_ENTER)
	await wait_frames(1)
	expect_false(main.mode_panel.entry.focused, "Enter releases the keyboard")
	_key(KEY_R, "R".unicode_at(0))
	await wait_frames(1)
	expect_eq(main.run.state, RunController.State.WAVE_INTRO, "then R retries as before")
	expect_eq(SaveStore.game.initials(), "REX", "remembered for next time")
	_lose_with(main, 9000)
	await wait_frames(1)
	expect_eq(int(main.mode_panel.last_result["rank"]), 0, "a new best")
	expect_eq(main.mode_panel.entry.text(), "REX", "the editor starts from the last initials")
	expect_eq(_board_initials(0), "REX", "and so does the entry")
	expect_eq(_board_initials(1), "REX", "the older run keeps its name")
	expect_false(main.mode_panel.entry.focused, "a fresh editor starts unfocused")
	_key(KEY_RIGHT)
	await wait_frames(1)
	expect_true(main.mode_panel.entry.focused, "an arrow key focuses it")
	_key(KEY_UP)
	await wait_frames(1)
	expect_eq(_board_initials(0), "RFX", "Up steps the cursor letter (slot 2: E -> F)")

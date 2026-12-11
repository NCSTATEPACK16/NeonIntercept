extends NeonTestCase
## S3.5: every mode is startable from Main (the minimal mode buttons on the run-over screen), runs
## are recorded through the SaveStore autoload (pointed at a throwaway file by the test runner), and
## Endless stays locked until a victory.


func _touch_screen(main: Main, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressed
		ev.position = main.get_viewport().get_final_transform() * at
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _lose(main: Main) -> void:
	for c: int in Catalog.CITY_XS.size():
		main.run.sim.strike_city(c)
	main.run.advance_ticks(1 + roundi(Catalog.RETRY_DELAY_SECONDS / BattleSim.DT))


func test_modes_from_the_run_over_screen() -> void:
	SaveStore.use_path(SaveStore.path)
	SaveStore.game = SaveGame.new()
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(2)
	main.run.auto_step = false
	expect_false(main.start_mode(RunModes.Mode.ENDLESS), "Endless is locked before a victory")
	expect_true(main.start_mode(RunModes.Mode.RUN), "DEPLOY starts")
	_lose(main)
	expect_eq(main.run.state, RunController.State.GAME_OVER, "game over")
	expect_eq(int(SaveStore.game.records()["runs"]), 1, "the run was recorded")
	expect_eq(SaveStore.game.history().size(), 1, "and added to the history")
	expect_true(FileAccess.file_exists(SaveStore.path), "and saved to disk")
	await wait_frames(1)
	expect_true(main.mode_panel.showing(), "mode buttons after the retry delay")
	var endless_at := main.mode_panel.button_rect(2).get_center()
	_touch_screen(main, endless_at)
	await wait_frames(1)
	expect_eq(main.run.state, RunController.State.GAME_OVER, "tapping the locked ENDLESS does nothing")
	_touch_screen(main, main.mode_panel.button_rect(1).get_center())
	await wait_frames(1)
	expect_eq(main.run.mode, RunModes.Mode.DAILY, "DAILY STRIKE started by touch")
	expect_eq(main.run.sim.run_seed, RunModes.daily_seed(SaveStore.utc_date()), "seeded by today's UTC date")
	expect_eq(main.run.state, RunController.State.WAVE_INTRO, "a fresh run")
	_lose(main)
	expect_eq(int(SaveStore.game.daily()["official_score"]), main.run.sim.score, "first Daily attempt is official")
	expect_eq(str(main.mode_panel.last_result["daily"]), SaveGame.DAILY_OFFICIAL, "the panel knows")
	main.run.restart()
	_lose(main)
	expect_eq(str(main.mode_panel.last_result["daily"]), SaveGame.DAILY_PRACTICE, "the retry is practice")
	SaveStore.record_run(1, 15, true, 1, 1, SaveGame.MODE_RUN)
	expect_true(SaveStore.game.endless_unlocked(), "a victory unlocks Endless")
	await wait_frames(1)
	_touch_screen(main, endless_at)
	await wait_frames(1)
	expect_eq(main.run.mode, RunModes.Mode.ENDLESS, "ENDLESS starts by touch once unlocked")
	expect_eq(main.hud.wave_label.text, "ENDLESS  WAVE 1", "HUD shows the mode")
	var reloaded := SaveGame.new()
	expect_eq(reloaded.load_from(SaveStore.path), "file", "the save on disk loads")
	expect_eq(int(reloaded.records()["runs"]), 4, "with every recorded run")

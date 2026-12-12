extends NeonTestCase
## V2.1 title screen and attract mode: boot shows TITLE over a bot-played battle that never counts
## shots or leaves TITLE; DEPLOY sits where the web smoke taps (centre, 55 % height); a tap there
## starts wave 1 (PLAYING on the page) and the title fades out; ENDLESS stays locked.

const SEED := 4242


func _boot() -> Main:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	await wait_frames(2)
	return main


func test_boot_shows_title_over_attract() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	expect_eq(main.run.state, RunController.State.TITLE, "TITLE")
	expect_true(main.run.attract, "attract battle running")
	expect_eq(WebHooks.last_state, "TITLE", "WebHooks TITLE")
	expect_eq(main.run.wave_number, Catalog.ATTRACT_WAVES[0], "first attract wave")
	expect_true(main.title_screen.visible, "title screen visible")
	expect_false(main.run.accepts_fire(), "no player fire on the title")


func test_attract_bot_plays_without_counting_shots() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	main.run.auto_step = false
	_fired = 0
	main.run.sim_events.connect(_count_fired)
	for _i: int in 900:
		main._drive_attract()
		main.run.advance_ticks(1)
	expect_gt(float(_fired), 0.0, "the bot is firing")
	expect_eq(main.shots_fired(), 0, "attract shots are not the player's")
	expect_eq(main.run.state, RunController.State.TITLE, "still TITLE")


var _fired: int = 0


func _count_fired(events: Array[SimEvent]) -> void:
	for e: SimEvent in events:
		if e.type == SimEvent.Type.FIRED:
			_fired += 1


func test_attract_restarts_without_leaving_title() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	var run := main.run
	run.auto_step = false
	run.start_attract(SEED, Catalog.ATTRACT_WAVES[0])
	var first := run.sim
	# The demo wave is cleared at once: the attract run ends and restarts on the next wave.
	first.enemies.clear()
	first.interceptors.clear()
	first.scheduled.clear()
	first._spawns.clear()
	var states: Array[String] = []
	var guard := 0
	while run.sim == first and guard < 60 * 30:
		main._drive_attract()
		run.advance_ticks(1)
		states.append(WebHooks.last_state)
		guard += 1
	expect_true(run.sim != first, "a new attract run started")
	expect_eq(run.state, RunController.State.TITLE, "still TITLE")
	expect_eq(run.wave_number, RunController.next_attract_wave(Catalog.ATTRACT_WAVES[0]), "next attract wave")
	expect_false(states.has("PLAYING"), "the page never left TITLE")


func test_next_attract_wave_wraps() -> void:
	var last := Catalog.ATTRACT_WAVES[Catalog.ATTRACT_WAVES.size() - 1]
	expect_eq(RunController.next_attract_wave(last), Catalog.ATTRACT_WAVES[0], "wraps")
	expect_eq(RunController.next_attract_wave(999), Catalog.ATTRACT_WAVES[0], "unknown wave starts over")


func test_deploy_where_the_smoke_taps() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	var title := main.title_screen
	title.time = TitleScreen.MENU_DELAY + TitleScreen.MENU_IN
	title.fade = 1.0
	var view := main.get_viewport_rect().size
	var smoke_tap := Vector2(view.x * 0.5, view.y * 0.55)
	expect_eq(title.hit(smoke_tap), RunModes.Mode.RUN, "the smoke tap lands on DEPLOY")
	expect_eq(title.hit(Vector2(40.0, 40.0)), -1, "top-left is not a button")
	main._tap(smoke_tap)
	expect_eq(main.run.state, RunController.State.WAVE_INTRO, "DEPLOY opens wave 1")
	expect_false(main.run.attract, "attract over")
	expect_eq(main.run.wave_number, 1, "wave 1")
	expect_eq(WebHooks.last_state, "PLAYING", "WebHooks PLAYING")
	expect_eq(title.hit(smoke_tap), -1, "the title no longer takes taps")
	await wait_frames(4)
	expect_lt(title.fade, 1.0, "the title is fading out")


func test_tap_during_build_in_skips_it() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	var title := main.title_screen
	title.replay()
	title.fade = 1.0
	expect_false(title.interactive(), "menu not up during the build-in")
	main._tap(Vector2(40.0, 200.0))
	expect_eq(main.run.state, RunController.State.TITLE, "a tap off the buttons only skips the build-in")
	expect_true(title.interactive(), "menu up after the skip")
	expect_true(main.title_logo.time >= TitleLogo.build_seconds(), "logo landed")


func test_deploy_during_build_in() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	main.title_screen.replay()
	main.title_screen.fade = 1.0
	var view := main.get_viewport_rect().size
	main._tap(Vector2(view.x * 0.5, view.y * 0.55))
	expect_eq(main.run.state, RunController.State.WAVE_INTRO, "DEPLOY works before the menu has drawn in")


func test_endless_locked_on_title() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	if SaveStore.game.endless_unlocked():
		return
	var title := main.title_screen
	title.time = TitleScreen.MENU_DELAY + TitleScreen.MENU_IN
	title.fade = 1.0
	var endless := title.button_rect(2).get_center()
	expect_eq(title.hit(endless), RunModes.Mode.ENDLESS, "the ENDLESS button is hit")
	main._tap(endless)
	expect_eq(main.run.state, RunController.State.TITLE, "locked ENDLESS refused: still TITLE")


func test_title_layout_clear_of_logo_and_top_left() -> void:
	var main := await _boot()
	if not expect_true(main != null, "Main boots"):
		return
	var title := main.title_screen
	var logo_bottom := main.title_logo.center().y + TitleLogo.TITLE_HEIGHT * 0.5 + TitleLogo.GAP + TitleLogo.SUBTITLE_HEIGHT
	var keep_out := Rect2(title.safe_rect.position, Vector2(120.0, 80.0))
	for i: int in TitleScreen.MODES.size():
		var r := title.button_rect(i)
		expect_gt(r.position.y, logo_bottom, "button %d below the logo" % i)
		expect_false(r.intersects(keep_out), "button %d clear of the top-left 120×80" % i)
		expect_true(r.size.y >= 88.0, "button %d at least 88 px tall" % i)
	expect_false(title.button_rect(0).intersects(title.button_rect(1)), "DEPLOY clear of DAILY")


func test_logo_build_in() -> void:
	expect_eq(TitleLogo.letter_progress(0, 0.0), 0.0, "first letter starts hidden")
	expect_eq(TitleLogo.letter_progress(0, TitleLogo.LETTER_IN), 1.0, "first letter lands")
	expect_eq(TitleLogo.letter_progress(TitleLogo.TITLE.length() - 1, TitleLogo.LETTER_IN), 0.0, "last letter still waiting")
	expect_eq(TitleLogo.subtitle_progress(TitleLogo.build_seconds()), 1.0, "subtitle in by the end of the build")
	expect_eq(TitleLogo.glint(0.5, 0.0), 0.0, "no glint during the build-in")
	var peak := 0.0
	for k: int in 40:
		peak = maxf(peak, TitleLogo.glint(0.5, TitleLogo.build_seconds() + TitleLogo.GLINT_CROSS * float(k) / 40.0))
	expect_gt(peak, 0.9, "the glint crosses the middle")

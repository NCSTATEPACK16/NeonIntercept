class_name Main
extends Node2D
## Root of the game. Wires RunController, the render layers, the camera and the HUD; owns input
## routing and layout. Contracts kept from the S1.1 skeleton:
##   1. WebHooks.mark_ready() / set_state() / set_shots() (the web smoke test depends on them)
##   2. shots_fired() (used by tests)
##   3. touch-first input routing (CLAUDE.md, DECISIONS D006)

## Browsers (notably iPad Safari) may synthesise a real-looking mouse click after a tap.
const TOUCH_MOUSE_GUARD_MS := 600
const DEFAULT_SEED := 1983
const QA_SEED := 77
const QA_ENGAGE_Y := 300.0
## Chaos frame: wave 12; the bot holds fire while the salvos stack up, then engages until the freeze.
const QA_CHAOS_WAVE := 12
const QA_CHAOS_HOLD_SECONDS := 4.4
const QA_CHAOS_SECONDS := 5.0
## Live-play captures (wave3_mid, afterglow_*): the bot plays this many ticks at sim speed, then
## live for QA_LIVE_FRAMES real frames so the afterglow buffer fills.
const QA_LIVE_WARM_TICKS := 420
const QA_LIVE_FRAMES := 45
const QA_AFTERGLOW_WAVE := 6
## hud_closeup: the HUD layer scaled up around the top centre.
const QA_HUD_ZOOM := 1.6
## S4.2 shader frames: camera zoom on one blast / one Plasma cloud; staggered shockwaves.
const QA_BLAST_ZOOM := 2.4
const QA_BLAST_AT := Vector2(720.0, 430.0)
const QA_PLASMA_ZOOM := 1.9
const QA_PLASMA_AT := Vector2(700.0, 520.0)
const QA_WAVE_STAGGER := 0.06
const QA_CRT_WAVE := 5
## S4.3: the finale caught mid-zoom; a city just hit (collapse + embers + shake).
const QA_FINALE_AT := Vector2(820.0, 300.0)
const QA_FINALE_INTO := 0.55
const QA_CITY_HIT := 3
const QA_CITY_HIT_INTO := 0.3
## V2.4 cinematic captures: the plain wave, and seconds into the intro / the wave clear.
const QA_CARD_WAVE := 4
const QA_CARD_INTO := 1.3
const QA_SECURED_INTO := 0.3
## V2.3 launch_closeup: aim points, ticks after the second volley, camera.
const QA_LAUNCH_FIRST := Vector2(420.0, 640.0)
const QA_LAUNCH_SECOND := Vector2(700.0, 520.0)
const QA_LAUNCH_THIRD := Vector2(560.0, 470.0)
const QA_LAUNCH_TICKS := 3
const QA_LAUNCH_AT := Vector2(480.0, 760.0)
const QA_LAUNCH_ZOOM := 1.6
## V2.2 kill_closeup: where, how long after the kills, and the zoom.
const QA_KILL_AT := Vector2(700.0, 420.0)
const QA_KILL_SHATTER := 0.16
const QA_KILL_ZOOM := 2.2
## v3 title_records: the seeded returning-player save.
const QA_RECORD_SCORE := 48210
const QA_RECORD_WAVE := 11
const QA_RECORD_RUNS := 23
const QA_RECORD_STREAK := 4
## v3.4 title_replay: how long the recorded run lasts, and how far into its replay the frame is.
const QA_REPLAY_RECORD_TICKS := 1500
const QA_REPLAY_SHOW_TICKS := 1300
## v3 title_board: [initials, score, wave, mode] rows for the seeded top 10.
const QA_BOARD: Array[Array] = [["ACE", 48210, 11, "run"], ["NEO", 39950, 10, "daily"], ["KAT", 31020, 9, "run"],
	["ZED", 27480, 8, "endless"], ["RAY", 22115, 8, "run"], ["MAX", 18300, 7, "daily"], ["JOY", 15240, 6, "run"],
	["SAM", 11920, 5, "run"], ["LEE", 9310, 4, "daily"], ["BO7", 6025, 3, "run"]]
## v3 initials: what the player has typed so far (slot 3 active).
const QA_INITIALS := "NE"
## v3 close_call: two ICBMs caught just above the left cities.
const QA_CLOSE_AT := Vector2(420.0, 885.0)
const QA_CLOSE_AFTER := 0.25
const QA_CLOSE_ZOOM := 1.7
## V2.1 title frame: ticks of attract battle before the freeze.
const QA_TITLE_WARM_TICKS := 600

@onready var run: RunController = %RunController
@onready var camera: Camera2D = %Camera
@onready var hud: Hud = %Hud
@onready var reticle: ReticleLayer = %Reticle
@onready var fx: FxLayer = %Fx
@onready var draft_screen: DraftScreen = %DraftScreen
@onready var tally_panel: TallyPanel = %TallyPanel
@onready var strip: UpgradeStrip = %UpgradeStrip
@onready var mode_panel: ModePanel = %ModePanel
@onready var title_logo: TitleLogo = %TitleLogo
@onready var title_screen: TitleScreen = %TitleScreen
@onready var cinema: CinemaOverlay = %Cinema
@onready var afterglow: Afterglow = %Afterglow
@onready var fx_echo: FxLayer = %FxEcho
@onready var plasma: PlasmaLayer = %Plasma
@onready var shockwave: ShockwavePost = %Shockwave
@onready var crt: CrtPost = %Crt
@onready var feel: GameFeel = %GameFeel
@onready var sparks: SparkPool = %Sparks
@onready var debris: DebrisLayer = %Debris
@onready var entities: EntityLayer = %Entities
@onready var structures: StructuresLayer = %Structures
@onready var sfx: SfxDirector = %SfxDirector
@onready var music: MusicDirector = %MusicDirector

var layers: Array[ViewLayer] = []
var autotest: bool = false
var _last_touch_msec: int = -100_000
var _logical_size: Vector2 = Vector2.ZERO
## Visual QA: a bot that keeps playing live while the capture settles (null in normal play).
var _qa_bot: AutoPilot = null
## V2.1: the bot that plays the title's attract battle (rebuilt with each attract run).
var _attract_bot: AutoPilot = null
var _attract_sim: BattleSim = null


func _ready() -> void:
	InputBootstrap.register()
	autotest = WebHooks.is_autotest()
	for node: Node in [%Backdrop, %Terrain, %Structures, %Entities, %Plasma, %FxEcho, %Fx, %Debris, %Sparks,
			%Reticle]:
		var layer := node as ViewLayer
		layer.bind(run)
		layers.append(layer)
	hud.bind(run)
	draft_screen.bind(run)
	draft_screen.strip = strip
	tally_panel.bind(run)
	strip.bind(run)
	mode_panel.bind(run)
	title_screen.bind(run, title_logo)
	cinema.bind(run)
	fx_echo.mirror(fx)
	apply_settings(SaveStore.game.settings())
	SaveStore.setting_changed.connect(_on_setting_changed)
	run.run_finished.connect(_on_run_finished)
	run.sim_events.connect(fx.on_events)
	shockwave.bind(run)
	run.sim_events.connect(shockwave.on_events)
	run.sim_events.connect(sparks.on_events)
	run.sim_events.connect(debris.on_events)
	feel.bind(run, camera)
	run.sim_events.connect(feel.on_events)
	sfx.bind(run)
	run.sim_events.connect(sfx.on_events)
	music.bind(run)
	run.sim_events.connect(music.on_events)
	get_viewport().size_changed.connect(refresh_layout)
	refresh_layout()
	show_title()
	print("NEON_BOOT ok autotest=%d" % int(autotest))
	WebHooks.mark_ready()


func _pick_seed() -> int:
	if autotest or DisplayServer.get_name() == "headless":
		return DEFAULT_SEED
	return int(Time.get_unix_time_from_system()) & 0x7FFFFFFF


## V2.1: the title screen over a live attract battle (WebHooks "TITLE").
func show_title() -> void:
	run.attract_replay = ReplayLog.decode(SaveStore.game.replay())
	run.start_attract(_pick_seed(), Catalog.ATTRACT_WAVES[0])
	afterglow.clear()
	shockwave.clear()
	debris.clear()
	feel.reset()
	title_screen.replay()
	if autotest:
		# The web smoke taps DEPLOY as soon as the page is ready: no build-in, no fade.
		title_screen.snap()
		title_screen.skip_intro()


## Starts a run in `mode` (DESIGN §7). Endless is refused until the first victory. The Daily Strike
## is seeded by today's UTC date. Returns false when refused.
func start_mode(mode: RunModes.Mode) -> bool:
	if mode == RunModes.Mode.ENDLESS and not SaveStore.game.endless_unlocked():
		return false
	var seed_value := _pick_seed()
	if mode == RunModes.Mode.DAILY:
		seed_value = RunModes.daily_seed(SaveStore.utc_date())
	run.start_run(seed_value, [] as Array[SimSpawn], 1, mode)
	mode_panel.entry = null
	afterglow.clear()
	shockwave.clear()
	debris.clear()
	feel.reset()
	return true


## Records every finished run (DESIGN §15); the mode panel shows what changed.
func _on_run_finished(victory: bool) -> void:
	var s := run.sim
	mode_panel.last_result = SaveStore.record_run(s.score, s.wave, victory, s.run_seed, s.stats.best_combo,
		RunModes.save_name(run.mode))
	# v3 (D044): a top-10 run is already on the board under the last initials; the editor renames
	# it. Under ?autotest=1 there is no editor (the entry keeps the default initials).
	var rank := int(mode_panel.last_result["rank"])
	# v3.4 (D046): a new best run keeps its replay for the title's attract.
	if rank == 0 and run.recorder != null and not run.recorder.full():
		SaveStore.game.set_replay(run.recorder.encode())
		SaveStore.save()
		run.attract_replay = run.recorder
	mode_panel.entry = InitialsEntry.new(rank, SaveStore.game.initials()) \
		if rank >= 0 and not autotest else null


## Saves the editor's initials onto its board entry.
func _save_initials() -> void:
	var entry := mode_panel.entry
	if entry != null and SaveStore.game.set_initials(entry.rank, entry.text()):
		SaveStore.save()


## Initials keys while the editor is up (D044): arrows focus and edit it; once focused, letters
## and digits type, Backspace steps back and Enter or Esc release the keyboard. True if used.
func _initials_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return false
	var entry := mode_panel.entry
	if event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
		entry.focused = true
		entry.cycle(entry.cursor, 1 if event.is_action_pressed(&"ui_up", true) else -1)
		_save_initials()
		return true
	if event.is_action_pressed(&"ui_left"):
		entry.move(-1)
		return true
	if event.is_action_pressed(&"ui_right"):
		entry.move(1)
		return true
	if not entry.focused:
		return false
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER or key.keycode == KEY_ESCAPE:
		entry.focused = false
		sfx.play(&"ui_tap")
	elif key.keycode == KEY_BACKSPACE:
		entry.back()
	elif key.unicode > 0 and entry.type_char(String.chr(key.unicode)):
		_save_initials()
	return true


## Applies the visual settings (DESIGN §13/§14): colour-safe palette, afterglow, CRT, reduce flashes.
func apply_settings(settings: Dictionary) -> void:
	Palette.color_safe = bool(settings.get("color_safe", false))
	FxSettings.reduce_flashes = bool(settings.get("reduce_flashes", false))
	feel.shake_setting = clampf(float(settings.get("shake", 1.0)), 0.0, 1.0)
	feel.reduce_motion = bool(settings.get("reduce_motion", false))
	set_afterglow(bool(settings.get("afterglow", true)))
	crt.set_enabled(bool(settings.get("crt", true)))
	AudioBuses.set_volumes(float(settings.get("master", 1.0)), float(settings.get("music", 0.8)),
			float(settings.get("sfx", 1.0)))
	hud.show_fps = bool(settings.get("show_fps", false))


## Changes one setting: saved at once (SaveStore) and applied live through setting_changed.
## The settings screen (S5) calls this; so do tests.
func set_setting(key: String, value: Variant) -> void:
	SaveStore.set_setting(key, value)


func _on_setting_changed(_key: String, _value: Variant) -> void:
	apply_settings(SaveStore.game.settings())


func set_afterglow(on: bool) -> void:
	afterglow.set_enabled(on)
	fx_echo.visible = on


func shots_fired() -> int:
	return run.shots_fired()


func _process(_delta: float) -> void:
	if get_viewport_rect().size != _logical_size:
		refresh_layout()
	# Game feel: VFX slow to 20 % during a hit-stop; the finale pulses the chroma.
	var vfx := feel.vfx_scale()
	fx.feel_scale = vfx
	shockwave.feel_scale = vfx
	entities.feel_scale = vfx
	structures.feel_scale = vfx
	sparks.speed_scale = vfx
	debris.feel_scale = vfx
	crt.pulse = feel.chroma_pulse
	shockwave.chroma_boost = feel.chroma_pulse * ShockwavePost.CHROMA
	if _qa_bot != null and run.state == RunController.State.PLAYING:
		for c: FireCommand in _qa_bot.think(run.sim):
			run.sim.queue_command(c)
	_drive_attract()


## Feeds the attract battle's bot; a new attract run gets a new bot.
func _drive_attract() -> void:
	if run.replay_rejected:
		# v3.4: the saved replay no longer matches the rules; forget it.
		run.replay_rejected = false
		SaveStore.game.set_replay([])
		SaveStore.save()
	if not run.attract or run.state != RunController.State.TITLE or run.replay != null:
		_attract_bot = null
		_attract_sim = null
		return
	if run.sim != _attract_sim:
		_attract_sim = run.sim
		_attract_bot = AutoPilot.new(run.sim.run_seed, Catalog.bot_skill(Catalog.ATTRACT_SKILL))
	for c: FireCommand in _attract_bot.think(run.sim):
		run.sim.queue_command(c)


func refresh_layout() -> void:
	apply_layout(get_viewport_rect().size, SafeArea.logical_safe_rect(get_viewport()))


## Fits and centres the playfield for a logical canvas size and anchors the HUD to `safe`.
func apply_layout(logical: Vector2, safe: Rect2) -> void:
	_logical_size = logical
	var view := PlayfieldLayout.world_view_rect(logical)
	camera.position = view.get_center()
	for layer: ViewLayer in layers:
		layer.set_view_rect(view)
	hud.apply_layout(safe)
	draft_screen.apply_layout(safe)
	tally_panel.apply_layout(safe)
	strip.position = Vector2(safe.get_center().x, safe.position.y + Hud.STRIP_TOP)
	mode_panel.apply_layout(safe)
	title_screen.apply_layout(safe)
	cinema.apply_layout(safe)
	title_logo.apply_layout(safe)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		run.set_paused(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and not autotest:
		run.set_paused(true)


func _unhandled_input(event: InputEvent) -> void:
	# Every touch index fires. Real mouse clicks fire. Mouse events emulated from touch
	# (device == DEVICE_ID_EMULATION) and browser-synthesised clicks right after a touch are
	# ignored, so one finger never fires twice.
	var touch := event as InputEventScreenTouch
	if touch != null:
		_last_touch_msec = Time.get_ticks_msec()
		reticle.show_mouse = false
		if touch.pressed:
			_tap(touch.position)
		return
	var click := event as InputEventMouseButton
	if click != null:
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
				and click.device != InputEvent.DEVICE_ID_EMULATION \
				and Time.get_ticks_msec() - _last_touch_msec > TOUCH_MOUSE_GUARD_MS:
			reticle.show_mouse = true
			_tap(click.position)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if motion.device != InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec() - _last_touch_msec > TOUCH_MOUSE_GUARD_MS:
			reticle.show_mouse = true
		return
	if run.state == RunController.State.DRAFT:
		_draft_key(event)
		return
	if run.state == RunController.State.TITLE:
		if event.is_action_pressed(&"ui_accept") and title_screen.interactive():
			_deploy(RunModes.Mode.RUN)
		return
	if run.is_run_over() and mode_panel.editing() and _initials_key(event):
		return
	if event.is_action_pressed(&"arm_flak"):
		run.arm(0)
	elif event.is_action_pressed(&"arm_plasma"):
		run.arm(1)
	elif event.is_action_pressed(&"arm_rail"):
		run.arm(2)
	elif event.is_action_pressed(&"arm_auto"):
		run.set_auto()
	elif event.is_action_pressed(&"pause"):
		run.set_paused(not run.paused)
	elif event.is_action_pressed(&"restart") and run.is_run_over():
		run.restart()


## Draft keys (DESIGN §2): 1/2/3 take a card, R rerolls; pause still works.
func _draft_key(event: InputEvent) -> void:
	if event.is_action_pressed(&"arm_flak"):
		run.pick(0)
	elif event.is_action_pressed(&"arm_plasma"):
		run.pick(1)
	elif event.is_action_pressed(&"arm_rail"):
		run.pick(2)
	elif event.is_action_pressed(&"restart"):
		_reroll()
	elif event.is_action_pressed(&"pause"):
		run.set_paused(not run.paused)


func _reroll() -> void:
	if run.reroll():
		sfx.play(&"reroll")


## A title or run-over button: starts `mode` with a click and a flash (refused ENDLESS: a dry click).
func _deploy(mode: RunModes.Mode) -> void:
	if start_mode(mode):
		sfx.play(&"ui_tap")
	else:
		sfx.play(&"dry_click")


func _tap(screen_position: Vector2) -> void:
	if run.state == RunController.State.TITLE:
		# A tap on a button works at once, even mid build-in; anywhere else skips the build-in.
		var choice := title_screen.hit(screen_position)
		title_screen.skip_intro()
		if choice >= 0:
			_deploy(choice as RunModes.Mode)
		return
	if run.state == RunController.State.DRAFT and not run.paused:
		# The HUD canvas layer has no transform: screen (viewport) coordinates are its coordinates.
		var target := draft_screen.hit(screen_position)
		if target == DraftScreen.HIT_REROLL:
			_reroll()
		elif target >= 0:
			run.pick(target)
		return
	if run.is_run_over():
		if mode_panel.tap_initials(screen_position):
			sfx.play(&"ui_tap")
			_save_initials()
			return
		var picked := mode_panel.hit(screen_position)
		if picked >= 0:
			sfx.play(&"ui_tap")
			start_mode(picked as RunModes.Mode)
			return
	var world := get_canvas_transform().affine_inverse() * screen_position
	reticle.mark_tap(world)
	run.handle_tap(world)


# ---------------------------------------------------------------- visual QA (tests/qa/capture.gd)

func qa_scenarios() -> PackedStringArray:
	return PackedStringArray(["midwave", "bestiary", "scoring", "chaos", "arsenal", "defense", "tally", "draft", "modes",
		"title_logo", "hud_closeup", "wave3_mid", "afterglow_on", "afterglow_off", "blast_closeup", "plasma_cloud",
		"shockwave_multi", "crt_on", "crt_off", "finale_slowmo", "city_hit", "title", "kill_closeup", "launch_closeup", "wave_card", "boss_card", "wave_secured",
		"close_call", "initials", "title_records", "title_board", "title_replay"])


## Deterministic mid-action frame: a running wave, live interceptors from all three batteries,
## a Plasma cloud, a destroyed city and the Rail silo armed.
func qa_prepare(scenario: String) -> void:
	fx.age_scale = 1.0
	_qa_reset_views()
	if scenario == "title_logo":
		_qa_title_logo()
		return
	if scenario == "title":
		_qa_title()
		return
	if scenario == "title_replay":
		_qa_title_replay()
		return
	if scenario == "title_records" or scenario == "title_board":
		_qa_seed_records()
		_qa_title()
		if scenario == "title_board":
			title_screen.time = TitleScreen.BOARD_FIRST + TitleScreen.BOARD_HOLD * 0.5
			title_screen.snap()
		return
	if scenario == "kill_closeup":
		_qa_kill_closeup()
		return
	if scenario == "launch_closeup":
		_qa_launch_closeup()
		return
	if scenario == "close_call":
		_qa_close_call()
		return
	if scenario == "wave_card" or scenario == "boss_card":
		_qa_wave_card(QA_CARD_WAVE if scenario == "wave_card" else Catalog.LANCER_SLOT)
		return
	if scenario == "wave_secured":
		_qa_wave_secured()
		return
	if scenario == "hud_closeup":
		_qa_hud_closeup()
		return
	if scenario == "wave3_mid":
		await _qa_live(3, &"veteran")
		return
	if scenario == "afterglow_on" or scenario == "afterglow_off":
		set_afterglow(scenario == "afterglow_on")
		await _qa_live(QA_AFTERGLOW_WAVE, &"ace")
		return
	if scenario == "blast_closeup":
		_qa_blast_closeup()
		return
	if scenario == "plasma_cloud":
		_qa_plasma_cloud()
		return
	if scenario == "shockwave_multi":
		_qa_shockwave_multi()
		return
	if scenario == "finale_slowmo":
		_qa_finale()
		return
	if scenario == "city_hit":
		_qa_city_hit()
		return
	if scenario == "crt_on" or scenario == "crt_off":
		crt.set_enabled(scenario == "crt_on")
		await _qa_live(QA_CRT_WAVE, &"veteran")
		return
	if scenario == "bestiary":
		_qa_bestiary()
		return
	if scenario == "scoring":
		_qa_scoring()
		return
	if scenario == "chaos":
		_qa_chaos()
		return
	if scenario == "arsenal":
		_qa_arsenal()
		return
	if scenario == "defense":
		_qa_defense()
		return
	if scenario == "modes":
		_qa_modes()
		return
	if scenario == "initials":
		_qa_modes()
		for ch: String in QA_INITIALS:
			mode_panel.entry.type_char(ch)
		mode_panel.entry.since_change = 0.06
		mode_panel.time = 0.0
		return
	if scenario == "tally" or scenario == "draft":
		_qa_tally_and_draft(scenario == "draft")
		return
	if scenario != "midwave":
		return
	run.auto_step = true
	run.start_run(QA_SEED)
	run.set_paused(false)
	fx.clear()
	var s := run.sim
	for t: int in 760:
		if t % 70 == 20 and not s.enemies.is_empty():
			var lowest := s.enemies[0]
			for e: SimEnemy in s.enemies:
				if e.pos.y > lowest.pos.y:
					lowest = e
			if lowest.pos.y > QA_ENGAGE_Y:
				s.fire(lowest.pos + lowest.heading() * lowest.speed * 0.35, 0)
		if t == 700:
			s.fire(Vector2(560.0, 470.0), 1)
		if t == 728:
			s.fire(Vector2(1010.0, 330.0), 2)
		if t == 742:
			s.fire(Vector2(260.0, 380.0), 0)
		run.advance_ticks(1)
	s.cities[4].alive = false
	run.arm(2)


## Every threat on screen at once, frozen mid-flight with trails, for silhouette/colour review.
func _qa_bestiary() -> void:
	var hold: Array[SimSpawn] = [SimSpawn.new(1_000_000, Catalog.icbm(), 720.0, SimEnemy.TargetKind.CITY, 0)]
	run.start_run(QA_SEED, hold)
	run.set_paused(false)
	fx.clear()
	var s := run.sim
	s.wave = 6
	run.wave_number = 6
	_qa_place(s, Catalog.icbm(), Vector2(150.0, 600.0), SimEnemy.TargetKind.CITY, 1, 0.0)
	_qa_place(s, Catalog.mirv(), Vector2(480.0, 400.0), SimEnemy.TargetKind.CITY, 3, 486.0)
	for city: int in [0, 1, 2]:
		_qa_place(s, Catalog.mirv_child(), Vector2(330.0, 640.0), SimEnemy.TargetKind.CITY, city, 0.0, 110.0)
	_qa_place(s, Catalog.bunker(), Vector2(1020.0, 520.0), SimEnemy.TargetKind.BATTERY, 2, 0.0)
	var cracked := _qa_place(s, Catalog.bunker(), Vector2(1290.0, 700.0), SimEnemy.TargetKind.CITY, 5, 1.0)
	cracked.hp = 1
	var glider := _qa_place(s, Catalog.stealth(), Vector2(900.0, 300.0), SimEnemy.TargetKind.CITY, 4, 300.0) as SimGlider
	glider.u = 0.3
	glider.pos = glider.point_at(glider.u)
	var ghost := _qa_place(s, Catalog.stealth(), Vector2(1100.0, 760.0), SimEnemy.TargetKind.CITY, 3, -260.0) as SimGlider
	ghost.age_ticks = SimGlider.cycle_ticks() - 3
	ghost.u = 0.7
	ghost.pos = ghost.point_at(ghost.u)
	var cruiser := s.spawn_enemy(Catalog.emp_drone(), Catalog.FIELD_SIZE.x + 20.0, SimEnemy.TargetKind.BATTERY, -1, 280.0) as SimDrone
	cruiser.cruise_x = 1260.0
	cruiser.pos = Vector2(1260.0, 280.0)
	cruiser.speed = 0.0
	var diver := s.spawn_enemy(Catalog.emp_drone(), -20.0, SimEnemy.TargetKind.BATTERY, -1, 220.0) as SimDrone
	diver.diving = true
	diver.target_index = 0
	diver.target_point = s.batteries[0].launch_point()
	diver.pos = Vector2(142.0, 760.0)
	diver.dive_speed = 0.0
	s.apply_emp(0)
	var carrier := s.spawn_enemy(Catalog.carrier(), 1100.0, SimEnemy.TargetKind.CITY, -1, 1.0) as SimCarrier
	carrier.pos = Vector2(1100.0, 110.0)
	carrier.entering = false
	carrier.speed = 0.0
	carrier.launch_ticks = 1_000_000
	carrier.parts[2].hp = 0
	carrier.parts[0].hp = 1
	var mother := s.spawn_enemy(Catalog.mothership(), 330.0, SimEnemy.TargetKind.CITY, -1, 1.0) as SimMothership
	mother.pos = Vector2(330.0, 150.0)
	mother.entering = false
	mother.speed = 0.0
	mother.cycle_tick = SimMothership.closed_ticks() + 30
	mother.bay_open = true
	var lancer := s.spawn_enemy(Catalog.lancer(), 700.0, SimEnemy.TargetKind.CITY, -1, 1.0) as SimLancer
	lancer.pos = Vector2(700.0, 420.0)
	lancer.holding = true
	lancer.target_city = 4
	lancer.charge_ticks = roundi(float(SimLancer.charge_total_ticks()) * 0.6)
	lancer.parts[SimLancer.FRONT].hp = 0
	lancer.parts[SimLancer.FLANK_LEFT].hp = 1
	fx.on_events(s.drain_events())
	var split := SimEvent.new(SimEvent.Type.MIRV_SPLIT, s.tick)
	split.pos = Vector2(330.0, 640.0)
	fx.on_events([split] as Array[SimEvent])
	run.advance_ticks(1)
	s.drain_events()
	run.auto_step = false


## Mid-wave 12: the director's real late-game mix. The veteran bot holds fire while the salvos
## stack up, then engages, so the freeze has a crowded sky with blasts in it: every threat must
## stay readable in a crowd.
func _qa_chaos() -> void:
	run.auto_step = false
	run.start_run(QA_SEED, [] as Array[SimSpawn], QA_CHAOS_WAVE)
	run.set_paused(false)
	fx.clear()
	var bot := AutoPilot.new(QA_SEED, Catalog.bot_skill(&"veteran"))
	var intro := roundi(Catalog.WAVE_INTRO_SECONDS / BattleSim.DT)
	var hold := intro + roundi(QA_CHAOS_HOLD_SECONDS / BattleSim.DT)
	for t: int in intro + roundi(QA_CHAOS_SECONDS / BattleSim.DT):
		if t >= hold:
			for c: FireCommand in bot.think(run.sim):
				run.sim.queue_command(c)
		run.advance_ticks(1)


## S3.2 weapon upgrades on screen: Wider Warheads ×2 (bigger rings), a Plasma Afterburn cloud,
## Cluster Flak bomblets on their ring, Cryo frost on enemies near the Flak blast, and a 3-warhead
## Overcharged Twin-Rail salvo in flight.
func _qa_arsenal() -> void:
	var hold: Array[SimSpawn] = [SimSpawn.new(1_000_000, Catalog.icbm(), 720.0, SimEnemy.TargetKind.CITY, 0)]
	run.auto_step = false
	run.start_run(QA_SEED, hold)
	fx.clear()
	var s := run.sim
	for id: StringName in [&"wide_warheads", &"wide_warheads", &"plasma_afterburn", &"cluster_flak",
			&"cryo_shells", &"rail_overcharge"]:
		s.apply_upgrade(Catalog.upgrade(id))
	s.start_wave(3, hold)
	run.wave_number = 3
	_qa_place(s, Catalog.icbm(), Vector2(530.0, 470.0), SimEnemy.TargetKind.CITY, 3, 0.0)
	_qa_place(s, Catalog.mirv(), Vector2(262.0, 560.0), SimEnemy.TargetKind.CITY, 0, 486.0)
	_qa_place(s, Catalog.icbm(), Vector2(1080.0, 250.0), SimEnemy.TargetKind.CITY, 5, 0.0)
	_qa_place(s, Catalog.bunker(), Vector2(1150.0, 420.0), SimEnemy.TargetKind.BATTERY, 2, 0.0)
	for t: int in 60:
		if t == 0:
			s.fire(Vector2(880.0, 640.0), 1)
		if t == 24:
			s.fire(Vector2(400.0, 500.0), 0)
		if t == 40:
			s.fire(Vector2(1000.0, 330.0), 2)
		run.advance_ticks(1)


## S3.3 defensive systems: double-charged shield domes, a city rising from Rebuild, two CIWS turrets
## (one tracer), a chain-lightning arc pair, Overwatch Radar predicted paths and a revealed glider.
## Pulses are frozen so the short-lived tracer and arcs survive the capture's settle frames.
func _qa_defense() -> void:
	var hold: Array[SimSpawn] = [SimSpawn.new(1_000_000, Catalog.icbm(), 720.0, SimEnemy.TargetKind.CITY, 0)]
	run.auto_step = false
	run.start_run(QA_SEED, hold)
	fx.clear()
	var s := run.sim
	for id: StringName in [&"city_shields", &"city_shields", &"ciws_turret", &"ciws_turret", &"chain_arcs",
			&"overwatch_radar", &"emp_hardening"]:
		s.apply_upgrade(Catalog.upgrade(id))
	s.cities[4].alive = false
	s.cities[1].alive = false
	s.start_wave(7, hold)
	run.wave_number = 7
	s.strike_city(5)
	for spawn: Array in [[220.0, 0, SimEnemy.TargetKind.CITY], [980.0, 3, SimEnemy.TargetKind.CITY],
			[1250.0, 1, SimEnemy.TargetKind.BATTERY], [480.0, 5, SimEnemy.TargetKind.CITY]]:
		var e := s.spawn_enemy(Catalog.icbm(), float(spawn[0]), spawn[2] as SimEnemy.TargetKind, int(spawn[1]))
		e.pos.y = 160.0
	var glider := s.spawn_enemy(Catalog.stealth(), 1300.0, SimEnemy.TargetKind.CITY, 2, -300.0) as SimGlider
	s.apply_upgrade(Catalog.upgrade(&"rebuild_city"))
	for _i: int in 36:
		run.advance_ticks(1)
	glider.age_ticks = roundi(Catalog.STEALTH_VISIBLE_SECONDS / BattleSim.DT) + 10
	_qa_place(s, Catalog.icbm(), Vector2(560.0, 420.0), SimEnemy.TargetKind.CITY, 2, 0.0)
	_qa_place(s, Catalog.icbm(), Vector2(660.0, 440.0), SimEnemy.TargetKind.CITY, 3, 0.0)
	_qa_place(s, Catalog.bunker(), Vector2(520.0, 520.0), SimEnemy.TargetKind.CITY, 0, 0.0)
	_qa_place(s, Catalog.icbm(), Vector2(700.0, 880.0), SimEnemy.TargetKind.CITY, 3, 0.0, 200.0)
	s.add_explosion(Vector2(560.0, 420.0), 12.0, 0.05, 0.3, 0.3, 1, 0, 0, 1.0)
	for _i: int in 3:
		run.advance_ticks(1)
	fx.age_scale = 0.0


## The S3.4 screens: the wave tally fully counted up (PERFECT), or the draft with a card that
## would stack (II), an Uncommon and the red-framed trade-off, over a quiet battlefield.
func _qa_tally_and_draft(draft: bool) -> void:
	var hold: Array[SimSpawn] = [SimSpawn.new(1_000_000, Catalog.icbm(), 720.0, SimEnemy.TargetKind.CITY, 0)]
	run.auto_step = false
	run.start_run(QA_SEED, hold)
	fx.clear()
	var s := run.sim
	for id: StringName in [&"wide_warheads", &"city_shields", &"chain_arcs"]:
		s.apply_upgrade(Catalog.upgrade(id))
	s.start_wave(4, hold)
	run.wave_number = 4
	run.advance_ticks(2)
	s.tally_wave()
	run.state = RunController.State.WAVE_CLEAR
	run.state_ticks = 0
	tally_panel.elapsed = 5.0
	if not draft:
		run.state = RunController.State.TALLY
		return
	run.state = RunController.State.TALLY
	run.state_ticks = roundi(Catalog.TALLY_SECONDS / BattleSim.DT)
	run.advance_ticks(1)
	var offer: Array[UpgradeDef] = [Catalog.upgrade(&"wide_warheads"), Catalog.upgrade(&"plasma_afterburn"),
		Catalog.upgrade(&"overclock")]
	s.draft.current = offer
	run.draft_changed.emit(offer)


## S3.5 run-over screen: GAME OVER with the mode buttons (DEPLOY, DAILY STRIKE official, ENDLESS
## locked), the records line and a NEW RECORD flare.
func _qa_modes() -> void:
	SaveStore.game = SaveGame.new()
	run.auto_step = false
	run.start_run(QA_SEED, [] as Array[SimSpawn], 6)
	fx.clear()
	run.sim.score = 48210
	for c: int in Catalog.CITY_XS.size():
		run.sim.strike_city(c)
	run.advance_ticks(1 + roundi(Catalog.RETRY_DELAY_SECONDS / BattleSim.DT))
	fx.clear()


## Undo what the S4 scenarios change (HUD zoom, logo, live bot, afterglow toggle).
func _qa_reset_views() -> void:
	_qa_bot = null
	title_screen.instant = true
	title_screen.age_scale = 1.0
	title_logo.age_scale = 1.0
	title_logo.visible = false
	hud.visible = true
	var hud_layer := hud.get_parent() as CanvasLayer
	hud_layer.transform = Transform2D.IDENTITY
	apply_settings(SaveStore.game.settings())
	afterglow.clear()
	fx.clear()
	shockwave.clear()
	shockwave.age_scale = 1.0
	sparks.clear()
	sparks.age_scale = 1.0
	debris.clear()
	debris.age_scale = 1.0
	entities.age_scale = 1.0
	entities.clear_ghosts()
	structures.age_scale = 1.0
	feel.reset()
	feel.age_scale = 1.0
	feel.base_zoom = 1.0
	feel.step(0.0)
	feel.apply_camera()
	refresh_layout()


## An empty wave-3 sky held still (no threats arrive), for the staged shader frames.
func _qa_still_sky() -> BattleSim:
	var hold: Array[SimSpawn] = [SimSpawn.new(1_000_000, Catalog.icbm(), 720.0, SimEnemy.TargetKind.CITY, 0)]
	run.auto_step = false
	run.start_run(QA_SEED, hold)
	run.advance_ticks(roundi(Catalog.WAVE_INTRO_SECONDS / BattleSim.DT) + 1)
	fx.clear()
	shockwave.clear()
	return run.sim


## A battery's own blast at `at` (as if its interceptor had just arrived).
func _qa_blast(s: BattleSim, battery: int, at: Vector2) -> SimExplosion:
	var d := s.batteries[battery].def
	return s.add_explosion(at, d.blast_radius, d.grow, d.hold, d.fade, d.damage, 0, battery, d.kill_score_mult)


## One Flak blast at full size, its shockwave ring a third of the way out, camera at ×2.4.
func _qa_blast_closeup() -> void:
	var s := _qa_still_sky()
	_qa_place(s, Catalog.icbm(), QA_BLAST_AT + Vector2(-150.0, -90.0), SimEnemy.TargetKind.CITY, 2, 0.0)
	_qa_place(s, Catalog.mirv(), QA_BLAST_AT + Vector2(140.0, 70.0), SimEnemy.TargetKind.CITY, 3, 900.0)
	var x := _qa_blast(s, 0, QA_BLAST_AT)
	run.advance_ticks(roundi(x.grow / BattleSim.DT))
	shockwave.advance(ShockwavePost.LIFE * 0.3)
	_qa_freeze_post()
	feel.base_zoom = QA_BLAST_ZOOM
	feel.apply_camera()
	camera.position = QA_BLAST_AT


## A Plasma cloud mid-hold with three threats inside or at its edge, camera at ×1.9.
func _qa_plasma_cloud() -> void:
	var s := _qa_still_sky()
	_qa_place(s, Catalog.icbm(), QA_PLASMA_AT + Vector2(-260.0, -120.0), SimEnemy.TargetKind.CITY, 1, 0.0)
	_qa_place(s, Catalog.bunker(), QA_PLASMA_AT + Vector2(250.0, -60.0), SimEnemy.TargetKind.BATTERY, 2, 0.0)
	var x := _qa_blast(s, 1, QA_PLASMA_AT)
	run.advance_ticks(roundi((x.grow + x.hold * 0.4) / BattleSim.DT))
	shockwave.clear()
	_qa_freeze_post()
	feel.base_zoom = QA_PLASMA_ZOOM
	feel.apply_camera()
	camera.position = QA_PLASMA_AT


## V2.2: one Flak blast catches an ICBM, a cracked Bunker and a MIRV; 0.1 s later their outlines
## are flying apart as white-hot shards over shock and smoke rings. Camera ×2.2.
func _qa_kill_closeup() -> void:
	var s := _qa_still_sky()
	_qa_place(s, Catalog.icbm(), QA_KILL_AT + Vector2(-34.0, -14.0), SimEnemy.TargetKind.CITY, 2, 0.0)
	var bunker := _qa_place(s, Catalog.bunker(), QA_KILL_AT + Vector2(30.0, 22.0), SimEnemy.TargetKind.CITY, 3, 0.0)
	bunker.hp = 1
	_qa_place(s, Catalog.mirv(), QA_KILL_AT + Vector2(6.0, -40.0), SimEnemy.TargetKind.CITY, 4, 900.0)
	var x := _qa_blast(s, 0, QA_KILL_AT)
	run.advance_ticks(roundi(x.grow / BattleSim.DT))
	debris.advance(QA_KILL_SHATTER)
	fx.advance(QA_KILL_SHATTER)
	shockwave.advance(ShockwavePost.LIFE * 0.2)
	_qa_freeze_post()
	feel.base_zoom = QA_KILL_ZOOM
	feel.apply_camera()
	camera.position = QA_KILL_AT


## v3: a Flak blast catches two ICBMs low over the left cities: shards plus the CLOSE CALL banners.
func _qa_close_call() -> void:
	var s := _qa_still_sky()
	_qa_place(s, Catalog.icbm(), QA_CLOSE_AT + Vector2(-16.0, -6.0), SimEnemy.TargetKind.CITY, 1, 0.0)
	_qa_place(s, Catalog.icbm(), QA_CLOSE_AT + Vector2(18.0, 8.0), SimEnemy.TargetKind.CITY, 1, 0.0)
	var x := _qa_blast(s, 0, QA_CLOSE_AT)
	run.advance_ticks(roundi(x.grow / BattleSim.DT))
	debris.advance(QA_CLOSE_AFTER)
	fx.advance(QA_CLOSE_AFTER)
	shockwave.advance(ShockwavePost.LIFE * 0.2)
	_qa_freeze_post()
	feel.base_zoom = QA_CLOSE_ZOOM
	feel.apply_camera()
	camera.position = QA_CLOSE_AT + Vector2(0.0, -60.0)


## V2.3: a Flak shell has just popped (anamorphic flare across it) as two more leave their silos
## (muzzle stars, launch smoke) with lock-on brackets wide open on their aim points. Camera ×1.6.
func _qa_launch_closeup() -> void:
	var s := _qa_still_sky()
	s.fire(QA_LAUNCH_FIRST, 0)
	var guard := 0
	while s.explosions.is_empty() and guard < 600:
		run.advance_ticks(1)
		guard += 1
	s.fire(QA_LAUNCH_SECOND, 0)
	s.fire(QA_LAUNCH_THIRD, 1)
	run.advance_ticks(QA_LAUNCH_TICKS)
	shockwave.clear()
	_qa_freeze_post()
	feel.base_zoom = QA_LAUNCH_ZOOM
	feel.apply_camera()
	camera.position = QA_LAUNCH_AT


## V2.4: a wave intro most of the way through: letterbox bars, the typed title and its briefing
## (or the boss WARNING card on hazard bars).
func _qa_wave_card(wave: int) -> void:
	run.auto_step = false
	run.start_run(QA_SEED, [] as Array[SimSpawn], wave)
	run.advance_ticks(roundi(QA_CARD_INTO / BattleSim.DT))
	fx.clear()


## V2.4: a wave just cleared: bars back, the sweep crossing the banner, SECTOR SECURED.
func _qa_wave_secured() -> void:
	run.auto_step = false
	run.start_run(QA_SEED, [SimSpawn.new(0, Catalog.icbm(), 700.0, SimEnemy.TargetKind.CITY, 2)])
	run.advance_ticks(1)
	run.sim.enemies.clear()
	var guard := 0
	while run.state != RunController.State.WAVE_CLEAR and guard < 600:
		run.advance_ticks(1)
		guard += 1
	run.advance_ticks(roundi(QA_SECURED_INTO / BattleSim.DT))
	fx.clear()


## Seven rings at once at staggered ages: Flak, Rail and Plasma blasts, an enemy ground impact
## and a lost city.
func _qa_shockwave_multi() -> void:
	var s := _qa_still_sky()
	var shots: Array[Array] = [[0, Vector2(330.0, 380.0)], [2, Vector2(1100.0, 300.0)], [1, Vector2(720.0, 560.0)],
		[0, Vector2(480.0, 640.0)], [2, Vector2(980.0, 620.0)], [0, Vector2(860.0, 260.0)]]
	for shot: Array in shots:
		_qa_blast(s, int(shot[0]), shot[1] as Vector2)
		run.advance_ticks(1)
		shockwave.advance(QA_WAVE_STAGGER)
	s.strike_city(4)
	run.advance_ticks(2)
	shockwave.advance(QA_WAVE_STAGGER * 2.0)
	_qa_freeze_post()


## The Carrier's core breaks: blasts around it, the FINALE event fires and the feel is caught
## QA_FINALE_INTO seconds in (slow-mo, zoom on its way to 1.35, chroma pulse near its peak).
func _qa_finale() -> void:
	var s := _qa_still_sky()
	var carrier := s.spawn_enemy(Catalog.carrier(), QA_FINALE_AT.x, SimEnemy.TargetKind.CITY, -1, 1.0) as SimCarrier
	carrier.pos = QA_FINALE_AT
	carrier.entering = false
	carrier.speed = 0.0
	carrier.launch_ticks = 1_000_000
	for p: BossPart in carrier.parts:
		p.hp = 0
	_qa_blast(s, 1, QA_FINALE_AT + Vector2(-40.0, 10.0))
	_qa_blast(s, 0, QA_FINALE_AT + Vector2(90.0, -30.0))
	_qa_blast(s, 2, QA_FINALE_AT + Vector2(-120.0, -20.0))
	s.emit_event(SimEvent.Type.FINALE, QA_FINALE_AT)
	run.advance_ticks(8)
	feel.step(QA_FINALE_INTO)
	shockwave.advance(QA_FINALE_INTO * Catalog.FINALE_TIME_SCALE * 2.0)
	_qa_freeze_post()
	feel.apply_camera()


## An ICBM has just flattened a city: collapse mid-fall, embers, red impact, alarm (2 cities left).
func _qa_city_hit() -> void:
	var s := _qa_still_sky()
	for c: int in [0, 1, 4]:
		s.cities[c].alive = false
	var city := s.cities[QA_CITY_HIT]
	var e := _qa_place(s, Catalog.icbm(), Vector2(city.x - 30.0, Catalog.CITY_BASE_Y - 40.0), SimEnemy.TargetKind.CITY,
		QA_CITY_HIT, 0.0, 600.0)
	e.speed = Catalog.icbm().speed * 3.0
	structures.track_cities(s)
	var guard := 0
	while city.alive and guard < 240:
		run.advance_ticks(1)
		guard += 1
	structures.track_cities(s)
	structures.fx_clock += QA_CITY_HIT_INTO
	feel.step(QA_CITY_HIT_INTO)
	shockwave.advance(QA_CITY_HIT_INTO)
	_qa_freeze_post()
	feel.apply_camera()


## Holds pulses and shockwave rings still while the capture settles.
func _qa_freeze_post() -> void:
	fx.age_scale = 0.0
	shockwave.age_scale = 0.0
	sparks.age_scale = 0.0
	debris.age_scale = 0.0
	entities.age_scale = 0.0
	structures.age_scale = 0.0
	feel.age_scale = 0.0


## The logo over an empty night sky (the title screen itself is S5).
func _qa_title_logo() -> void:
	var hold: Array[SimSpawn] = [SimSpawn.new(1_000_000, Catalog.icbm(), 720.0, SimEnemy.TargetKind.CITY, 0)]
	run.auto_step = false
	run.start_run(QA_SEED, hold)
	run.advance_ticks(roundi(Catalog.WAVE_INTRO_SECONDS / BattleSim.DT) + 1)
	fx.clear()
	hud.visible = false
	title_logo.visible = true


## V2.1: the title over its attract battle, mid-fight, logo landed with the glint mid-sweep.
func _qa_title() -> void:
	run.auto_step = false
	run.start_attract(QA_SEED, Catalog.ATTRACT_WAVES[1])
	var bot := AutoPilot.new(QA_SEED, Catalog.bot_skill(Catalog.ATTRACT_SKILL))
	for _i: int in QA_TITLE_WARM_TICKS:
		for c: FireCommand in bot.think(run.sim):
			run.sim.queue_command(c)
		run.advance_ticks(1)
	title_screen.snap()
	title_screen.time = TitleScreen.MENU_DELAY + TitleScreen.MENU_IN + 1.0
	title_screen.age_scale = 0.0
	title_logo.time = TitleLogo.build_seconds() + TitleLogo.GLINT_CROSS * 0.45
	title_logo.age_scale = 0.0
	fx.age_scale = 0.0
	sparks.age_scale = 0.0
	debris.age_scale = 0.0


## v3.4: the title while the attract replays a best run: a recorded run (an AutoPilot playing
## through the player's tap path), played back in TITLE with the REPLAY tag and its live score.
func _qa_title_replay() -> void:
	run.auto_step = false
	run.start_run(QA_SEED)
	var bot := AutoPilot.new(QA_SEED, Catalog.bot_skill(Catalog.ATTRACT_SKILL))
	for _i: int in QA_REPLAY_RECORD_TICKS:
		if run.accepts_fire():
			for c: FireCommand in bot.think(run.sim):
				if c.target.y < Catalog.SILO_TAP_TOP_Y:
					run.handle_tap(c.target)
		run.advance_ticks(1)
	var log := run.recorder
	run.start_replay_attract(log)
	run.advance_ticks(QA_REPLAY_SHOW_TICKS)
	title_screen.snap()
	title_screen.time = TitleScreen.MENU_DELAY + TitleScreen.MENU_IN + 1.0
	title_screen.age_scale = 0.0
	title_logo.visible = true
	title_logo.time = TitleLogo.build_seconds() + TitleLogo.GLINT_CROSS * 0.45
	title_logo.age_scale = 0.0
	fx.age_scale = 0.0
	sparks.age_scale = 0.0
	debris.age_scale = 0.0


## v3: a returning player's save (records, a live 4-day Daily streak, today's Daily done) in the
## throwaway QA save, in memory only. Runs last, so earlier frames keep a first-run title.
func _qa_seed_records() -> void:
	var g := SaveStore.game
	var today := SaveStore.utc_date()
	var r := g.records()
	r["high_score"] = QA_RECORD_SCORE
	r["best_wave"] = QA_RECORD_WAVE
	r["runs"] = QA_RECORD_RUNS
	var d := g.daily()
	d["date"] = today
	d["official_score"] = QA_RECORD_SCORE
	d["streak"] = QA_RECORD_STREAK
	d["best_streak"] = QA_RECORD_STREAK
	d["last_official"] = today
	g.leaderboard().clear()
	for row: Array in QA_BOARD:
		g.set_initials(g.add_score(int(row[1]), int(row[2]), str(row[3]), today), str(row[0]))


## The HUD at 1.6× about its top-right corner: score, upgrade strip and wave counter, mid-wave 3.
func _qa_hud_closeup() -> void:
	run.auto_step = false
	run.start_run(QA_SEED, [] as Array[SimSpawn], 3)
	for id: StringName in [&"wide_warheads", &"ciws_turret", &"overclock"]:
		run.sim.apply_upgrade(Catalog.upgrade(id))
	run.advance_ticks(roundi(Catalog.WAVE_INTRO_SECONDS / BattleSim.DT) + 240)
	run.sim.score = 48210
	hud.shown_score = 48210.0
	fx.clear()
	var hud_layer := hud.get_parent() as CanvasLayer
	var pivot := Vector2(hud.safe_rect.end.x, hud.safe_rect.position.y)
	hud_layer.transform = Transform2D(0.0, Vector2(QA_HUD_ZOOM, QA_HUD_ZOOM), 0.0,
		pivot - pivot * QA_HUD_ZOOM)


## A bot plays `wave` (fast, then live for QA_LIVE_FRAMES frames) and keeps playing while the
## capture settles, so trails and the afterglow buffer are in their running state.
func _qa_live(wave: int, skill: StringName) -> void:
	run.auto_step = false
	run.start_run(QA_SEED, [] as Array[SimSpawn], wave)
	run.set_paused(false)
	fx.clear()
	var bot := AutoPilot.new(QA_SEED, Catalog.bot_skill(skill))
	for _t: int in QA_LIVE_WARM_TICKS:
		for c: FireCommand in bot.think(run.sim):
			run.sim.queue_command(c)
		run.advance_ticks(1)
	# The warm-up's blasts were never drawn: drop them rather than flash them all on frame one.
	fx.clear()
	afterglow.clear()
	_qa_bot = bot
	run.auto_step = true
	for _f: int in QA_LIVE_FRAMES:
		await get_tree().process_frame


func _qa_place(s: BattleSim, def: EnemyDef, at: Vector2, kind: SimEnemy.TargetKind, index: int, aux: float,
		trail: float = 320.0) -> SimEnemy:
	var e := s.spawn_enemy(def, at.x, kind, index, aux)
	var dir := (e.target_point - at).normalized()
	e.pos = at
	e.origin = at - dir * trail
	e.speed = 0.0
	var bunker := e as SimBunker
	if bunker != null:
		bunker.track = at
	return e


## Kill popups and a combo label from one Plasma cloud, with the wave-clear tally banner.
func _qa_scoring() -> void:
	var hold: Array[SimSpawn] = [SimSpawn.new(1_000_000, Catalog.icbm(), 720.0, SimEnemy.TargetKind.CITY, 0)]
	run.auto_step = false
	run.start_run(QA_SEED, hold)
	fx.clear()
	var s := run.sim
	s.wave = 4
	run.wave_number = 4
	for k: int in 4:
		_qa_place(s, Catalog.icbm(), Vector2(560.0 + 34.0 * float(k), 700.0 + 10.0 * float(k % 2)),
			SimEnemy.TargetKind.CITY, k, 0.0)
	_qa_place(s, Catalog.icbm(), Vector2(1050.0, 380.0), SimEnemy.TargetKind.CITY, 5, 0.0)
	s.add_explosion(Vector2(610.0, 705.0), 118.0, 0.30, 1.40, 0.40, 2, 0, 1, 1.0)
	s.fire(Vector2(1050.0, 380.0), 2)
	run.advance_ticks(48)
	s.tally_wave()
	run.state = RunController.State.WAVE_CLEAR
	run.state_ticks = 0

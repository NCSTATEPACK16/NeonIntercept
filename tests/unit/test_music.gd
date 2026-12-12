extends NeonTestCase
## S4.5: music director (DESIGN §12): equal seamless 4-bar loops, deterministic threat → intensity,
## hold-before-drop, layer crossfades, ducking that restores.

const DT := 1.0 / 60.0
const PLAYING := RunController.State.PLAYING


func test_loops_are_equal_exact_and_seamless() -> void:
	expect_eq(MusicRecipes.frames(), 189000, "4 bars at 112 BPM = 189 000 samples at 22 050 Hz")
	var bank := SynthBank.new()
	bank.queue_music()
	bank.bake_all()
	expect_true(bank.music_ready(), "all four layers baked")
	for layer: int in MusicRecipes.LAYERS:
		var wav := bank.get_stream(MusicRecipes.ID, layer)
		if not check(wav != null, "layer %d baked" % layer):
			continue
		var x := SynthJob.samples(wav)
		expect_eq(x.size(), MusicRecipes.frames(), "layer %d is exactly one loop long" % layer)
		expect_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "layer %d loops" % layer)
		expect_eq(wav.loop_begin, 0, "layer %d loop_begin" % layer)
		expect_eq(wav.loop_end, MusicRecipes.frames(), "layer %d loop_end is exact" % layer)
		var sum := 0.0
		var peak := 0.0
		for v: float in x:
			sum += v * v
			peak = maxf(peak, absf(v))
		expect_gt(sqrt(sum / float(x.size())), 0.03, "layer %d is audible" % layer)
		expect_lt(peak, 0.98, "layer %d does not clip" % layer)
		expect_lt(absf(x[x.size() - 1] - x[0]), 0.05, "layer %d wraps without a click" % layer)


func test_intensity_mapping_is_deterministic() -> void:
	var cases: Array = [
		# state, enemies, tti, cities, boss, expected
		[RunController.State.TITLE, 0, INF, 6, false, 0],
		[RunController.State.DRAFT, 20, 1.0, 1, false, 0],
		[RunController.State.WAVE_INTRO, 0, INF, 6, false, 1],
		[PLAYING, 2, 9.0, 6, false, 1],
		[PLAYING, Catalog.MUSIC_CROWD_ENEMIES, 9.0, 6, false, 2],
		[PLAYING, 2, Catalog.MUSIC_NEAR_TTI, 6, false, 2],
		[PLAYING, Catalog.MUSIC_CROWD_ENEMIES, 1.0, 6, false, 3],
		[PLAYING, 2, 9.0, Catalog.TENSION_CITIES, false, 2],
		[PLAYING, 0, INF, 6, true, 3],
		[RunController.State.GAME_OVER, 30, 0.5, 0, true, MusicDirector.SILENT],
		[RunController.State.VICTORY, 0, INF, 6, false, MusicDirector.SILENT],
	]
	for c: Variant in cases:
		var row: Array = c as Array
		for _repeat: int in 2:
			expect_eq(MusicDirector.target_level(row[0] as RunController.State, int(row[1]), float(row[2]),
					int(row[3]), bool(row[4])), int(row[5]), "intensity for %s" % [row])


func test_scripted_threat_runs_are_identical_and_hold_before_dropping() -> void:
	var script: Array[int] = []
	for i: int in 600:
		script.append(3 if i < 120 else (1 if i < 400 else 2))
	var a := _run_script(script)
	var b := _run_script(script)
	expect_true(a == b, "same threat script, same intensity trace")
	expect_eq(a[0], 3, "rises at once")
	var hold := roundi(Catalog.MUSIC_HOLD_SECONDS / DT)
	expect_eq(a[120 + hold - 2], 3, "holds before dropping")
	expect_eq(a[120 + hold + 1], 1, "drops after the hold")
	expect_eq(a[400], 2, "rises again at once")


func _run_script(script: Array[int]) -> PackedInt32Array:
	var d := MusicDirector.new()
	var out := PackedInt32Array()
	for t: int in script:
		d.step(DT, t)
		out.append(d.level)
	d.free()
	return out


func test_layers_crossfade_with_intensity() -> void:
	var d := MusicDirector.new()
	for _i: int in roundi(Catalog.MUSIC_FADE_SECONDS / DT) + 2:
		d.step(DT, 2)
	expect_near(d.gains[0], 1.0, 0.001, "pad in")
	expect_near(d.gains[2], 1.0, 0.001, "arp in at intensity 2")
	expect_near(d.gains[3], 0.0, 0.001, "lead out below 3")
	expect_near(d.layer_db(0), MusicRecipes.LAYER_DB[0], 0.01, "a full layer plays at its mix level")
	expect_eq(d.layer_db(3), MusicDirector.SILENT_DB, "a faded-out layer is silent")
	d.step(DT, MusicDirector.SILENT)
	expect_eq(d.level, MusicDirector.SILENT, "game over silences at once")
	d.step(0.5, MusicDirector.SILENT)
	expect_lt(d.gains[0], 0.6, "layers fade out")
	d.free()


func test_ducking_restores() -> void:
	expect_eq(MusicDirector.duck_db(0.0), Catalog.MUSIC_DUCK_DB, "ducks −4 dB at once")
	expect_eq(MusicDirector.duck_db(Catalog.MUSIC_DUCK_SECONDS - 0.01), Catalog.MUSIC_DUCK_DB, "holds 250 ms")
	var mid := MusicDirector.duck_db(Catalog.MUSIC_DUCK_SECONDS + Catalog.MUSIC_DUCK_RELEASE * 0.5)
	expect_true(mid < 0.0 and mid > Catalog.MUSIC_DUCK_DB, "releases smoothly (%.2f)" % mid)
	expect_eq(MusicDirector.duck_db(Catalog.MUSIC_DUCK_SECONDS + Catalog.MUSIC_DUCK_RELEASE), 0.0, "fully restored")
	var d := MusicDirector.new()
	for _i: int in 90:
		d.step(DT, 1)
	var base := d.layer_db(0)
	d.duck()
	d.step(DT, 1)
	expect_near(d.layer_db(0), base + Catalog.MUSIC_DUCK_DB, 0.01, "the duck lowers a playing layer")
	for _i: int in 30:
		d.step(DT, 1)
	expect_near(d.layer_db(0), base, 0.001, "and the layer comes back to its level")
	var e := SimEvent.new()
	e.type = SimEvent.Type.CITY_DESTROYED
	var events: Array[SimEvent] = [e]
	d.on_events(events)
	expect_eq(d.current_duck_db(), Catalog.MUSIC_DUCK_DB, "a city hit ducks the music")
	d.free()


func test_live_bass_is_off_by_default_and_never_headless() -> void:
	expect_false(MusicDirector.LIVE_BASS_DEFAULT, "off by default")
	expect_false(LiveBass.supported(), "the Dummy driver (and web) never get the generator")
	var d := MusicDirector.new()
	spawn(d)
	d.set_live_bass(true)
	expect_true(d.live_bass == null, "not created where unsupported")


func test_audio_synth_owns_four_music_players() -> void:
	var synth := tree.root.get_node_or_null(^"/root/AudioSynth")
	if not check(synth != null, "AudioSynth autoload exists"):
		return
	var players: Array = synth.get(&"music") as Array
	expect_eq(players.size(), MusicRecipes.LAYERS, "one player per layer")
	for p: Variant in players:
		expect_eq((p as AudioStreamPlayer).bus, &"Music", "music plays on the Music bus")

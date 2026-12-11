extends NeonTestCase
## S4.4: AudioSynth SFX (DESIGN §12): every sound bakes, is audible, never clips, matches its spec
## length, is byte-identical per seed; the voice pool honours its limits; baking is time-sliced.

const RMS_MIN := 0.05
const PEAK_MAX := 0.98
const LENGTH_TOLERANCE := 0.1
## Tests bake with a tighter slice so scheduler jitter can't push a slice past the frame budget.
const TEST_SLICE_USEC := 2000


static func _rms_peak(wav: AudioStreamWAV) -> Vector2:
	var x := SynthJob.samples(wav)
	var sum := 0.0
	var peak := 0.0
	for v: float in x:
		sum += v * v
		peak = maxf(peak, absf(v))
	return Vector2(sqrt(sum / maxf(float(x.size()), 1.0)), peak)


func test_every_sfx_bakes_audible_unclipped_and_on_length() -> void:
	var bank := SynthBank.new()
	bank.queue_sfx()
	var guard := 0
	while not bank.step(TEST_SLICE_USEC):
		guard += 1
		if guard > 100000:
			fail("bake never finished")
			return
	expect_eq(bank.progress(), 1.0, "progress ends at 1")
	expect_lt(float(bank.max_slice_usec), float(SynthBank.SLICE_BUDGET_USEC) + 1.0,
			"slowest bake slice %d µs within the 4 ms frame budget" % bank.max_slice_usec)
	expect_gt(float(bank.slices), 10.0, "the bake is spread over many frames")
	for id: StringName in SfxRecipes.ids():
		expect_eq(bank.variant_count(id), SfxRecipes.variants(id), "%s has every variant" % id)
		for v: int in SfxRecipes.variants(id):
			var wav := bank.get_stream(id, v)
			if not check(wav != null, "%s v%d baked" % [id, v]):
				continue
			expect_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS, "%s is 16-bit" % id)
			expect_eq(wav.mix_rate, SynthJob.RATE, "%s is 22 050 Hz" % id)
			expect_false(wav.stereo, "%s is mono" % id)
			var rp := _rms_peak(wav)
			expect_gt(rp.x, RMS_MIN, "%s v%d not silent (rms %.3f)" % [id, v, rp.x])
			expect_lt(rp.y, PEAK_MAX + 0.0001, "%s v%d does not clip (peak %.3f)" % [id, v, rp.y])
			var spec := SfxRecipes.length(id)
			expect_near(wav.get_length(), spec, spec * LENGTH_TOLERANCE,
					"%s v%d length %.3f vs spec %.3f" % [id, v, wav.get_length(), spec])


func test_same_seed_same_bytes_and_other_seed_differs() -> void:
	for id: StringName in [&"blast_small", &"emp_crackle", &"launch_flak"]:
		var a := _bake(id, 1, SynthBank.SYNTH_SEED)
		var b := _bake(id, 1, SynthBank.SYNTH_SEED)
		var c := _bake(id, 1, SynthBank.SYNTH_SEED + 1)
		expect_true(a.data == b.data, "%s is byte-identical for one seed" % id)
		expect_false(a.data == c.data, "%s changes with the seed" % id)


func test_variants_differ() -> void:
	var a := _bake(&"blast_small", 0, SynthBank.SYNTH_SEED)
	var b := _bake(&"blast_small", 1, SynthBank.SYNTH_SEED)
	expect_false(a.data == b.data, "two takes of one sound are not identical")


func test_loops_are_seamless_forward_loops() -> void:
	var wav := _bake(&"plasma_burn", 0, SynthBank.SYNTH_SEED)
	expect_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "burn loops")
	expect_eq(wav.loop_begin, 0, "loop starts at 0")
	expect_eq(wav.loop_end, wav.data.size() >> 1, "loop_end is the last frame")


func test_slicing_always_makes_progress() -> void:
	var bank := SynthBank.new()
	bank.queue(&"ui_tap", 0, SfxRecipes.build(&"ui_tap", 0, null), 7)
	var steps := 0
	while not bank.step(1):
		steps += 1
		if steps > 10000:
			fail("a 1 µs budget never finished the job")
			return
	expect_true(bank.has_stream(&"ui_tap"), "baked with a tiny budget")


func test_voice_pool_limits_under_a_200_event_burst() -> void:
	var bank := SynthBank.new()
	for id: StringName in [&"blast_small", &"blast_big", &"launch_flak", &"ciws_laser", &"combo_k", &"dry_click"]:
		for v: int in SfxRecipes.variants(id):
			bank.queue(id, v, SfxRecipes.build(id, v, null), SynthBank.seed_for(id, v))
	bank.bake_all()
	var pool := VoicePool.new()
	pool.bank = bank
	spawn(pool)
	expect_eq(pool.voice_count(), VoicePool.VOICES, "24 voices")
	var ids: Array[StringName] = [&"blast_small", &"blast_big", &"launch_flak", &"ciws_laser", &"combo_k", &"dry_click"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var now := 1000
	var max_active := 0
	var max_explosions := 0
	var max_flak := 0
	for i: int in 200:
		now += rng.randi_range(0, 12)
		pool.play(ids[rng.randi_range(0, ids.size() - 1)], -1, now)
		max_active = maxi(max_active, pool.active_count(now))
		max_explosions = maxi(max_explosions, pool.group_count(SfxRecipes.group(&"blast_small"), now))
		max_flak = maxi(max_flak, pool.group_count(SfxRecipes.group(&"launch_flak"), now))
	expect_true(max_active <= VoicePool.VOICES, "never more than 24 voices (%d)" % max_active)
	expect_true(max_explosions <= SfxRecipes.cap(&"blast_small"),
			"explosions capped at %d (%d)" % [SfxRecipes.cap(&"blast_small"), max_explosions])
	expect_true(max_flak <= SfxRecipes.cap(&"launch_flak"), "flak launches capped (%d)" % max_flak)
	expect_gt(float(pool.refused + pool.stolen), 0.0, "the burst forces refusals or steals")


func test_voice_pool_cooldown_and_pitch_jitter() -> void:
	var bank := SynthBank.new()
	bank.queue(&"dry_click", 0, SfxRecipes.build(&"dry_click", 0, null), 3)
	bank.bake_all()
	var pool := VoicePool.new()
	pool.bank = bank
	spawn(pool)
	var cool := roundi(SfxRecipes.cooldown(&"dry_click") * 1000.0)
	expect_true(pool.play(&"dry_click", 0, 5000), "first click plays")
	if cool > 0:
		expect_false(pool.play(&"dry_click", 0, 5000 + cool - 1), "cooling down")
	expect_true(pool.play(&"dry_click", 0, 5000 + cool + 1), "plays after the cooldown")
	expect_false(pool.play(&"nope", 0, 9000), "unknown sounds are refused")
	for p: Node in pool.get_children():
		var player := p as AudioStreamPlayer
		if player.stream != null:
			expect_near(player.pitch_scale, 1.0, VoicePool.PITCH_JITTER + 0.0001, "pitch within ±5 %")


func test_event_mapping() -> void:
	var e := SimEvent.new()
	e.type = SimEvent.Type.ENEMY_DESTROYED
	e.value = 5
	var out := SfxMap.sounds_for(e, null)
	expect_eq(out.size(), 1, "a ×5 combo stings")
	expect_eq(out[0][0], &"combo_k", "combo sting id")
	expect_eq(out[0][1], 3, "×5 is take 3 (k = 2…8)")
	e.value = 1
	expect_eq(SfxMap.sounds_for(e, null).size(), 0, "a single kill is silent")
	e.type = SimEvent.Type.CITY_DESTROYED
	expect_eq(SfxMap.sounds_for(e, null)[0][0], &"city_hit", "city hit")
	e.type = SimEvent.Type.DRY_FIRE
	expect_eq(SfxMap.sounds_for(e, null)[0][0], &"dry_click", "dry click")
	for t: int in SimEvent.Type.values():
		e.type = t as SimEvent.Type
		e.value = 3
		for pair: Array in SfxMap.sounds_for(e, null):
			expect_true(SfxRecipes.ids().has(pair[0] as StringName), "mapped sound %s exists" % pair[0])


func test_radar_ping_speeds_up_with_threat() -> void:
	var far := SfxMap.radar_interval(INF, 6)
	var near := SfxMap.radar_interval(0.5, 6)
	var tense := SfxMap.radar_interval(0.5, 2)
	expect_near(far, SfxMap.RADAR_SLOW, 0.001, "calm sky pings slowly")
	expect_lt(near, far, "close threats ping faster")
	expect_lt(tense, near, "≤ 2 cities pings faster still")
	expect_true(tense >= SfxMap.RADAR_FAST * SfxMap.TENSION_RATE - 0.001, "bounded")


static func _bake(id: StringName, variant: int, synth_seed: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	var seed_value := SynthBank.seed_for(id, variant, synth_seed)
	rng.seed = seed_value ^ 0x5F3759DF
	return SynthJob.new(id, variant, SfxRecipes.build(id, variant, rng), seed_value).render_all()

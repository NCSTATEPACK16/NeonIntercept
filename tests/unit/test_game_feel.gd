extends NeonTestCase
## S4.3: trauma shake, hit-stop and the slow-mo finale (DESIGN §10, §14).

const DT := 1.0 / 60.0


func _feel() -> Array:
	var run := RunController.new()
	var cam := Camera2D.new()
	var feel := GameFeel.new()
	feel.bind(run, cam)
	return [feel, run, cam]


func _free(parts: Array) -> void:
	for o: Variant in parts:
		(o as Node).free()


func _run_for(feel: GameFeel, seconds: float) -> void:
	for _i: int in roundi(seconds / DT):
		feel.step(DT)


func _event(type: SimEvent.Type, at: Vector2, value: int = 0, kind: int = -1) -> Array[SimEvent]:
	var e := SimEvent.new()
	e.type = type
	e.pos = at
	e.value = value
	e.kind = kind
	var out: Array[SimEvent] = [e]
	return out


func test_trauma_decays_to_zero_within_two_seconds() -> void:
	var parts := _feel()
	var feel: GameFeel = parts[0]
	feel.add_trauma(5.0, Vector2(100.0, 900.0))
	expect_near(feel.trauma, 1.0, 0.0001, "trauma caps at 1")
	feel.step(DT)
	expect_gt(feel.shake_offset.length(), 0.0, "it shakes")
	expect_lt(feel.shake_offset.length(), Catalog.SHAKE_OFFSET + 0.001, "never past 26 px")
	_run_for(feel, 2.0)
	expect_eq(feel.trauma, 0.0, "trauma is gone within 2 s")
	expect_near(feel.shake_offset.length(), 0.0, 0.0001, "and so is the shake")
	expect_near(feel.shake_rotation, 0.0, 0.0001, "and the roll")
	_free(parts)


func test_city_hit_shakes_and_hit_stop_restores_scale_exactly() -> void:
	var parts := _feel()
	var feel: GameFeel = parts[0]
	var run: RunController = parts[1]
	feel.on_events(_event(SimEvent.Type.CITY_DESTROYED, Vector2(600.0, 980.0)))
	expect_near(feel.trauma, Catalog.TRAUMA_CITY_HIT, 0.0001, "city hit trauma")
	expect_eq(run.time_scale, 0.0, "sim frozen in the hit-stop")
	expect_near(feel.vfx_scale(), Catalog.HITSTOP_VFX_SCALE, 0.0001, "VFX at 20 %")
	_run_for(feel, Catalog.HITSTOP_CITY_HIT + DT)
	expect_eq(run.time_scale, 1.0, "scale restored exactly")
	expect_eq(feel.vfx_scale(), 1.0, "VFX back to full speed")
	# Combo ≥ 4 and a Bunker kill stop too; a combo of 3 doesn't.
	feel.on_events(_event(SimEvent.Type.ENEMY_DESTROYED, Vector2(300.0, 300.0), 3, EnemyDef.Kind.ICBM))
	expect_eq(run.time_scale, 1.0, "combo 3: no stop")
	feel.on_events(_event(SimEvent.Type.ENEMY_DESTROYED, Vector2(300.0, 300.0), 4, EnemyDef.Kind.ICBM))
	expect_near(feel.hitstop_left, Catalog.HITSTOP_COMBO, 0.0001, "combo 4 stops 50 ms")
	feel.on_events(_event(SimEvent.Type.ENEMY_DESTROYED, Vector2(300.0, 300.0), 1, EnemyDef.Kind.BUNKER))
	expect_near(feel.hitstop_left, Catalog.HITSTOP_BUNKER_KILL, 0.0001, "the longer stop wins")
	_run_for(feel, 0.2)
	expect_eq(run.time_scale, 1.0, "restored again")
	_free(parts)


func test_finale_plays_once_and_restores_scale_and_zoom() -> void:
	var parts := _feel()
	var feel: GameFeel = parts[0]
	var run: RunController = parts[1]
	var cam: Camera2D = parts[2]
	cam.position = Vector2(720.0, 540.0)
	var at := Vector2(900.0, 300.0)
	feel.on_events(_event(SimEvent.Type.FINALE, at))
	expect_true(feel.in_finale(), "finale running")
	expect_near(run.time_scale, Catalog.FINALE_TIME_SCALE, 0.0001, "sim at 0.2×")
	_run_for(feel, Catalog.FINALE_SECONDS * 0.6)
	feel.apply_camera()
	expect_near(feel.zoom, Catalog.FINALE_ZOOM, 0.001, "zoomed to 1.35 mid-finale")
	expect_gt(cam.offset.x, 0.0, "the zoom leans toward the kill")
	expect_gt(feel.chroma_pulse, 0.5, "chroma pulse")
	feel.on_events(_event(SimEvent.Type.FINALE, at))
	expect_eq(feel.finales_played, 1, "a second FINALE doesn't restart it")
	_run_for(feel, Catalog.FINALE_SECONDS)
	feel.apply_camera()
	expect_false(feel.in_finale(), "finale over")
	expect_eq(run.time_scale, 1.0, "scale restored")
	expect_eq(cam.zoom, Vector2.ONE, "zoom restored")
	expect_eq(feel.chroma_pulse, 0.0, "pulse gone")
	feel.reset()
	feel.on_events(_event(SimEvent.Type.FINALE, at))
	expect_true(feel.in_finale(), "a new run can play it again")
	_free(parts)


func test_reduce_motion_quarters_shake_and_drops_the_zoom() -> void:
	var a := _feel()
	var b := _feel()
	var full: GameFeel = a[0]
	var calm: GameFeel = b[0]
	calm.reduce_motion = true
	for f: GameFeel in [full, calm]:
		f.add_trauma(0.8)
		f.step(0.05)
	expect_gt(full.shake_offset.length(), 0.0, "full shake moves")
	expect_near(calm.shake_offset.length(), full.shake_offset.length() * Catalog.REDUCE_MOTION_SHAKE, 0.0001,
		"Reduce Motion: shake ×0.25")
	expect_near(absf(calm.shake_rotation), absf(full.shake_rotation) * Catalog.REDUCE_MOTION_SHAKE, 0.00001,
		"and the roll")
	calm.start_finale(Vector2(800.0, 300.0))
	_run_for(calm, Catalog.FINALE_SECONDS * 0.6)
	expect_eq(calm.zoom, 1.0, "no zoom")
	expect_near((b[1] as RunController).time_scale, Catalog.FINALE_TIME_SCALE, 0.0001, "slow-mo still plays")
	# The shake slider scales linearly.
	var c := _feel()
	var half: GameFeel = c[0]
	half.shake_setting = 0.5
	half.add_trauma(0.8)
	half.step(0.05)
	expect_near(half.shake_offset.length(), full.shake_offset.length() * 0.5, 0.0001, "shake 50 %")
	_free(a)
	_free(b)
	_free(c)


func test_combo_label_punches_in() -> void:
	expect_near(FxLayer.punch(0.0), FxLayer.PUNCH_SCALE, 0.0001, "starts at 1.6×")
	expect_near(FxLayer.punch(FxLayer.PUNCH_SECONDS), 1.0, 0.0001, "settles at 1× after 120 ms")
	expect_near(FxLayer.punch(1.0), 1.0, 0.0001, "and stays")
	expect_lt(FxLayer.punch(0.06), FxLayer.PUNCH_SCALE, "shrinking")

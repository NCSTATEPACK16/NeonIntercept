extends NeonTestCase
## V2.4 wave cinematics: letterbox timing, typing, the threat briefing from the wave plan, and the
## last-kill cam (slow-mo + push-in, none during the finale, no zoom under Reduce Motion).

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


func _event(type: SimEvent.Type, at: Vector2 = Vector2(600.0, 400.0)) -> Array[SimEvent]:
	var e := SimEvent.new()
	e.type = type
	e.pos = at
	e.kind = EnemyDef.Kind.ICBM
	return [e] as Array[SimEvent]


func test_bar_cover_timing() -> void:
	expect_eq(CinemaOverlay.bar_cover(RunController.State.WAVE_INTRO, 0.0), 0.0, "intro starts open")
	expect_eq(CinemaOverlay.bar_cover(RunController.State.WAVE_INTRO, 1.0), 1.0, "intro bars in")
	expect_eq(CinemaOverlay.bar_cover(RunController.State.PLAYING, 0.0), 1.0, "combat starts letterboxed")
	expect_eq(CinemaOverlay.bar_cover(RunController.State.PLAYING, 1.0), 0.0, "bars gone in combat")
	expect_eq(CinemaOverlay.bar_cover(RunController.State.WAVE_CLEAR, 1.0), 1.0, "bars back at the clear")
	expect_eq(CinemaOverlay.bar_cover(RunController.State.DRAFT, 0.0), 0.0, "no bars on the draft")
	expect_eq(CinemaOverlay.bar_cover(RunController.State.TITLE, 5.0), 0.0, "no bars on the title")


func test_type_on() -> void:
	expect_eq(CinemaOverlay.type_on("WAVE 04", 0.0), "", "nothing yet")
	expect_eq(CinemaOverlay.type_on("WAVE 04", 0.5), "WAV", "half typed")
	expect_eq(CinemaOverlay.type_on("WAVE 04", 2.0), "WAVE 04", "all typed")
	expect_eq(CinemaOverlay.type_on("WAVE 04", -1.0), "", "before start")
	expect_eq(CinemaOverlay.wave_title(4), "WAVE 04", "padded")
	expect_eq(CinemaOverlay.wave_title(23), "WAVE 23", "endless keeps counting")


func test_threat_brief_matches_the_plan() -> void:
	var plan := WaveDirector.build(1983, 7)
	var brief := CinemaOverlay.threat_brief(plan)
	expect_true(brief.begins_with("INBOUND %d" % plan.spawns.size()), "leads with the total: " + brief)
	var total := 0
	for part: String in brief.split("  ·  ").slice(1):
		total += int(part.get_slice("×", 1))
	expect_eq(total, plan.spawns.size(), "the counts add up")
	expect_true(brief.contains("ICBM ×"), "ICBMs listed")
	for ch: String in brief:
		expect_true(VectorFont.supports(ch), "the vector font can draw '%s'" % ch)
	expect_eq(CinemaOverlay.threat_brief(null), "", "no plan, no brief")


func test_killcam_on_a_wave_ending_kill() -> void:
	var parts := _feel()
	var feel := parts[0] as GameFeel
	feel.on_events(_event(SimEvent.Type.ENEMY_DESTROYED, Vector2(900.0, 300.0)))
	feel.step(DT * 3.0)
	feel.on_events(_event(SimEvent.Type.WAVE_CLEAR))
	expect_true(feel.in_killcam(), "kill cam on the last kill")
	expect_near(feel.wanted_time_scale(), Catalog.KILLCAM_TIME_SCALE, 0.0001, "slow-mo")
	expect_eq(feel.killcam_at, Vector2(900.0, 300.0), "aimed at the kill")
	feel.step(Catalog.KILLCAM_SECONDS * 0.5)
	expect_gt(feel.zoom, 1.0, "pushing in")
	feel.step(Catalog.KILLCAM_SECONDS)
	expect_false(feel.in_killcam(), "over")
	expect_near(feel.wanted_time_scale(), 1.0, 0.0001, "back to speed")
	expect_near(feel.zoom, 1.0, 0.0001, "zoom back")
	_free(parts)


func test_no_killcam_after_a_quiet_clear_or_in_the_finale() -> void:
	var parts := _feel()
	var feel := parts[0] as GameFeel
	feel.on_events(_event(SimEvent.Type.ENEMY_DESTROYED))
	feel.step(Catalog.KILLCAM_WINDOW + 0.2)
	feel.on_events(_event(SimEvent.Type.WAVE_CLEAR))
	expect_false(feel.in_killcam(), "a clear long after the last kill: no kill cam")
	feel.start_finale(Vector2(700.0, 300.0))
	feel.on_events(_event(SimEvent.Type.ENEMY_DESTROYED))
	feel.on_events(_event(SimEvent.Type.WAVE_CLEAR))
	expect_false(feel.in_killcam(), "the finale owns the camera")
	_free(parts)


func test_reduce_motion_keeps_the_slowmo_but_not_the_zoom() -> void:
	var parts := _feel()
	var feel := parts[0] as GameFeel
	feel.reduce_motion = true
	feel.on_events(_event(SimEvent.Type.ENEMY_DESTROYED))
	feel.on_events(_event(SimEvent.Type.WAVE_CLEAR))
	feel.step(Catalog.KILLCAM_SECONDS * 0.5)
	expect_true(feel.in_killcam(), "kill cam still plays")
	expect_near(feel.zoom, 1.0, 0.0001, "no zoom under Reduce Motion")
	_free(parts)

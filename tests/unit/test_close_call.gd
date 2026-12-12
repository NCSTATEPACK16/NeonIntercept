extends NeonTestCase
## v3 close call (D042): a non-boss kill at y ≥ Catalog.CLOSE_CALL_Y scores CLOSE_CALL_POINTS × m
## on top of the kill (no combo), counts in RunStats and emits CLOSE_CALL after ENEMY_DESTROYED.

const FLAK := 0
const PLASMA := 1
const LOW_Y := 900.0
const HIGH_Y := 500.0


func _dummy(sim: BattleSim, at: Vector2) -> SimEnemy:
	var e := sim.spawn_enemy(Catalog.icbm(), at.x, SimEnemy.TargetKind.CITY, 0)
	e.pos = at
	e.speed = 0.0
	return e


func _blast(sim: BattleSim, at: Vector2, battery: int) -> void:
	sim.add_explosion(at, 60.0, 0.05, 0.30, 0.20, 2, 0, battery, 1.0)


func _events(sim: BattleSim, ticks: int) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for _i: int in ticks:
		sim.step()
		for e: SimEvent in sim.drain_events():
			if e.type == SimEvent.Type.ENEMY_DESTROYED or e.type == SimEvent.Type.CLOSE_CALL:
				out.append(e)
	return out


func test_low_kill_scores_the_close_call_bonus() -> void:
	var sim := BattleSim.new(11)
	sim.wave = 3
	_dummy(sim, Vector2(500.0, LOW_Y))
	_blast(sim, Vector2(500.0, LOW_Y), FLAK)
	var got := _events(sim, 30)
	expect_eq(got.size(), 2, "kill + close call")
	if got.size() == 2:
		expect_eq(got[0].type, SimEvent.Type.ENEMY_DESTROYED, "the kill comes first")
		expect_eq(got[1].type, SimEvent.Type.CLOSE_CALL, "then the close call")
		expect_eq(got[1].points, 60, "50 x m(3)=1.2")
		expect_eq(got[1].enemy_id, got[0].enemy_id, "names the kill")
		expect_eq(got[1].battery, FLAK, "credits the battery")
		expect_eq(got[1].family_id, got[0].family_id, "same family as the kill")
	expect_eq(sim.score, 30 + 60, "kill 25 x1.2 + bonus 50 x1.2")
	expect_eq(sim.stats.close_calls, 1, "counted in the run stats")


func test_high_kill_has_no_bonus() -> void:
	var sim := BattleSim.new(12)
	sim.wave = 3
	_dummy(sim, Vector2(500.0, HIGH_Y))
	_blast(sim, Vector2(500.0, HIGH_Y), FLAK)
	var got := _events(sim, 30)
	expect_eq(got.size(), 1, "kill only")
	expect_eq(sim.score, 30, "no bonus")
	expect_eq(sim.stats.close_calls, 0, "no close call")


func test_threshold_is_inclusive() -> void:
	var sim := BattleSim.new(13)
	sim.wave = 1
	_dummy(sim, Vector2(400.0, Catalog.CLOSE_CALL_Y))
	_dummy(sim, Vector2(1000.0, Catalog.CLOSE_CALL_Y - 0.5))
	_blast(sim, Vector2(400.0, Catalog.CLOSE_CALL_Y), FLAK)
	_blast(sim, Vector2(1000.0, Catalog.CLOSE_CALL_Y - 0.5), FLAK)
	_events(sim, 30)
	expect_eq(sim.stats.kills, 2, "both die")
	expect_eq(sim.stats.close_calls, 1, "only the one at the line")
	expect_eq(sim.score, 25 + 25 + 50, "one bonus")


func test_bonus_ignores_the_combo() -> void:
	var sim := BattleSim.new(14)
	sim.wave = 1
	_dummy(sim, Vector2(690.0, LOW_Y))
	_dummy(sim, Vector2(710.0, LOW_Y))
	_blast(sim, Vector2(700.0, LOW_Y), PLASMA)
	_events(sim, 30)
	expect_eq(sim.stats.close_calls, 2, "two close calls")
	expect_eq(sim.score, 25 + 50 + 50 + 50, "kills x1, x2; each bonus flat 50")


func test_close_call_is_deterministic() -> void:
	var a := BattleSim.new(15)
	var b := BattleSim.new(15)
	for s: BattleSim in [a, b]:
		s.wave = 2
		_dummy(s, Vector2(300.0, LOW_Y))
		_blast(s, Vector2(300.0, LOW_Y), FLAK)
		_events(s, 20)
	expect_eq(a.state_hash(), b.state_hash(), "same seed, same commands, same hash")


func test_popup_and_sound() -> void:
	expect_eq(FxLayer.close_call_label(60), "CLOSE CALL +60", "banner text")
	var left := FxLayer.close_call_anchor(Vector2(40.0, LOW_Y))
	expect_eq(left.x, FxLayer.CLOSE_CALL_MARGIN_X, "kept off the left edge")
	expect_eq(left.y, LOW_Y + FxLayer.CLOSE_CALL_OFFSET.y, "raised above the kill")
	var right := FxLayer.close_call_anchor(Vector2(1420.0, LOW_Y))
	expect_eq(right.x, Catalog.FIELD_SIZE.x - FxLayer.CLOSE_CALL_MARGIN_X, "kept off the right edge")
	var e := SimEvent.new()
	e.type = SimEvent.Type.CLOSE_CALL
	var sounds := SfxMap.sounds_for(e, null)
	expect_eq(sounds.size(), 1, "one sound")
	if sounds.size() == 1:
		expect_eq(sounds[0][0], &"combo_k", "the top arpeggio step")


func test_one_banner_per_blast() -> void:
	var layer := FxLayer.new()
	var events: Array[SimEvent] = []
	for family: int in [7, 7, 9]:
		var e := SimEvent.new()
		e.type = SimEvent.Type.CLOSE_CALL
		e.family_id = family
		e.points = 50
		e.pos = Vector2(600.0, LOW_Y)
		events.append(e)
	layer.on_events(events)
	var labels := layer.close_call_labels()
	expect_eq(labels.size(), 2, "one banner per family")
	expect_true(labels.has("CLOSE CALL ×2 +100"), "family 7 totals two")
	expect_true(labels.has("CLOSE CALL +50"), "family 9 alone")
	expect_eq(layer.combo_labels().size(), 0, "not counted as combo labels")
	layer.free()

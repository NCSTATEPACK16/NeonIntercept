extends NeonTestCase
## S3.5: persistence (DESIGN §15) and modes (DESIGN §7): save/load roundtrip, corrupt-file recovery
## (backup, then defaults, never a crash), v0 migration, history cap, settings, records, the Endless
## unlock, Daily Strike seeding and official vs practice recording; Endless runs past wave 15.

const PATH := "user://neon_save_unit.json"
const DATE := "2026-12-11"
const TIME := "2026-12-11T09:30:00"
## A pre-release (v0) save: a flat dictionary, no version key.
const V0_FIXTURE := '{"high_score": 48210, "best_wave": 11, "runs": 7, "victories": 1}'


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	for p: String in [PATH, SaveGame.backup_path(PATH), SaveGame.temp_path(PATH)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _record(g: SaveGame, score: int, victory: bool = false, mode: String = SaveGame.MODE_RUN,
		date: String = DATE) -> Dictionary:
	return g.record_run(score, 9, victory, 77, 4, mode, date, TIME)


func test_roundtrip() -> void:
	var g := SaveGame.new()
	_record(g, 12345)
	g.set_setting("shake", 0.5)
	g.set_setting("show_fps", true)
	expect_eq(g.save_to(PATH), OK, "saved")
	expect_false(FileAccess.file_exists(SaveGame.temp_path(PATH)), "no temp file left behind")
	var h := SaveGame.new()
	expect_eq(h.load_from(PATH), "file", "loaded the file")
	expect_eq(h.data, g.data, "identical after a roundtrip")
	expect_eq(int(h.records()["high_score"]), 12345, "high score")
	expect_eq(float(h.settings()["shake"]), 0.5, "settings persisted")
	expect_eq(bool(h.settings()["show_fps"]), true, "flag setting persisted")
	expect_eq(int(h.data["version"]), 1, "schema v1")


func test_corrupt_file_falls_back_to_backup_then_defaults() -> void:
	var g := SaveGame.new()
	_record(g, 100)
	g.save_to(PATH)
	_record(g, 200)
	g.save_to(PATH)
	expect_true(FileAccess.file_exists(SaveGame.backup_path(PATH)), "the previous good copy is kept as .bak")
	_write_raw(PATH, '{"version": 1, "records": {"high_sc')
	var h := SaveGame.new()
	expect_eq(h.load_from(PATH), "backup", "a truncated file loads the backup")
	expect_eq(int(h.records()["high_score"]), 100, "the backup's data")
	expect_eq(int(h.records()["runs"]), 1, "one run in the backup")
	_write_raw(SaveGame.backup_path(PATH), "not json at all")
	var d := SaveGame.new()
	expect_eq(d.load_from(PATH), "defaults", "both corrupt: defaults, no crash")
	expect_eq(d.data, SaveGame.defaults(), "fresh defaults")
	_write_raw(PATH, "[1, 2, 3]")
	expect_eq(SaveGame.new().load_from(PATH), "defaults", "valid JSON of the wrong shape is rejected too")
	_write_raw(PATH, '{"version": 99}')
	expect_eq(SaveGame.new().load_from(PATH), "defaults", "a save from a newer version is not trusted")
	expect_eq(SaveGame.new().load_from("user://does_not_exist.json"), "defaults", "missing file: defaults")


func test_bad_types_are_sanitised() -> void:
	var text := '{"version": 1, "records": {"high_score": "lots", "runs": 3.0}, "settings": {"shake": true},' \
		+ ' "history": [{"score": 5, "mode": 3}, "junk"]}'
	var data := SaveGame.parse(text)
	expect_eq(int(data["records"]["high_score"]), 0, "a string high score falls back to 0")
	expect_eq(typeof(data["records"]["runs"]), TYPE_INT, "runs coerced to int")
	expect_eq(float(data["settings"]["shake"]), 1.0, "a bool shake keeps the default")
	expect_eq((data["history"] as Array).size(), 1, "non-dictionary history entries dropped")
	expect_eq(str((data["history"] as Array)[0]["mode"]), "run", "bad mode -> default")


func test_migrates_v0_fixture() -> void:
	_write_raw(PATH, V0_FIXTURE)
	var g := SaveGame.new()
	expect_eq(g.load_from(PATH), "file", "a v0 file loads")
	expect_eq(int(g.data["version"]), 1, "migrated to v1")
	expect_eq(int(g.records()["high_score"]), 48210, "high score kept")
	expect_eq(int(g.records()["best_wave"]), 11, "best wave kept")
	expect_eq(int(g.records()["runs"]), 7, "runs kept")
	expect_true(g.endless_unlocked(), "a v0 victory unlocks Endless")
	expect_eq(float(g.settings()["music"]), 0.8, "new sections get defaults")
	expect_eq(g.save_to(PATH), OK, "and saves as v1")
	var f := FileAccess.open(PATH, FileAccess.READ)
	expect_true(f.get_as_text().contains('"version": 1'), "written with version 1")
	f.close()


func test_history_capped_at_twenty() -> void:
	var g := SaveGame.new()
	for i: int in 27:
		_record(g, i)
	expect_eq(g.history().size(), 20, "20 entries")
	expect_eq(int(g.history()[0]["score"]), 7, "the oldest are dropped")
	expect_eq(int(g.history()[19]["score"]), 26, "the newest is last")
	expect_eq(int(g.records()["runs"]), 27, "but every run counts")


func test_records_and_endless_unlock() -> void:
	var g := SaveGame.new()
	expect_false(g.endless_unlocked(), "locked at first")
	var first := _record(g, 500)
	expect_true(bool(first["high_score"]), "first score is a record")
	expect_false(bool(first["endless_unlocked"]), "a loss unlocks nothing")
	var lower := _record(g, 300)
	expect_false(bool(lower["high_score"]), "a lower score is not")
	var win := _record(g, 9000, true)
	expect_true(bool(win["endless_unlocked"]), "the first victory unlocks Endless")
	expect_true(g.endless_unlocked(), "unlocked")
	expect_false(bool(_record(g, 1, true)["endless_unlocked"]), "only the first time")
	expect_eq(int(g.records()["victories"]), 2, "victories counted")
	expect_eq(int(g.records()["high_score"]), 9000, "high score")
	expect_eq(int(g.records()["best_combo"]), 4, "best combo")


func test_daily_official_then_practice() -> void:
	var g := SaveGame.new()
	expect_false(g.daily_done(DATE), "no official score yet")
	expect_eq(str(_record(g, 4000, false, SaveGame.MODE_DAILY)["daily"]), SaveGame.DAILY_OFFICIAL, "first is official")
	expect_true(g.daily_done(DATE), "done for today")
	expect_eq(str(_record(g, 6000, false, SaveGame.MODE_DAILY)["daily"]), SaveGame.DAILY_PRACTICE, "then practice")
	expect_eq(str(_record(g, 5000, false, SaveGame.MODE_DAILY)["daily"]), SaveGame.DAILY_PRACTICE, "still practice")
	expect_eq(int(g.daily()["official_score"]), 4000, "official stays the first attempt")
	expect_eq(int(g.daily()["practice_best"]), 6000, "best practice")
	expect_eq(str(_record(g, 100, false, SaveGame.MODE_RUN)["daily"]), SaveGame.DAILY_NONE, "a normal run isn't daily")
	var next_day := _record(g, 700, false, SaveGame.MODE_DAILY, "2026-12-12")
	expect_eq(str(next_day["daily"]), SaveGame.DAILY_OFFICIAL, "a new UTC date gets a new official attempt")
	expect_eq(int(g.daily()["practice_best"]), 0, "practice resets with the day")


func test_daily_seed_stable_and_distinct() -> void:
	var a := RunModes.daily_seed(DATE)
	expect_eq(RunModes.daily_seed(DATE), a, "stable for a date")
	expect_eq(a, ("NEON-" + DATE).hash() & 0x7FFFFFFF, "hash(\"NEON-\" + date)")
	var seen: Dictionary = {a: true}
	for d: String in ["2026-12-12", "2026-12-10", "2027-01-01", "2026-11-11"]:
		var s := RunModes.daily_seed(d)
		expect_false(seen.has(s), "%s differs" % d)
		seen[s] = true
	expect_gt(float(a), 0.0, "positive")
	# Same date: the same waves and the same draft offers for everyone.
	var one := WaveDirector.build(a, 3)
	var two := WaveDirector.build(RunModes.daily_seed(DATE), 3)
	expect_eq(one.spawns.size(), two.spawns.size(), "same wave plan")
	var o1 := Draft.new(a).offer(Modifiers.new(), 0)
	var o2 := Draft.new(RunModes.daily_seed(DATE)).offer(Modifiers.new(), 0)
	for i: int in o1.size():
		expect_eq(o1[i].id, o2[i].id, "same offer card %d" % i)


func _defend(sim: BattleSim) -> void:
	for e: SimEnemy in sim.enemies:
		if e.pos.y <= 0.0 or e.pos.x < 0.0 or e.pos.x > Catalog.FIELD_SIZE.x:
			continue
		var boss := e as SimBoss
		if boss == null:
			sim.add_explosion(e.pos, 20.0, 0.05, 0.05, 0.05, 5, 0, 0, 1.0)
		elif sim.tick % 20 == 0:
			sim.add_explosion(e.pos + boss.aim_offset(), 6.0, 0.05, 0.05, 0.05, 1, 0, 0, 1.0)


func test_endless_continues_past_wave_fifteen() -> void:
	var run := RunController.new()
	run.auto_step = false
	run.start_run(31, [] as Array[SimSpawn], 15, RunModes.Mode.ENDLESS)
	var finished: Array[bool] = []
	run.run_finished.connect(func(v: bool) -> void: finished.append(v))
	var guard := 0
	while run.sim.wave < 16 and not run.is_run_over() and guard < 60 * 400:
		if run.state == RunController.State.DRAFT:
			run.pick(0)
		_defend(run.sim)
		run.advance_ticks(1)
		guard += 1
	expect_eq(run.sim.wave, 16, "wave 16 started")
	expect_false(run.is_run_over(), "no VICTORY in Endless")
	expect_true(finished.is_empty(), "the run hasn't finished")
	expect_eq(Hud.wave_text(run.mode, 16), "ENDLESS  WAVE 16", "HUD wave label")
	for c: int in Catalog.CITY_XS.size():
		run.sim.strike_city(c)
	run.advance_ticks(1)
	expect_eq(run.state, RunController.State.GAME_OVER, "Endless ends at GAME_OVER")
	expect_eq(finished, [false] as Array[bool], "run_finished(false) once")
	run.free()


func test_daily_retry_keeps_the_seed() -> void:
	var run := RunController.new()
	run.auto_step = false
	var seed_value := RunModes.daily_seed(DATE)
	run.start_run(seed_value, [] as Array[SimSpawn], 1, RunModes.Mode.DAILY)
	run.restart()
	expect_eq(run.sim.run_seed, seed_value, "a Daily retry replays the same seed")
	expect_eq(run.mode, RunModes.Mode.DAILY, "and stays Daily")
	run.start_run(5, [] as Array[SimSpawn], 1, RunModes.Mode.RUN)
	run.restart()
	expect_true(run.sim.run_seed != 5, "a normal retry takes a new seed")
	run.free()

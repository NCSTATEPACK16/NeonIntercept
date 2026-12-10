extends NeonTestCase
## G8 gauntlet: the AutoPilot plays real runs at sim speed for N seeds (--seeds=N). Asserts no
## errors, termination within the tick limit, and replay determinism (the recorded commands alone
## reproduce the same state_hash). Writes build/telemetry/gauntlet.csv.

const LAST_WAVE := 3
const TICKS_PER_WAVE := 7200
const SEED_BASE := 1000
const CSV_PATH := "res://build/telemetry/gauntlet.csv"


func _seed_count() -> int:
	return maxi(1, int(str(args.get("seeds", "10"))))


func test_bot_plays_waves_one_to_three() -> void:
	var rows := PackedStringArray(["seed,skill,wave_reached,cleared_last,ticks,score,cities_left,shots,commands,hash,replay_ok"])
	var limit := TICKS_PER_WAVE * LAST_WAVE
	for i: int in _seed_count():
		var seed_value := SEED_BASE + i
		var driver := BotDriver.new(seed_value, Catalog.bot_skill(&"veteran"))
		var done := driver.play(LAST_WAVE, limit)
		expect_true(done, "seed %d terminates within %d ticks" % [seed_value, limit])
		var h := driver.state_hash()
		var replayed := BotDriver.replay(seed_value, driver.commands, driver.ticks)
		expect_eq(replayed, h, "seed %d replays to the same state_hash" % seed_value)
		var s := driver.run.sim
		var cleared := s.wave == LAST_WAVE and not s.wave_active and not s.game_over
		rows.append("%d,%s,%d,%s,%d,%d,%d,%d,%d,%d,%s" % [seed_value, driver.bot.skill.id, s.wave, cleared,
			driver.ticks, s.score, s.cities_alive(), s.shots_fired, driver.commands.size(), h, replayed == h])
		expect_gt(float(driver.commands.size()), 0.0, "seed %d: the bot fired" % seed_value)
		driver.dispose()
	_write_csv(rows)


func _write_csv(rows: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CSV_PATH.get_base_dir()))
	var f := FileAccess.open(CSV_PATH, FileAccess.WRITE)
	if not check(f != null, "can write %s" % CSV_PATH):
		return
	f.store_string("\n".join(rows) + "\n")
	f.close()
	print("GAUNTLET csv=%s rows=%d" % [CSV_PATH, rows.size() - 1])

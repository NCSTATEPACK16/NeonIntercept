extends NeonTestCase
## G8 gauntlet: the AutoPilot plays full 15-wave runs at sim speed for N seeds (--seeds=N) × each
## skill (novice / veteran / ace).
## Asserts no errors, termination within the tick limit, replay determinism (the recorded commands
## alone reproduce the same state_hash), and that every run reaches a real ending (GAME_OVER or
## VICTORY). Writes build/telemetry/gauntlet.csv.

const TICKS_PER_WAVE := 7200
const SEED_BASE := 1000
const CSV_PATH := "res://build/telemetry/gauntlet.csv"


func _seed_count() -> int:
	return maxi(1, int(str(args.get("seeds", "10"))))


func test_bot_plays_full_runs() -> void:
	var rows := PackedStringArray(["seed,skill,wave_reached,victory,ticks,score,cities_left,cities_lost_per_wave,shots,accuracy,replay_ok,upgrades"])
	var limit := TICKS_PER_WAVE * Catalog.RUN_WAVES
	var completed := 0
	var best_wave := 0
	## skill -> summed wave reached (for the ordering check and the summary line).
	var wave_sum: Dictionary = {}
	var wins: Dictionary = {}
	for skill: StringName in Catalog.BOT_SKILLS:
		wave_sum[skill] = 0
		wins[skill] = 0
		for i: int in _seed_count():
			var seed_value := SEED_BASE + i
			var driver := BotDriver.new(seed_value, Catalog.bot_skill(skill))
			var done := driver.play(Catalog.RUN_WAVES, limit)
			expect_true(done, "seed %d terminates within %d ticks" % [seed_value, limit])
			var over := driver.run.is_run_over()
			expect_true(over, "seed %d reaches GAME_OVER or VICTORY (state %d, wave %d)" % [seed_value, driver.run.state, driver.wave_reached()])
			if over:
				completed += 1
			best_wave = maxi(best_wave, driver.wave_reached())
			wave_sum[skill] = int(wave_sum[skill]) + driver.wave_reached()
			if driver.run.state == RunController.State.VICTORY:
				wins[skill] = int(wins[skill]) + 1
			var h := driver.state_hash()
			var replayed := BotDriver.replay(seed_value, driver.commands, driver.ticks, driver.picks)
			expect_eq(replayed, h, "seed %d replays to the same state_hash" % seed_value)
			var s := driver.run.sim
			rows.append("%d,%s,%d,%s,%d,%d,%d,%s,%d,%.3f,%s,%s" % [seed_value, skill, driver.wave_reached(),
				driver.run.state == RunController.State.VICTORY, driver.ticks, s.score, s.cities_alive(),
				" ".join(driver.cities_lost_per_wave()), s.stats.shots, s.stats.accuracy(), replayed == h,
				" ".join(_upgrade_ids(s))])
			driver.dispose()
	expect_true(completed >= 1, "at least one full run completes")
	expect_true(best_wave >= 5, "the bot reaches W5 (Siege Lancer) on at least one seed")
	expect_true(best_wave >= 10, "the bot reaches W10 (Swarm Mothership) on at least one seed (best W%d)" % best_wave)
	for skill: StringName in Catalog.BOT_SKILLS:
		print("GAUNTLET skill=%s mean_wave=%.2f wins=%d/%d" % [skill,
			float(wave_sum[skill]) / float(_seed_count()), int(wins[skill]), _seed_count()])
	expect_true(int(wave_sum[&"ace"]) >= int(wave_sum[&"novice"]),
		"ace gets at least as far as novice on average (%d vs %d waves)" % [wave_sum[&"ace"], wave_sum[&"novice"]])
	_write_csv(rows)


func _upgrade_ids(s: BattleSim) -> PackedStringArray:
	var out := PackedStringArray()
	for d: UpgradeDef in s.mods.stack_list:
		out.append(String(d.id))
	return out


func _write_csv(rows: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CSV_PATH.get_base_dir()))
	var f := FileAccess.open(CSV_PATH, FileAccess.WRITE)
	if not check(f != null, "can write %s" % CSV_PATH):
		return
	f.store_string("\n".join(rows) + "\n")
	f.close()
	print("GAUNTLET csv=%s rows=%d" % [CSV_PATH, rows.size() - 1])

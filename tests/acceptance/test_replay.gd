extends NeonTestCase
## v3.4 (D046): a played run is recorded as its sim calls by tick, and replaying that log on a
## fresh sim from the same seed reproduces it exactly (score and full state hash), including
## through the save's int encoding, a draft reroll and pick, armed batteries and the second wave.
## The title's attract plays the saved best run, ends on its own, and drops a log that no longer
## matches the rules.

const SEED := 4242
const RUN_LIMIT_TICKS := 60 * 240


## Plays a run through RunController's player-facing API (taps, arming, draft) with an AutoPilot
## choosing the targets, until 10 s into wave 2. Returns the controller (caller frees it).
func _played_run() -> RunController:
	var run := RunController.new()
	run.auto_step = false
	run.start_run(SEED)
	var bot := AutoPilot.new(SEED, Catalog.bot_skill(&"veteran"))
	var drafts := 0
	for _i: int in RUN_LIMIT_TICKS:
		# Stop right after a step, so nothing is left queued for a tick the replay won't reach.
		if run.is_run_over():
			break
		if run.wave_number >= 2 and run.state == RunController.State.PLAYING and run.state_ticks >= 600:
			break
		if run.state == RunController.State.DRAFT:
			if drafts == 0 and run.reroll():
				drafts += 1
			run.pick(1)
		elif run.accepts_fire():
			for c: FireCommand in bot.think(run.sim):
				if c.target.y >= Catalog.SILO_TAP_TOP_Y:
					continue
				if c.battery >= 0:
					run.arm(c.battery)
				run.handle_tap(c.target)
		run.advance_ticks(1)
	return run


func _replay(log: ReplayLog, until_tick: int) -> BattleSim:
	var sim := BattleSim.new(log.run_seed)
	var player := ReplayPlayer.new(log)
	while sim.tick < until_tick:
		player.apply_due(sim)
		sim.step()
	return sim


func _count(log: ReplayLog, op: ReplayLog.Op) -> int:
	var n := 0
	for o: int in log.ops:
		if o == op:
			n += 1
	return n


func test_replay_reproduces_a_played_run() -> void:
	var run := _played_run()
	var log := run.recorder
	if not expect_true(log != null, "a directed run records"):
		run.free()
		return
	expect_true(run.wave_number >= 2, "reached wave 2")
	expect_true(_count(log, ReplayLog.Op.FIRE) > 20, "fire commands recorded")
	expect_eq(_count(log, ReplayLog.Op.WAVE), 2, "two wave starts")
	expect_eq(_count(log, ReplayLog.Op.DRAFT_OPEN), 1, "a draft opened")
	expect_eq(_count(log, ReplayLog.Op.REROLL), 1, "a reroll")
	expect_eq(_count(log, ReplayLog.Op.PICK), 1, "a pick")
	expect_true(run.sim.score > 0, "the run scored")
	var direct := _replay(log, run.sim.tick)
	expect_eq(direct.score, run.sim.score, "replay: same score")
	expect_eq(direct.state_hash(), run.sim.state_hash(), "replay: same state hash")
	var saved := ReplayLog.decode(SaveGame.sanitise({"replay": log.encode()})["replay"] as Array)
	if expect_true(saved != null, "the save's ints decode"):
		var again := _replay(saved, run.sim.tick)
		expect_eq(again.state_hash(), run.sim.state_hash(), "replay from the save: same state hash")
	var other := BattleSim.new(SEED + 1)
	var drift := ReplayPlayer.new(log)
	while other.tick < run.sim.tick and not drift.finished():
		drift.apply_due(other)
		other.step()
	expect_true(other.state_hash() != run.sim.state_hash(), "another seed gives another run")
	run.free()


func test_targets_are_quantised_exactly() -> void:
	var odd := Vector2(311.3337, 207.0619)
	var q := ReplayLog.quantize(odd)
	expect_true(q.distance_to(odd) <= 0.5 / ReplayLog.AIM_QUANTUM * sqrt(2.0), "within half a quantum")
	expect_eq(ReplayLog.quantize(q), q, "idempotent")
	var log := ReplayLog.new(1, 0)
	log.add_fire(FireCommand.new(12, 2, q))
	expect_eq(log.fire_at(0).target, q, "stored as ints, read back exactly")
	expect_eq(log.fire_at(0).battery, 2, "battery kept")
	expect_eq(log.fire_at(0).tick, 12, "tick kept")
	var run := RunController.new()
	run.auto_step = false
	run.start_run(SEED)
	run.advance_ticks(roundi(Catalog.WAVE_INTRO_SECONDS / BattleSim.DT) + 1)
	run.handle_tap(odd)
	expect_eq(run.recorder.size(), 2, "wave + fire recorded")
	expect_eq(run.recorder.fire_at(1).target, q, "the tap reaches the sim quantised")
	run.free()


func test_decode_rejects_bad_logs() -> void:
	var log := ReplayLog.new(77, 1)
	log.add(5, ReplayLog.Op.WAVE, 1, 0)
	log.add_fire(FireCommand.new(9, -1, Vector2(100.0, 200.0)))
	log.add(400, ReplayLog.Op.DRAFT_OPEN)
	log.add(450, ReplayLog.Op.PICK, 2)
	var ints := log.encode()
	var back := ReplayLog.decode(ints)
	if expect_true(back != null, "round trip"):
		expect_eq(back.run_seed, 77, "seed")
		expect_eq(back.mode, 1, "mode")
		expect_eq(back.ticks, log.ticks, "ticks")
		expect_eq(back.ops, log.ops, "ops")
		expect_eq(back.args, log.args, "args")
		expect_eq(back.xs, log.xs, "xs")
	expect_true(ReplayLog.decode([]) == null, "empty")
	var wrong_version := ints.duplicate()
	wrong_version[0] = ReplayLog.VERSION + 1
	expect_true(ReplayLog.decode(wrong_version) == null, "other version")
	expect_true(ReplayLog.decode(ints.slice(0, ints.size() - 1)) == null, "truncated")
	var extra := ints.duplicate()
	extra.append(3)
	expect_true(ReplayLog.decode(extra) == null, "trailing junk")
	var backwards := ints.duplicate()
	backwards[4 + 4] = -3
	expect_true(ReplayLog.decode(backwards) == null, "ticks can't run backwards")
	var bad_op := ints.duplicate()
	bad_op[5] = 99
	expect_true(ReplayLog.decode(bad_op) == null, "unknown op")
	expect_true(ReplayLog.decode([1, 2, "x", 0]) == null, "not ints")
	var clean := SaveGame.sanitise({"replay": [1, "x", 3]})
	expect_eq((clean["replay"] as Array).size(), 0, "the save drops a non-int replay")


func test_attract_plays_the_replay_then_moves_on() -> void:
	var played := _played_run()
	var log := played.recorder
	var target_tick := mini(played.sim.tick, 1800)
	var direct := _replay(log, target_tick)
	var run := RunController.new()
	run.auto_step = false
	run.start_replay_attract(log)
	expect_eq(run.state, RunController.State.TITLE, "in TITLE")
	expect_true(run.attract and run.replay != null, "replaying")
	expect_true(run.recorder == null, "an attract never records")
	run.advance_ticks(target_tick)
	expect_eq(run.state, RunController.State.TITLE, "stays in TITLE")
	expect_eq(run.sim.state_hash(), direct.state_hash(), "the attract replay matches a direct replay")
	expect_eq(run.shots_fired(), 0, "attract shots aren't counted")
	var limit := roundi(Catalog.ATTRACT_REPLAY_SECONDS / BattleSim.DT)
	while run.replay != null and run.state_ticks <= limit:
		run.advance_ticks(1)
	expect_true(run.replay == null, "a time limit ends the replay")
	expect_true(run.state_ticks <= 1, "right at the limit")
	expect_eq(run.state, RunController.State.TITLE, "the bot attract carries on")
	expect_eq(run.wave_number, Catalog.ATTRACT_WAVES[0], "from the first attract wave")
	# A log made under other rules: its first wave start records a score the sim won't have.
	var stale := ReplayLog.decode(log.encode())
	stale.xs[0] = 12345
	run.attract_replay = stale
	run.start_replay_attract(stale)
	var guard := 0
	while not run.replay_rejected and guard < 600:
		run.advance_ticks(1)
		guard += 1
	expect_true(run.replay_rejected, "a desynced replay is rejected")
	expect_true(run.attract_replay == null, "and forgotten")
	expect_true(run.replay == null, "the attract moved on")
	played.free()
	run.free()


func test_attract_cycle_and_idle_fast_forward() -> void:
	var run := RunController.new()
	run.auto_step = false
	var log := ReplayLog.new(SEED, 0)
	log.add(200, ReplayLog.Op.WAVE, 1, 0)
	run.attract_replay = log
	run.start_attract(SEED, Catalog.ATTRACT_WAVES[0])
	var replays := 0
	for _i: int in Catalog.ATTRACT_REPLAY_EVERY * 2:
		run.attract_runs = Catalog.ATTRACT_REPLAY_EVERY - 1 if replays == 0 else run.attract_runs
		run.call("_next_attract")
		if run.replay != null:
			replays += 1
			expect_true(run.replay_idle(), "nothing on the field before the first wave: fast-forward")
			run.advance_ticks(201)
			expect_false(run.replay_idle(), "the wave's spawns are queued: normal speed")
			run.call("_next_attract")
			expect_true(run.replay == null, "a replay is followed by the bot")
	expect_true(replays >= 1, "the cycle includes the replay")
	run.free()

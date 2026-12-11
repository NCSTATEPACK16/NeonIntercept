class_name BotDriver
extends RefCounted
## Plays a whole run headlessly: a RunController (not in the tree, stepped by hand) driven by an
## AutoPilot, as fast as the CPU allows. Records every command so the run can be replayed without
## the bot (gauntlet determinism, G8). Call dispose() when done: it frees the controller.

const BOT_SEED_SALT := 0x0B07
const REROLL := -1

var run: RunController
var bot: AutoPilot
var run_seed: int = 0
var commands: Array[FireCommand] = []
## Draft decisions: (tick, card index), or (tick, REROLL) for the reroll, in order.
var picks: Array[Vector2i] = []
var ticks: int = 0
## Cities alive at the start of each wave (index 0 = wave 1).
var cities_at_wave_start: Array[int] = []


func _init(seed_value: int, skill: BotSkillDef) -> void:
	run_seed = seed_value
	run = RunController.new()
	run.auto_step = false
	run.start_run(seed_value)
	bot = AutoPilot.new(seed_value ^ BOT_SEED_SALT, skill)
	if run.sim.wave > 0:
		cities_at_wave_start.append(run.sim.cities_alive())


func step() -> void:
	var sim := run.sim
	if run.state == RunController.State.DRAFT:
		_draft()
	for c: FireCommand in bot.think(sim):
		sim.queue_command(c)
		commands.append(c)
	var wave_before := sim.wave
	run.advance_ticks(1)
	ticks += 1
	if run.sim.wave != wave_before:
		cities_at_wave_start.append(run.sim.cities_alive())


## The bot drafts at once: maybe its one reroll, then a card. Every decision is recorded.
func _draft() -> void:
	if bot.wants_reroll(run.sim, run.sim.draft.current) and run.reroll():
		picks.append(Vector2i(ticks, REROLL))
	var index := bot.choose_card(run.sim, run.sim.draft.current)
	if run.pick(index):
		picks.append(Vector2i(ticks, index))


## Plays until the run ends, `last_wave` has been cleared, or `tick_limit` steps have run.
## Returns true when it stopped for a reason other than the tick limit.
func play(last_wave: int, tick_limit: int) -> bool:
	while ticks < tick_limit:
		if finished(last_wave):
			return true
		step()
	return finished(last_wave)


func finished(last_wave: int) -> bool:
	if run.is_run_over():
		return true
	if last_wave >= Catalog.RUN_WAVES:
		return false
	return run.sim.wave > last_wave or (run.sim.wave == last_wave and not run.sim.wave_active)


func wave_reached() -> int:
	return run.sim.wave


## Cities lost in each wave fought (as text, one entry per wave).
func cities_lost_per_wave() -> PackedStringArray:
	var out := PackedStringArray()
	for w: int in cities_at_wave_start.size():
		var end := cities_at_wave_start[w + 1] if w + 1 < cities_at_wave_start.size() else run.sim.cities_alive()
		out.append(str(cities_at_wave_start[w] - end))
	return out


func state_hash() -> int:
	return run.sim.state_hash()


func dispose() -> void:
	if is_instance_valid(run):
		run.free()


## Re-runs `seed_value` for `tick_count` steps from recorded commands and draft picks alone;
## returns the state hash.
static func replay(seed_value: int, recorded: Array[FireCommand], tick_count: int,
		recorded_picks: Array[Vector2i] = []) -> int:
	var controller := RunController.new()
	controller.auto_step = false
	controller.start_run(seed_value)
	for c: FireCommand in recorded:
		controller.sim.queue_command(FireCommand.new(c.tick, c.battery, c.target))
	var next := 0
	for t: int in tick_count:
		while next < recorded_picks.size() and recorded_picks[next].x == t:
			var p := recorded_picks[next]
			if p.y == REROLL:
				controller.reroll()
			else:
				controller.pick(p.y)
			next += 1
		controller.advance_ticks(1)
	var h := controller.sim.state_hash()
	controller.free()
	return h

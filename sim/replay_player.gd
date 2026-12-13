class_name ReplayPlayer
extends RefCounted
## v3.4 (D046): plays a ReplayLog back into a fresh BattleSim built from the log's seed. Call
## apply_due() before every sim.step(): it makes the calls the run made at this tick, in their
## original order. A WAVE op also checks the score against the one recorded, so a log from older
## rules (a catalog change) stops cleanly instead of playing nonsense. Pure.

var log: ReplayLog
var index: int = 0
## Set when the sim's score didn't match the log's at a wave start.
var desynced: bool = false


func _init(replay_log: ReplayLog) -> void:
	log = replay_log


func finished() -> bool:
	return desynced or index >= log.size()


## The tick of the next op, or -1 when there is none.
func next_tick() -> int:
	return log.ticks[index] if index < log.size() else -1


func apply_due(sim: BattleSim) -> void:
	while not desynced and index < log.size() and log.ticks[index] <= sim.tick:
		var i := index
		index += 1
		match log.ops[i]:
			ReplayLog.Op.FIRE:
				sim.queue_command(log.fire_at(i))
			ReplayLog.Op.WAVE:
				if sim.score != log.xs[i]:
					desynced = true
					return
				sim.start_directed_wave(log.args[i])
			ReplayLog.Op.DRAFT_OPEN:
				sim.open_draft()
			ReplayLog.Op.PICK:
				sim.pick_draft(log.args[i])
			ReplayLog.Op.REROLL:
				sim.reroll_draft()

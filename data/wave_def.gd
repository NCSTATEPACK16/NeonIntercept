class_name WaveDef
extends Resource
## One wave's plan, produced by WaveDirector from (run_seed, wave, modifiers) (DESIGN §7).
## Spawn ticks are relative to the wave start.

@export var wave: int = 1
@export var run_seed: int = 0
## The full threat budget B(w).
@export var budget: int = 0
## Budget spent on regular enemies (60 % of B(w) on boss waves).
@export var escort_budget: int = 0
## Enemy speed multiplier for this wave (DESIGN §6).
@export var speed_scale: float = 1.0
## The boss for this wave, or null.
var boss: EnemyDef = null
## Index into `spawns` where the final-push salvo starts.
var final_push_start: int = 0
var spawns: Array[SimSpawn] = []


## Threat budget actually spent on regular enemies (bosses excluded).
func spent_budget() -> int:
	var total := 0
	for s: SimSpawn in spawns:
		if not s.def.is_boss():
			total += s.def.threat_cost
	return total


func count_of(kind: EnemyDef.Kind) -> int:
	var n := 0
	for s: SimSpawn in spawns:
		if s.def.kind == kind:
			n += 1
	return n


## Canonical text form: equal plans serialise identically (used by determinism tests).
func serialize() -> String:
	var lines := PackedStringArray(["wave=%d seed=%d budget=%d escort=%d speed=%.4f boss=%s" % [
		wave, run_seed, budget, escort_budget, speed_scale, boss.id if boss != null else &"-"]])
	for s: SimSpawn in spawns:
		lines.append(s.serialize())
	return "\n".join(lines)

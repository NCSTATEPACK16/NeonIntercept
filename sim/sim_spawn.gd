class_name SimSpawn
extends RefCounted
## One scheduled enemy spawn in a wave plan (tick relative to the wave start).

var tick: int = 0
var def: EnemyDef
var x: float = 0.0
var target_kind: SimEnemy.TargetKind = SimEnemy.TargetKind.CITY
var target_index: int = 0
## Per-kind extra: MIRV split line y · Stealth Glider signed lateral control offset (px) ·
## EMP Drone band centre y · Bunker Buster wobble phase (radians). Unused otherwise.
var aux: float = 0.0


func _init(at_tick: int, enemy_def: EnemyDef, spawn_x: float, kind: SimEnemy.TargetKind, index: int,
		extra: float = 0.0) -> void:
	tick = at_tick
	def = enemy_def
	x = spawn_x
	target_kind = kind
	target_index = index
	aux = extra


func serialize() -> String:
	return "%d %s x=%.3f t=%d:%d aux=%.3f" % [tick, def.id, x, target_kind, target_index, aux]

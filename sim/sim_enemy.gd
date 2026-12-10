class_name SimEnemy
extends RefCounted
## An incoming threat. S1 implements the Standard ICBM (straight line to its target point).

enum TargetKind { CITY, BATTERY }

var id: int = 0
var def: EnemyDef
var hp: int = 1
var radius: float = 6.0
var speed: float = 60.0
var pos: Vector2 = Vector2.ZERO
var origin: Vector2 = Vector2.ZERO
var target_kind: TargetKind = TargetKind.CITY
var target_index: int = 0
var target_point: Vector2 = Vector2.ZERO
var alive: bool = true


func _init(enemy_id: int, enemy_def: EnemyDef, start: Vector2, speed_scale: float) -> void:
	id = enemy_id
	def = enemy_def
	hp = enemy_def.hp
	radius = enemy_def.radius
	speed = enemy_def.speed * speed_scale
	pos = start
	origin = start


func heading() -> Vector2:
	return (target_point - pos).normalized()


## Moves one tick. Returns true when the target point is reached.
func advance(dt: float) -> bool:
	var to_target := target_point - pos
	var step := speed * dt
	if to_target.length() <= step:
		pos = target_point
		return true
	pos += to_target.normalized() * step
	return false

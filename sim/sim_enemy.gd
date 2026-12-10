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
## Per-kind extra from the spawn plan (see SimSpawn.aux).
var aux: float = 0.0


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


## Where this enemy will be `ticks` steps from now if nothing hits it.
func predict(ticks: int, dt: float) -> Vector2:
	var to_target := target_point - pos
	var travel := speed * dt * float(maxi(ticks, 0))
	if to_target.length() <= travel:
		return target_point
	return pos + to_target.normalized() * travel


## Steps until this enemy reaches its target (INF when it never will).
func ticks_to_impact(dt: float) -> float:
	if speed <= 0.0:
		return INF
	return pos.distance_to(target_point) / (speed * dt)


## Moves one tick. Returns true when the target point is reached.
func advance(dt: float) -> bool:
	var to_target := target_point - pos
	var step := speed * dt
	if to_target.length() <= step:
		pos = target_point
		return true
	pos += to_target.normalized() * step
	return false

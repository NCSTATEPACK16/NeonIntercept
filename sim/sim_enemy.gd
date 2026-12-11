class_name SimEnemy
extends RefCounted
## An incoming threat. The base class flies a straight line to its target point (Standard ICBM,
## MIRV warhead). Kinds with their own motion extend it (SimMirv, SimBunker, …); BattleSim picks
## the class from EnemyDef.kind.

enum TargetKind { CITY, BATTERY }
## What one update did: still flying, reached its target, split (MIRV), or left without effect.
enum Step { FLYING, IMPACT, SPLIT, GONE }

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
var age_ticks: int = 0
## Cryo Shells: ticks of slow left, and the motion multiplier while slowed.
var slow_ticks: int = 0
var slow_mult: float = 1.0
## Overwatch Radar: always shown (Stealth Gliders stay visible).
var revealed: bool = false
## Cached def.is_boss(): the collision loop branches on it for every enemy, every tick.
var is_boss: bool = false


func _init(enemy_id: int, enemy_def: EnemyDef, start: Vector2, speed_scale: float) -> void:
	id = enemy_id
	def = enemy_def
	is_boss = enemy_def.is_boss()
	hp = enemy_def.hp
	radius = enemy_def.radius
	speed = enemy_def.speed * speed_scale
	pos = start
	origin = start


## Called once after the target is set, before the first update.
func setup() -> void:
	pass


func heading() -> Vector2:
	return (target_point - pos).normalized()


## One fixed step of behaviour.
func update(_sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	return Step.IMPACT if advance(dt) else Step.FLYING


## Moves one tick in a straight line. Returns true when the target point is reached.
func advance(dt: float) -> bool:
	var to_target := target_point - pos
	var step := speed * dt
	if to_target.length() <= step:
		pos = target_point
		return true
	pos += to_target.normalized() * step
	return false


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


## Where to aim relative to `pos` (bosses: the part to break next).
func aim_offset() -> Vector2:
	return Vector2.ZERO


func is_slowed() -> bool:
	return slow_ticks > 0


## True after it has taken damage but survived (Bunker Buster cracked plates).
func is_damaged() -> bool:
	return hp < def.hp


## Extra mutable state for BattleSim.state_hash().
func hash_parts() -> Array:
	return []

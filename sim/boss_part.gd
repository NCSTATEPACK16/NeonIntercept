class_name BossPart
extends RefCounted
## One damageable piece of a boss (Lancer plate, Carrier pod, a core, the Mothership bay). Each
## explosion instance damages a given part at most once.

var name: StringName = &""
## Centre relative to the boss position.
var offset: Vector2 = Vector2.ZERO
var radius: float = 10.0
var hp: int = 1
var max_hp: int = 1
var points: int = 0
## Destroying the core destroys the boss.
var is_core: bool = false


func _init(part_name: StringName = &"", at: Vector2 = Vector2.ZERO, part_radius: float = 10.0, part_hp: int = 1,
		part_points: int = 0, core: bool = false) -> void:
	name = part_name
	offset = at
	radius = part_radius
	hp = part_hp
	max_hp = part_hp
	points = part_points
	is_core = core


func is_broken() -> bool:
	return hp <= 0

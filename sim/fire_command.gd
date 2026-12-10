class_name FireCommand
extends RefCounted
## A player (or bot) shot request, applied by BattleSim at `tick`.

const AUTO := -1

var tick: int = 0
## Battery index 0..2, or AUTO.
var battery: int = AUTO
var target: Vector2 = Vector2.ZERO


func _init(at_tick: int = 0, battery_index: int = AUTO, aim: Vector2 = Vector2.ZERO) -> void:
	tick = at_tick
	battery = battery_index
	target = aim

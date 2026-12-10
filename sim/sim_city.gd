class_name SimCity
extends RefCounted
## One of the six defended cities.

var index: int = 0
var x: float = 0.0
var alive: bool = true
## Seed for the city's procedural skyline (drawn by the view).
var skyline_seed: int = 0


func _init(city_index: int = 0, city_x: float = 0.0, seed_value: int = 0) -> void:
	index = city_index
	x = city_x
	skyline_seed = seed_value


func target_point() -> Vector2:
	return Vector2(x, Catalog.CITY_BASE_Y)

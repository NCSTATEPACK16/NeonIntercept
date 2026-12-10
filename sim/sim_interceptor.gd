class_name SimInterceptor
extends RefCounted
## A player projectile. Flies a straight line (or a quadratic Bézier for Twin-Rail) and arrives
## exactly at `target` after `flight_ticks` steps.

var id: int = 0
var family_id: int = 0
var battery: int = 0
var start: Vector2 = Vector2.ZERO
var control: Vector2 = Vector2.ZERO
var target: Vector2 = Vector2.ZERO
var curved: bool = false
var flight_ticks: int = 1
var elapsed_ticks: int = 0
var pos: Vector2 = Vector2.ZERO


func progress() -> float:
	return float(elapsed_ticks) / float(flight_ticks)


func position_at(u: float) -> Vector2:
	if not curved:
		return start.lerp(target, u)
	var a := start.lerp(control, u)
	var b := control.lerp(target, u)
	return a.lerp(b, u)


## Advances one tick. Returns true on arrival.
func advance() -> bool:
	elapsed_ticks += 1
	pos = position_at(minf(progress(), 1.0))
	return elapsed_ticks >= flight_ticks

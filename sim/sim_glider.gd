class_name SimGlider
extends SimEnemy
## Stealth Glider (DESIGN §6): glides along a quadratic Bézier from its spawn point to a city, at
## constant speed. The control point sits at the chord's midpoint pushed sideways by aux px (the
## sign flips if that would leave the playfield). Radar cycle: visible 1.4 s / hidden 1.0 s, with a
## shimmer in the last 0.2 s of hiding. Hidden only affects drawing: it is ALWAYS collidable.

var control: Vector2 = Vector2.ZERO
## Bézier parameter, 0 at spawn and 1 at the target.
var u: float = 0.0


func setup() -> void:
	var mid := origin.lerp(target_point, 0.5)
	if mid.x + aux < Catalog.SPAWN_X_MIN or mid.x + aux > Catalog.SPAWN_X_MAX:
		aux = -aux
	control = mid + Vector2(aux, 0.0)


func point_at(t: float) -> Vector2:
	var a := origin.lerp(control, t)
	var b := control.lerp(target_point, t)
	return a.lerp(b, t)


func tangent_at(t: float) -> Vector2:
	return 2.0 * (1.0 - t) * (control - origin) + 2.0 * t * (target_point - control)


func heading() -> Vector2:
	return tangent_at(u).normalized()


## Parameter after one tick from `t` (constant speed along the curve).
func _next_u(t: float, dt: float) -> float:
	var d := tangent_at(t).length()
	if d <= 0.0001:
		return 1.0
	return minf(1.0, t + speed * dt / d)


func update(_sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	u = _next_u(u, dt)
	pos = point_at(u)
	return Step.IMPACT if u >= 1.0 else Step.FLYING


func predict(ticks: int, dt: float) -> Vector2:
	var t := u
	for _i: int in maxi(ticks, 0):
		t = _next_u(t, dt)
		if t >= 1.0:
			break
	return point_at(t)


func ticks_to_impact(dt: float) -> float:
	var t := u
	var n := 0
	while t < 1.0 and n < 100_000:
		t = _next_u(t, dt)
		n += 1
	return float(n)


static func cycle_ticks() -> int:
	return roundi((Catalog.STEALTH_VISIBLE_SECONDS + Catalog.STEALTH_HIDDEN_SECONDS) / BattleSim.DT)


static func visible_at_age(age: int) -> bool:
	return age % cycle_ticks() < roundi(Catalog.STEALTH_VISIBLE_SECONDS / BattleSim.DT)


static func shimmer_at_age(age: int) -> bool:
	if visible_at_age(age):
		return false
	return age % cycle_ticks() >= cycle_ticks() - roundi(Catalog.STEALTH_SHIMMER_SECONDS / BattleSim.DT)


## Drawn normally (on radar).
func is_visible() -> bool:
	return revealed or visible_at_age(age_ticks)


## Hidden but about to reappear: the view draws only a faint shimmer.
func is_shimmering() -> bool:
	return not revealed and shimmer_at_age(age_ticks)


func hash_parts() -> Array:
	return [u, control]

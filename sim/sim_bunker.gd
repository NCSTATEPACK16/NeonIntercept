class_name SimBunker
extends SimEnemy
## Bunker Buster (DESIGN §6): hp 2, flies straight with a slow ±6 px sideways wobble (phase = aux).
## `track` is the point on the straight line; `pos` adds the wobble.

var track: Vector2 = Vector2.ZERO


func setup() -> void:
	track = pos


func heading() -> Vector2:
	return (target_point - track).normalized()


func update(_sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	var to_target := target_point - track
	var step := speed * dt
	if to_target.length() <= step:
		track = target_point
		pos = target_point
		return Step.IMPACT
	track += to_target.normalized() * step
	pos = track + wobble(age_ticks, dt)
	return Step.FLYING


func wobble(at_age: int, dt: float) -> Vector2:
	var phase := aux + TAU * float(at_age) * dt / Catalog.BUNKER_WOBBLE_PERIOD
	return heading().orthogonal() * sin(phase) * Catalog.BUNKER_WOBBLE_AMPLITUDE


func predict(ticks: int, dt: float) -> Vector2:
	var to_target := target_point - track
	var travel := speed * dt * float(maxi(ticks, 0))
	if to_target.length() <= travel:
		return target_point
	return track + to_target.normalized() * travel + wobble(age_ticks + ticks, dt)


func ticks_to_impact(dt: float) -> float:
	return track.distance_to(target_point) / (speed * dt) if speed > 0.0 else INF


func hash_parts() -> Array:
	return [track]

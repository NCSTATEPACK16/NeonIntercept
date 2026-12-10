class_name SimDrone
extends SimEnemy
## EMP Drone (DESIGN §6): enters from a side inside the EMP band, cruises across with a sine
## zig-zag around its band line (aux), and dives at the first live, non-disabled battery it lines
## up with (|dx| < 24). Reaching the silo disables it for 6 s and consumes the drone. With no target
## it leaves by the far side.

var diving: bool = false
## +1 moving right, -1 moving left.
var direction: float = 1.0
var band_y: float = 0.0
var dive_speed: float = 0.0
var cruise_x: float = 0.0


func setup() -> void:
	band_y = aux
	direction = 1.0 if pos.x < Catalog.FIELD_SIZE.x * 0.5 else -1.0
	cruise_x = pos.x
	dive_speed = Catalog.DRONE_DIVE_SPEED * speed / def.speed
	pos = Vector2(cruise_x, _zigzag_y(0))
	origin = pos
	target_point = pos + Vector2(direction, 0.0)


func _zigzag_y(age: int) -> float:
	var phase := TAU * float(age) * BattleSim.DT / Catalog.DRONE_ZIGZAG_PERIOD
	return band_y + sin(phase) * Catalog.DRONE_ZIGZAG_AMPLITUDE


func heading() -> Vector2:
	if diving:
		return (target_point - pos).normalized()
	return Vector2(direction, 0.0)


## A battery the drone may dive at: not offline and not already EMP-disabled.
static func is_valid_target(b: SimBattery) -> bool:
	return not b.offline and not b.is_emp_disabled()


func update(sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	if diving:
		var to_target := target_point - pos
		var step := dive_speed * dt
		if to_target.length() <= step:
			pos = target_point
			return Step.IMPACT
		pos += to_target.normalized() * step
		return Step.FLYING
	cruise_x += direction * speed * dt
	pos = Vector2(cruise_x, _zigzag_y(age_ticks))
	for b: SimBattery in sim.batteries:
		if is_valid_target(b) and absf(b.x() - pos.x) < Catalog.DRONE_ALIGN_DX:
			diving = true
			target_kind = TargetKind.BATTERY
			target_index = b.index
			target_point = b.launch_point()
			return Step.FLYING
	var far := Catalog.FIELD_SIZE.x + Catalog.DRONE_EDGE_MARGIN
	if (direction > 0.0 and pos.x > far) or (direction < 0.0 and pos.x < -Catalog.DRONE_EDGE_MARGIN):
		return Step.GONE
	return Step.FLYING


func predict(ticks: int, dt: float) -> Vector2:
	if diving:
		var to_target := target_point - pos
		var travel := dive_speed * dt * float(maxi(ticks, 0))
		return target_point if to_target.length() <= travel else pos + to_target.normalized() * travel
	return Vector2(cruise_x + direction * speed * dt * float(ticks), _zigzag_y(age_ticks + ticks))


## While cruising: time to line up with the next battery ahead plus the dive (INF if none ahead).
func ticks_to_impact(dt: float) -> float:
	if diving:
		return pos.distance_to(target_point) / (dive_speed * dt)
	var best := INF
	for x: float in Catalog.BATTERY_XS:
		var dx := (x - pos.x) * direction
		if dx >= 0.0:
			best = minf(best, dx / (speed * dt) + (Catalog.LAUNCH_Y - pos.y) / (dive_speed * dt))
	return best


func hash_parts() -> Array:
	return [diving, direction, cruise_x, band_y]

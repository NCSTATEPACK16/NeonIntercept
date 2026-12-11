class_name SimExplosion
extends RefCounted
## One explosion instance (DESIGN §5): own id, family, damage and hit set. Damages each enemy at
## most once over its whole life, including a lingering Plasma cloud.

var id: int = 0
var family_id: int = 0
var owner_battery: int = -1
var pos: Vector2 = Vector2.ZERO
var max_radius: float = 0.0
var grow: float = 0.0
var hold: float = 0.0
var fade: float = 0.0
var damage: int = 0
var score_mult: float = 1.0
## False for enemy impact blasts, which are visual only.
var harmful: bool = true
var age_ticks: int = 0
var radius_now: float = 0.0
var hit_set: Dictionary = {}
## Sim tick at which a scheduled explosion goes off (Cluster Flak bomblets).
var due_tick: int = 0
## Cluster Flak bomblet, thrown from the blast at parent_pos (the view draws the link).
var bomblet: bool = false
var parent_pos: Vector2 = Vector2.ZERO
## Chain-Lightning: 0 for a blast, n for an arc of the n-th jump.
var arc_generation: int = 0
## EMP Hardening: the burst of a destroyed drone (the view tints it).
var drone_burst: bool = false


func age_seconds(dt: float) -> float:
	return float(age_ticks) * dt


func lifetime() -> float:
	return grow + hold + fade


func is_finished(dt: float) -> bool:
	return age_seconds(dt) >= lifetime()


func advance(dt: float) -> void:
	age_ticks += 1
	radius_now = radius_at(age_seconds(dt), max_radius, grow, hold, fade)


func touches(point: Vector2, other_radius: float) -> bool:
	return radius_now > 0.0 and point.distance_to(pos) <= radius_now + other_radius


## r(t) = R·easeOutCubic(t/grow) during grow, R during hold, R·(1−easeInQuad(f)) during fade.
static func radius_at(t: float, r_max: float, t_grow: float, t_hold: float, t_fade: float) -> float:
	if t <= 0.0:
		return 0.0
	if t < t_grow:
		var u := t / t_grow
		return r_max * (1.0 - pow(1.0 - u, 3.0))
	if t <= t_grow + t_hold:
		return r_max
	var f := (t - t_grow - t_hold) / t_fade
	if f >= 1.0:
		return 0.0
	return r_max * (1.0 - f * f)

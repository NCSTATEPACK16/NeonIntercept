class_name SimLancer
extends SimBoss
## Siege Lancer, the W5 mini-boss (DESIGN §6): descends from the top centre at 18 px/s and holds at
## y≈420. Plates break in order: the front plate, then both flanks; the core is immune until every
## plate is gone. At its hold line it charges a beam for 6.0 s at a seeded living city; ANY damage
## resets the charge; a completed charge destroys that city and a new charge starts.

const FRONT := 0
const FLANK_LEFT := 1
const FLANK_RIGHT := 2
const CORE := 3

var holding: bool = false
## Ticks charged so far (0 = just started or reset); -1 = not charging.
var charge_ticks: int = -1
var target_city: int = -1
var beams_fired: int = 0


func build_parts() -> void:
	add_part(BossPart.new(&"front", Catalog.LANCER_FRONT_OFFSET, Catalog.LANCER_PLATE_RADIUS,
		Catalog.LANCER_FRONT_HP, Catalog.LANCER_PLATE_POINTS))
	add_part(BossPart.new(&"flank_l", Vector2(-Catalog.LANCER_FLANK_OFFSET.x, Catalog.LANCER_FLANK_OFFSET.y),
		Catalog.LANCER_PLATE_RADIUS, Catalog.LANCER_FLANK_HP, Catalog.LANCER_PLATE_POINTS))
	add_part(BossPart.new(&"flank_r", Catalog.LANCER_FLANK_OFFSET, Catalog.LANCER_PLATE_RADIUS,
		Catalog.LANCER_FLANK_HP, Catalog.LANCER_PLATE_POINTS))
	add_part(BossPart.new(&"core", Vector2.ZERO, def.radius, def.hp, def.points, true))


func plates_standing() -> int:
	var n := 0
	for p: BossPart in parts:
		if not p.is_core and not p.is_broken():
			n += 1
	return n


func is_vulnerable(index: int) -> bool:
	if parts[index].is_broken():
		return false
	match index:
		FRONT:
			return true
		FLANK_LEFT, FLANK_RIGHT:
			return parts[FRONT].is_broken()
	return plates_standing() == 0


func is_charging() -> bool:
	return charge_ticks >= 0


func charge_fraction() -> float:
	return clampf(float(charge_ticks) / float(charge_total_ticks()), 0.0, 1.0) if is_charging() else 0.0


static func charge_total_ticks() -> int:
	return roundi(Catalog.LANCER_CHARGE_SECONDS / BattleSim.DT)


## Where the beam leaves the lance (its tip).
func tip() -> Vector2:
	return pos + Catalog.LANCER_TIP_OFFSET


func heading() -> Vector2:
	return Vector2.DOWN


func update(sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	if not holding:
		pos.y += speed * dt
		if pos.y >= Catalog.LANCER_HOLD_Y:
			pos.y = Catalog.LANCER_HOLD_Y
			holding = true
			_start_charge(sim)
		return Step.FLYING
	if not is_charging():
		_start_charge(sim)
		return Step.FLYING
	charge_ticks += 1
	if charge_ticks >= charge_total_ticks():
		beams_fired += 1
		var city := target_city
		var e := sim.emit_event(SimEvent.Type.LANCER_BEAM, sim.cities[city].target_point())
		e.enemy_id = id
		e.city = city
		sim.strike_city(city)
		charge_ticks = -1
		target_city = -1
		_start_charge(sim)
	return Step.FLYING


func _start_charge(sim: BattleSim) -> void:
	var living: Array[int] = []
	for c: SimCity in sim.cities:
		if c.alive:
			living.append(c.index)
	if living.is_empty():
		return
	target_city = living[sim.rng.randi_range(0, living.size() - 1)]
	charge_ticks = 0
	var e := sim.emit_event(SimEvent.Type.LANCER_CHARGE_START, sim.cities[target_city].target_point())
	e.enemy_id = id
	e.city = target_city


## Any damage resets the charge (same target).
func on_damaged(_sim: BattleSim, _part_index: int) -> void:
	if is_charging():
		charge_ticks = 0


func predict(ticks: int, dt: float) -> Vector2:
	if holding:
		return pos
	return Vector2(pos.x, minf(Catalog.LANCER_HOLD_Y, pos.y + speed * dt * float(ticks)))


## While charging: ticks until the beam fires (so a bot treats it as an incoming threat).
func ticks_to_impact(_dt: float) -> float:
	if is_charging():
		return float(charge_total_ticks() - charge_ticks)
	return INF


func hash_parts() -> Array:
	var out := super.hash_parts()
	out.append_array([holding, charge_ticks, target_city, beams_fired])
	return out

class_name SimCarrier
extends SimBoss
## Orbital Carrier, the W15 boss (DESIGN §6): descends to y≈90, then crosses the top and bounces at
## the edges. Three pods (hp 2) shield the core (hp 6) until all are destroyed. Every 4–6 s it
## launches 1 MIRV or 2 EMP Drones. The core kill is the finale.

var entering: bool = true
var direction: float = 1.0
## Ticks until the next launch; -1 until the first one is scheduled.
var launch_ticks: int = -1
var launches: int = 0


func build_parts() -> void:
	for x: float in Catalog.CARRIER_POD_XS:
		add_part(BossPart.new(&"pod", Vector2(x, Catalog.CARRIER_POD_Y), Catalog.CARRIER_POD_RADIUS,
			Catalog.CARRIER_POD_HP, Catalog.CARRIER_POD_POINTS))
	add_part(BossPart.new(&"core", Vector2.ZERO, Catalog.CARRIER_CORE_RADIUS, def.hp, def.points, true))


func setup() -> void:
	super.setup()
	direction = 1.0 if aux >= 0.0 else -1.0


func pods_alive() -> int:
	var n := 0
	for p: BossPart in parts:
		if not p.is_core and not p.is_broken():
			n += 1
	return n


## The core is shielded while any pod stands.
func is_shielded() -> bool:
	return pods_alive() > 0


func is_vulnerable(index: int) -> bool:
	var p := parts[index]
	if p.is_broken():
		return false
	return not p.is_core or not is_shielded()


func heading() -> Vector2:
	return Vector2.DOWN if entering else Vector2(direction, 0.0)


func update(sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	if entering:
		pos.y += Catalog.BOSS_ENTRY_SPEED * dt
		if pos.y >= Catalog.CARRIER_Y:
			pos.y = Catalog.CARRIER_Y
			entering = false
		return Step.FLYING
	pos.x += direction * speed * dt
	var lo := Catalog.CARRIER_HALF_WIDTH
	var hi := Catalog.FIELD_SIZE.x - Catalog.CARRIER_HALF_WIDTH
	if pos.x < lo:
		pos.x = lo + (lo - pos.x)
		direction = 1.0
	elif pos.x > hi:
		pos.x = hi - (pos.x - hi)
		direction = -1.0
	if launch_ticks < 0:
		launch_ticks = next_launch_delay(sim)
	launch_ticks -= 1
	if launch_ticks <= 0:
		if sim.rng.randf() < Catalog.CARRIER_MIRV_CHANCE:
			sim.launch_minions(self, Catalog.mirv(), 1)
		else:
			sim.launch_minions(self, Catalog.emp_drone(), Catalog.CARRIER_DRONES_PER_LAUNCH)
		launches += 1
		launch_ticks = next_launch_delay(sim)
	return Step.FLYING


static func next_launch_delay(sim: BattleSim) -> int:
	return sim.rng.randi_range(roundi(Catalog.CARRIER_LAUNCH_MIN / BattleSim.DT), roundi(Catalog.CARRIER_LAUNCH_MAX / BattleSim.DT))


func predict(ticks: int, dt: float) -> Vector2:
	if entering:
		return Vector2(pos.x, minf(Catalog.CARRIER_Y, pos.y + Catalog.BOSS_ENTRY_SPEED * dt * float(ticks)))
	var x := pos.x + direction * speed * dt * float(ticks)
	var lo := Catalog.CARRIER_HALF_WIDTH
	var hi := Catalog.FIELD_SIZE.x - Catalog.CARRIER_HALF_WIDTH
	if x > hi:
		x = hi - (x - hi)
	elif x < lo:
		x = lo + (lo - x)
	return Vector2(x, pos.y)


func on_defeated(sim: BattleSim) -> void:
	var e := sim.emit_event(SimEvent.Type.FINALE, pos)
	e.enemy_id = id


func hash_parts() -> Array:
	var out := super.hash_parts()
	out.append_array([entering, direction, launch_ticks, launches])
	return out

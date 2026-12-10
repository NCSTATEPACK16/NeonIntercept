class_name SimMothership
extends SimBoss
## Swarm Mothership, the W10 mini-boss (DESIGN §6): descends to y≈140, then crosses the top and
## bounces at the edges. Bay cycle: closed 3.4 s, open 1.6 s; as the bay opens it launches 3 EMP
## Drones or 2 Stealth Gliders, alternating. Its core (the bay) takes damage only while open.

var entering: bool = true
var direction: float = 1.0
## Ticks into the current bay cycle (closed first, then open); -1 until it reaches its line.
var cycle_tick: int = -1
var bay_open: bool = false
var launches: int = 0


func build_parts() -> void:
	add_part(BossPart.new(&"bay", Catalog.MOTHERSHIP_BAY_OFFSET, def.radius, def.hp, def.points, true))


func setup() -> void:
	super.setup()
	direction = 1.0 if aux >= 0.0 else -1.0


func is_vulnerable(index: int) -> bool:
	return bay_open and not parts[index].is_broken()


static func closed_ticks() -> int:
	return roundi(Catalog.MOTHERSHIP_BAY_CLOSED_SECONDS / BattleSim.DT)


static func open_ticks() -> int:
	return roundi(Catalog.MOTHERSHIP_BAY_OPEN_SECONDS / BattleSim.DT)


## 0 closed … 1 fully open (for the iris animation).
func bay_open_fraction() -> float:
	if cycle_tick < 0:
		return 0.0
	var ramp := float(Catalog.MOTHERSHIP_IRIS_TICKS)
	if bay_open:
		var into := float(cycle_tick - closed_ticks())
		var left := float(closed_ticks() + open_ticks() - cycle_tick)
		return clampf(minf(into, left) / ramp, 0.0, 1.0)
	return 0.0


## Will the bay be open `ticks` from now?
func open_at(ticks: int) -> bool:
	if cycle_tick < 0:
		return false
	var t := (cycle_tick + ticks) % (closed_ticks() + open_ticks())
	return t >= closed_ticks()


func damageable_in(ticks: int) -> bool:
	return not parts[0].is_broken() and open_at(ticks) and open_at(ticks + Catalog.MOTHERSHIP_IRIS_TICKS)


func heading() -> Vector2:
	return Vector2.DOWN if entering else Vector2(direction, 0.0)


func update(sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	if entering:
		pos.y += Catalog.BOSS_ENTRY_SPEED * dt
		if pos.y >= Catalog.MOTHERSHIP_Y:
			pos.y = Catalog.MOTHERSHIP_Y
			entering = false
			cycle_tick = 0
		return Step.FLYING
	pos.x += direction * speed * dt
	var lo := Catalog.MOTHERSHIP_HALF_WIDTH
	var hi := Catalog.FIELD_SIZE.x - Catalog.MOTHERSHIP_HALF_WIDTH
	if pos.x < lo:
		pos.x = lo + (lo - pos.x)
		direction = 1.0
	elif pos.x > hi:
		pos.x = hi - (pos.x - hi)
		direction = -1.0
	cycle_tick += 1
	if cycle_tick == closed_ticks():
		bay_open = true
		var opened := sim.emit_event(SimEvent.Type.BAY_OPEN, part_pos(parts[0]))
		opened.enemy_id = id
		if launches % 2 == 0:
			sim.launch_minions(self, Catalog.emp_drone(), Catalog.MOTHERSHIP_DRONES_PER_LAUNCH)
		else:
			sim.launch_minions(self, Catalog.stealth(), Catalog.MOTHERSHIP_GLIDERS_PER_LAUNCH)
		launches += 1
	elif cycle_tick >= closed_ticks() + open_ticks():
		bay_open = false
		cycle_tick = 0
		var closed := sim.emit_event(SimEvent.Type.BAY_CLOSE, part_pos(parts[0]))
		closed.enemy_id = id
	return Step.FLYING


func predict(ticks: int, dt: float) -> Vector2:
	if entering:
		return Vector2(pos.x, minf(Catalog.MOTHERSHIP_Y, pos.y + Catalog.BOSS_ENTRY_SPEED * dt * float(ticks)))
	var x := pos.x + direction * speed * dt * float(ticks)
	var lo := Catalog.MOTHERSHIP_HALF_WIDTH
	var hi := Catalog.FIELD_SIZE.x - Catalog.MOTHERSHIP_HALF_WIDTH
	if x > hi:
		x = hi - (x - hi)
	elif x < lo:
		x = lo + (lo - x)
	return Vector2(x, pos.y)


func hash_parts() -> Array:
	var out := super.hash_parts()
	out.append_array([entering, direction, cycle_tick, bay_open, launches])
	return out

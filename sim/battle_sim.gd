class_name BattleSim
extends RefCounted
## The whole battle as pure, deterministic logic (DESIGN §4–§5, D005).
## Fixed 1/60 s step, a sim-owned RNG, a command queue in and an event queue out.
## Same seed + same commands => identical state_hash().
## Tick order: commands → battery timers → spawns → interceptors → enemies → explosions → wave check.

const DT := 1.0 / 60.0
const AUTO := FireCommand.AUTO
## Boss part hit-set keys: -(boss_id × stride + part) − 1, so they never clash with enemy ids.
const BOSS_PART_KEY_STRIDE := 16
## Slack (px) on the collision box pre-test so float rounding never rejects a real touch.
const BOX_EPSILON := 0.01

var run_seed: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var tick: int = 0
var wave: int = 0
var wave_active: bool = false
var game_over: bool = false
var score: int = 0
var shots_fired: int = 0
var stats: RunStats = RunStats.new()
## The most recent wave tally (null before the first wave clears).
var last_tally: WaveTally = null
## No city destroyed and no battery knocked offline so far this wave.
var wave_perfect: bool = true
## Everything the player's upgrades change (DESIGN §9). Systems read only this aggregate.
var mods: Modifiers = Modifiers.new()
## This run's upgrade draft, seeded by the run seed.
var draft: Draft

var weapons: Array[WeaponDef] = []
var icbm_def: EnemyDef
var mirv_child_def: EnemyDef
var batteries: Array[SimBattery] = []
var cities: Array[SimCity] = []
var enemies: Array[SimEnemy] = []
var interceptors: Array[SimInterceptor] = []
var explosions: Array[SimExplosion] = []
## Explosions waiting to go off (Cluster Flak bomblets), in creation order.
var scheduled: Array[SimExplosion] = []
## Auto-CIWS: ticks until each turret mount may fire again.
var turret_cooldowns: Array[int] = []

var _commands: Array[FireCommand] = []
var _events: Array[SimEvent] = []
var _spawns: Array[SimSpawn] = []
var _wave_start_tick: int = 0
## Ticks since the last boss-wave resupply (DESIGN §4).
var _resupply_ticks: int = 0
var _next_id: int = 1
## Enemies created during the enemy update (MIRV warheads); they join after it, so they don't move
## on the tick they appear.
var _pending_enemies: Array[SimEnemy] = []
var _ex: PackedFloat32Array = PackedFloat32Array()
var _ey: PackedFloat32Array = PackedFloat32Array()
var _er: PackedFloat32Array = PackedFloat32Array()
var _eboss: PackedByteArray = PackedByteArray()
## family_id -> kills so far (combo counter); family_id -> true once it has damaged something.
var _family_kills: Dictionary = {}
var _family_hit: Dictionary = {}
## Chain-Lightning: arcs waiting to jump this tick, and family_id -> {enemy_id: true} for every enemy
## any instance of that family has damaged this wave (arcs only jump to enemies the family hasn't hit).
var _arc_queue: Array[ArcRequest] = []
var _family_enemy_hits: Dictionary = {}


## One pending chain-lightning jump: from a kill at `from`, out of the explosion that made it.
class ArcRequest:
	var from: Vector2
	var source: SimExplosion
	var generation: int = 1


func _init(seed_value: int = 1) -> void:
	run_seed = seed_value
	rng.seed = seed_value
	weapons = Catalog.weapons()
	icbm_def = Catalog.icbm()
	mirv_child_def = Catalog.mirv_child()
	for i: int in weapons.size():
		batteries.append(SimBattery.new(i, weapons[i]))
	draft = Draft.new(seed_value)
	for i: int in Catalog.CITY_XS.size():
		cities.append(SimCity.new(i, Catalog.CITY_XS[i], rng.randi()))
	for _i: int in Catalog.CIWS_MOUNT_XS.size():
		turret_cooldowns.append(0)


# ---------------------------------------------------------------- commands in

func queue_command(command: FireCommand) -> void:
	var at := _commands.size()
	while at > 0 and _commands[at - 1].tick > command.tick:
		at -= 1
	_commands.insert(at, command)


## Queues a shot for the current tick. battery is 0..2 (armed) or AUTO.
func fire(target: Vector2, battery: int = AUTO) -> void:
	queue_command(FireCommand.new(tick, battery, target))


func pending_commands() -> int:
	return _commands.size()


# ---------------------------------------------------------------- events out

func drain_events() -> Array[SimEvent]:
	var out := _events
	_events = []
	return out


func peek_events() -> Array[SimEvent]:
	return _events


## For entity classes (bosses) that report their own events.
func emit_event(type: SimEvent.Type, at: Vector2 = Vector2.ZERO) -> SimEvent:
	return _emit(type, at)


func _emit(type: SimEvent.Type, at: Vector2 = Vector2.ZERO) -> SimEvent:
	var e := SimEvent.new(type, tick)
	e.pos = at
	_events.append(e)
	return e


# ---------------------------------------------------------------- upgrades (DESIGN §9)

## Adds one stack of `def` to the Modifiers aggregate, refreshes the batteries' effective tuning and
## runs its instant effect (Rebuild City). Returns false when it was already maxed.
func apply_upgrade(def: UpgradeDef) -> bool:
	if not mods.add(def):
		return false
	refresh_weapons()
	for enemy: SimEnemy in enemies:
		enemy.revealed = mods.radar
	for _i: int in Modifiers.instant(def, Draft.REBUILD_KEY):
		rebuild_city()
	var e := _emit(SimEvent.Type.UPGRADE_APPLIED)
	e.value = mods.stack_list.size()
	return true


## Every battery's tuning = its base WeaponDef with the Modifiers applied. Ammo changes show at the
## next wave start (rearm).
func refresh_weapons() -> void:
	for b: SimBattery in batteries:
		b.def = mods.effective_weapon(weapons[b.index])


## Restores the lowest-index destroyed city. Returns its index, or -1 when none is down.
func rebuild_city() -> int:
	for c: SimCity in cities:
		if not c.alive:
			c.alive = true
			c.rebuilt_tick = tick
			var e := _emit(SimEvent.Type.CITY_REBUILT, c.target_point())
			e.city = c.index
			return c.index
	return -1


func cities_down() -> int:
	return cities.size() - cities_alive()


## Opens the next draft (after the tally).
func open_draft() -> Array[UpgradeDef]:
	return draft.offer(mods, cities_down())


func reroll_draft() -> Array[UpgradeDef]:
	return draft.reroll(mods, cities_down())


## Takes card `index` from the current offer and applies it. Returns the card (null if invalid).
func pick_draft(index: int) -> UpgradeDef:
	var pick := draft.take(index)
	if pick != null:
		apply_upgrade(pick)
	return pick


# ---------------------------------------------------------------- waves

## Starts a wave with an explicit spawn plan (ticks relative to now). Batteries are rebuilt and
## reloaded (DESIGN §4: offline lasts the rest of the wave).
func start_wave(wave_number: int, plan: Array[SimSpawn]) -> void:
	wave = wave_number
	wave_active = true
	_wave_start_tick = tick
	_spawns = plan.duplicate()
	_spawns.sort_custom(func(a: SimSpawn, b: SimSpawn) -> bool: return a.tick < b.tick)
	wave_perfect = true
	_family_kills.clear()
	_family_hit.clear()
	_resupply_ticks = 0
	for b: SimBattery in batteries:
		b.rearm()
	for c: SimCity in cities:
		c.shield = mods.shield_hits_add if c.alive else 0
	for k: int in turret_cooldowns.size():
		turret_cooldowns[k] = 0
	_family_enemy_hits.clear()
	var e := _emit(SimEvent.Type.WAVE_START)
	e.value = wave_number


## Starts a wave from a WaveDirector plan.
func start_wave_def(def: WaveDef) -> void:
	start_wave(def.wave, def.spawns)


## Starts wave `wave_number` as the WaveDirector plans it for this run's seed.
func start_directed_wave(wave_number: int, mods: Modifiers = null) -> void:
	start_wave_def(WaveDirector.build(run_seed, wave_number, mods))


func spawns_remaining() -> int:
	return _spawns.size()


func spawn_enemy(def: EnemyDef, x: float, kind: SimEnemy.TargetKind, target_index: int, aux: float = 0.0) -> SimEnemy:
	var y := Catalog.BOSS_SPAWN_Y if def.is_boss() else Catalog.SPAWN_Y
	var enemy := spawn_enemy_at(def, Vector2(x, y), kind, target_index, aux)
	enemies.append(enemy)
	return enemy


## Creates an enemy at `start` aimed at a target, emits ENEMY_SPAWNED, and returns it. The caller
## adds it to `enemies` (or `_pending_enemies` during the enemy update).
func spawn_enemy_at(def: EnemyDef, start: Vector2, kind: SimEnemy.TargetKind, target_index: int,
		aux: float = 0.0) -> SimEnemy:
	var enemy := _make_enemy(def, start)
	enemy.aux = aux
	enemy.revealed = mods.radar
	enemy.target_kind = kind
	enemy.target_index = target_index
	if target_index >= 0:
		enemy.target_point = target_point_of(kind, target_index)
	enemy.setup()
	var e := _emit(SimEvent.Type.ENEMY_SPAWNED, enemy.pos)
	e.enemy_id = enemy.id
	e.value = def.kind
	return enemy


func _make_enemy(def: EnemyDef, start: Vector2) -> SimEnemy:
	var scale := Catalog.enemy_speed_scale(wave)
	if def.is_boss():
		var boss := _make_boss(def, start)
		boss.hp_scale = Catalog.boss_hp_scale(wave)
		return boss
	match def.kind:
		EnemyDef.Kind.MIRV:
			return SimMirv.new(_take_id(), def, start, scale)
		EnemyDef.Kind.BUNKER:
			return SimBunker.new(_take_id(), def, start, scale)
		EnemyDef.Kind.STEALTH:
			return SimGlider.new(_take_id(), def, start, scale)
		EnemyDef.Kind.EMP_DRONE:
			return SimDrone.new(_take_id(), def, start, scale)
	return SimEnemy.new(_take_id(), def, start, scale)


## Boss speeds are fixed (DESIGN §6); only their HP scales, in endless.
func _make_boss(def: EnemyDef, start: Vector2) -> SimBoss:
	match def.kind:
		EnemyDef.Kind.CARRIER:
			return SimCarrier.new(_take_id(), def, start, 1.0)
		EnemyDef.Kind.LANCER:
			return SimLancer.new(_take_id(), def, start, 1.0)
		EnemyDef.Kind.MOTHERSHIP:
			return SimMothership.new(_take_id(), def, start, 1.0)
	return SimBoss.new(_take_id(), def, start, 1.0)


## A boss releases `count` enemies of `def` (MIRVs aim and split as usual; drones drop into the
## EMP band either side of it and fly outwards). They join after this tick's enemy update.
func launch_minions(boss: SimBoss, def: EnemyDef, count: int) -> void:
	for k: int in count:
		var plan := WaveDirector.spawn_for(rng, 0, def)
		var side := -1.0 if k % 2 == 0 else 1.0
		var at := boss.pos
		if def.kind == EnemyDef.Kind.EMP_DRONE:
			at = Vector2(boss.pos.x + side * Catalog.LAUNCH_SIDE_OFFSET, plan.aux)
		var minion := spawn_enemy_at(def, at, plan.target_kind, plan.target_index, plan.aux)
		var drone := minion as SimDrone
		if drone != null:
			drone.direction = side if count > 1 else (1.0 if boss.pos.x < Catalog.FIELD_SIZE.x * 0.5 else -1.0)
			drone.target_point = drone.pos + Vector2(drone.direction, 0.0)
		_pending_enemies.append(minion)
	var e := _emit(SimEvent.Type.BOSS_LAUNCH, boss.pos)
	e.enemy_id = boss.id
	e.value = count


func target_point_of(kind: SimEnemy.TargetKind, index: int) -> Vector2:
	if kind == SimEnemy.TargetKind.CITY:
		return cities[index].target_point()
	return batteries[index].launch_point()


# ---------------------------------------------------------------- queries

func cities_alive() -> int:
	var n := 0
	for c: SimCity in cities:
		if c.alive:
			n += 1
	return n


func find_enemy(enemy_id: int) -> SimEnemy:
	for e: SimEnemy in enemies:
		if e.id == enemy_id:
			return e
	return null


## AUTO rule (DESIGN §2): nearest ready battery by |dx|, tie → more ammo, tie → lower index.
## Returns -1 when no battery is ready.
func auto_battery(target: Vector2) -> int:
	var best := -1
	for b: SimBattery in batteries:
		if not b.is_ready():
			continue
		if best < 0:
			best = b.index
			continue
		var cur := batteries[best]
		var d_new := absf(b.x() - target.x)
		var d_cur := absf(cur.x() - target.x)
		if d_new < d_cur or (is_equal_approx(d_new, d_cur) and b.ammo > cur.ammo):
			best = b.index
	return best


## The battery a shot would use: the armed one when ready, otherwise AUTO.
func choose_battery(target: Vector2, armed: int = AUTO) -> int:
	if armed >= 0 and armed < batteries.size() and batteries[armed].is_ready():
		return armed
	return auto_battery(target)


func cooldown_ticks_for(battery: int) -> int:
	return roundi(batteries[battery].def.cooldown / DT)


func apply_emp(battery: int) -> void:
	if mods.emp_immune:
		var blocked := _emit(SimEvent.Type.EMP_BLOCKED, batteries[battery].launch_point())
		blocked.battery = battery
		return
	batteries[battery].emp_ticks = roundi(Catalog.EMP_DISABLE_SECONDS / DT)
	var e := _emit(SimEvent.Type.BATTERY_EMP, batteries[battery].launch_point())
	e.battery = battery


func set_battery_offline(battery: int) -> void:
	var b := batteries[battery]
	if b.offline:
		return
	b.offline = true
	b.ammo = 0
	wave_perfect = false
	var e := _emit(SimEvent.Type.BATTERY_OFFLINE, b.launch_point())
	e.battery = battery


# ---------------------------------------------------------------- stepping

func run_ticks(count: int) -> void:
	for _i: int in count:
		step()


func step() -> void:
	_apply_commands()
	for b: SimBattery in batteries:
		b.tick_timers()
	_resupply()
	_spawn_due()
	_advance_interceptors()
	_advance_enemies()
	_advance_turrets()
	_advance_explosions()
	_resolve_arcs()
	_check_wave_clear()
	tick += 1


## Boss waves (DESIGN §4): while a boss lives, every online battery regains one round
## (Twin-Rail: one salvo) every BOSS_RESUPPLY_SECONDS, up to its per-wave load.
func _resupply() -> void:
	if not wave_active or not _boss_alive():
		_resupply_ticks = 0
		return
	_resupply_ticks += 1
	if _resupply_ticks < roundi(Catalog.BOSS_RESUPPLY_SECONDS / DT):
		return
	_resupply_ticks = 0
	for b: SimBattery in batteries:
		if not b.offline and b.ammo < b.def.ammo:
			b.ammo += 1
			var e := _emit(SimEvent.Type.RESUPPLY)
			e.battery = b.index


func _boss_alive() -> bool:
	for e: SimEnemy in enemies:
		if e.def.is_boss() and e.hp > 0:
			return true
	return false


func _apply_commands() -> void:
	while not _commands.is_empty() and _commands[0].tick <= tick:
		var command: FireCommand = _commands.pop_front()
		if not game_over:
			_fire(command)


func _fire(command: FireCommand) -> void:
	var target := Vector2(clampf(command.target.x, 0.0, Catalog.FIELD_SIZE.x),
		clampf(command.target.y, 0.0, Catalog.AIM_FLOOR_Y))
	var index := choose_battery(target, command.battery)
	if index < 0:
		var dry := _emit(SimEvent.Type.DRY_FIRE, target)
		dry.battery = command.battery
		return
	var b := batteries[index]
	b.ammo -= 1
	b.cooldown_ticks = cooldown_ticks_for(index)
	shots_fired += 1
	stats.shots += 1
	var family := _take_id()
	var start := b.launch_point()
	var distance := start.distance_to(target)
	var flight := maxi(1, roundi(distance / b.def.speed / DT))
	if b.def.warheads <= 1:
		interceptors.append(_make_interceptor(family, index, start, target, flight, false, Vector2.ZERO))
	else:
		# Twin-Rail: mirrored Béziers at ±launch angle; an odd count adds a straight middle warhead
		# (Overcharge: 3). Every warhead has the same flight time, so they converge in one tick.
		var chord := target - start
		var along := chord * (b.def.rail_ctrl_offset / tan(deg_to_rad(b.def.rail_launch_angle_deg)))
		var perp := chord.orthogonal() * b.def.rail_ctrl_offset
		for side: float in rail_sides(b.def.warheads):
			var curved := not is_zero_approx(side)
			interceptors.append(_make_interceptor(family, index, start, target, flight, curved,
				start + along + perp * side))
	var e := _emit(SimEvent.Type.FIRED, target)
	e.battery = index
	e.family_id = family
	e.value = b.def.warheads
	e.flag = command.battery >= 0 and command.battery != index


## Side factors for n converging warheads: +1 … −1 evenly (2 → [1, −1], 3 → [1, 0, −1]).
static func rail_sides(n: int) -> Array[float]:
	var out: Array[float] = []
	for k: int in n:
		out.append(1.0 - 2.0 * float(k) / float(maxi(n - 1, 1)))
	return out


func _make_interceptor(family: int, battery: int, start: Vector2, target: Vector2, flight: int,
		curved: bool, control: Vector2) -> SimInterceptor:
	var it := SimInterceptor.new()
	it.id = _take_id()
	it.family_id = family
	it.battery = battery
	it.start = start
	it.pos = start
	it.target = target
	it.flight_ticks = flight
	it.curved = curved
	it.control = control
	return it


func _spawn_due() -> void:
	while not _spawns.is_empty() and _wave_start_tick + _spawns[0].tick <= tick:
		var s: SimSpawn = _spawns.pop_front()
		spawn_enemy(s.def, s.x, s.target_kind, s.target_index, s.aux)


func _advance_interceptors() -> void:
	var i := 0
	while i < interceptors.size():
		var it := interceptors[i]
		if it.advance():
			interceptors.remove_at(i)
			detonate(it, it.target)
		elif mods.fuze_radius > 0.0 and _fuze_trips(it.pos):
			interceptors.remove_at(i)
			var fuzed := _emit(SimEvent.Type.FUZED, it.pos)
			fuzed.battery = it.battery
			fuzed.family_id = it.family_id
			detonate(it, it.pos)
		else:
			i += 1


## Proximity Fuzes (DESIGN §9): an enemy (or an unbroken boss part) within fuze_radius.
func _fuze_trips(at: Vector2) -> bool:
	for enemy: SimEnemy in enemies:
		var boss := enemy as SimBoss
		if boss == null:
			if enemy.pos.distance_to(at) <= mods.fuze_radius:
				return true
			continue
		for part: BossPart in boss.parts:
			if not part.is_broken() and boss.part_pos(part).distance_to(at) <= mods.fuze_radius:
				return true
	return false

## An interceptor's warhead goes off at `at`: its blast, then the upgrade effects that hang off a
## detonation (Cluster Flak bomblets, Cryo Shells).
func detonate(it: SimInterceptor, at: Vector2) -> SimExplosion:
	var b := batteries[it.battery]
	var x := add_explosion(at, b.def.blast_radius, b.def.grow, b.def.hold, b.def.fade, b.def.damage,
		it.family_id, it.battery, b.def.kill_score_mult)
	if b.def.kind == WeaponDef.Kind.FLAK and mods.cluster_bomblets > 0:
		_schedule_bomblets(x, b.def)
	if mods.cryo_seconds > 0.0:
		_apply_cryo(at, b.def.blast_radius)
	return x


## Cluster Flak (DESIGN §9): bomblets of radius × frac on a ring around the blast, a moment later,
## in the parent's family (combo).
func _schedule_bomblets(parent: SimExplosion, w: WeaponDef) -> void:
	var delay := maxi(1, roundi(mods.cluster_delay / DT))
	for k: int in mods.cluster_bomblets:
		var ang := -PI * 0.5 + TAU * float(k) / float(mods.cluster_bomblets)
		var x := _new_explosion(parent.pos + Vector2.from_angle(ang) * mods.cluster_ring,
			w.blast_radius * mods.cluster_radius_frac, w.grow, w.hold, w.fade, w.damage, parent.family_id,
			parent.owner_battery, parent.score_mult, true)
		x.due_tick = tick + delay
		x.parent_pos = parent.pos
		x.bomblet = true
		scheduled.append(x)


## Cryo Shells (DESIGN §9): every non-boss enemy within cryo_radius_mult × the blast radius is
## slowed by cryo_slow for cryo_seconds (a fresh hit restarts the timer).
func _apply_cryo(at: Vector2, blast_radius: float) -> void:
	var reach := blast_radius * mods.cryo_radius_mult
	var count := 0
	for enemy: SimEnemy in enemies:
		if enemy.def.is_boss() or enemy.pos.distance_to(at) > reach:
			continue
		enemy.slow_ticks = roundi(mods.cryo_seconds / DT)
		enemy.slow_mult = 1.0 - mods.cryo_slow
		count += 1
	if count > 0:
		var e := _emit(SimEvent.Type.CRYO, at)
		e.value = count


## Creates an explosion instance now. Public so tests and later systems (arcs, bomblets) share it.
func add_explosion(at: Vector2, radius: float, grow: float, hold: float, fade: float, damage: int,
		family: int, owner: int, score_mult: float, harmful: bool = true) -> SimExplosion:
	return _activate(_new_explosion(at, radius, grow, hold, fade, damage, family, owner, score_mult, harmful))


func _new_explosion(at: Vector2, radius: float, grow: float, hold: float, fade: float, damage: int,
		family: int, owner: int, score_mult: float, harmful: bool) -> SimExplosion:
	var x := SimExplosion.new()
	x.id = _take_id()
	x.family_id = family if family > 0 else x.id
	x.owner_battery = owner
	x.pos = at
	x.max_radius = radius
	x.grow = grow
	x.hold = hold
	x.fade = fade
	x.damage = damage
	x.score_mult = score_mult
	x.harmful = harmful
	return x


func _activate(x: SimExplosion) -> SimExplosion:
	explosions.append(x)
	var e := _emit(SimEvent.Type.EXPLOSION, x.pos)
	e.explosion_id = x.id
	e.family_id = x.family_id
	e.battery = x.owner_battery
	e.flag = x.harmful
	return x


func _advance_enemies() -> void:
	var i := 0
	while i < enemies.size():
		var enemy := enemies[i]
		var dt := DT
		if enemy.slow_ticks > 0:
			enemy.slow_ticks -= 1
			dt = DT * enemy.slow_mult
		var result := enemy.update(self, dt)
		if result == SimEnemy.Step.FLYING:
			i += 1
			continue
		enemies.remove_at(i)
		enemy.alive = false
		match result:
			SimEnemy.Step.IMPACT:
				_impact(enemy)
			SimEnemy.Step.SPLIT:
				_split(enemy)
			SimEnemy.Step.GONE:
				var gone := _emit(SimEvent.Type.ENEMY_EXITED, enemy.pos)
				gone.enemy_id = enemy.id
	if not _pending_enemies.is_empty():
		enemies.append_array(_pending_enemies)
		_pending_enemies.clear()


## MIRV split (DESIGN §6): 3 warheads from the split point to 3 distinct targets whose headings
## differ pairwise by more than MIRV_MIN_DIVERGENCE_DEG.
func _split(parent: SimEnemy) -> void:
	var picks := mirv_targets(parent.pos)
	for t: Vector2i in picks:
		var child := spawn_enemy_at(mirv_child_def, parent.pos, t.x as SimEnemy.TargetKind, t.y)
		_pending_enemies.append(child)
	var e := _emit(SimEvent.Type.MIRV_SPLIT, parent.pos)
	e.enemy_id = parent.id
	e.value = picks.size()


## Up to MIRV_CHILDREN distinct targets (x = TargetKind, y = index) in seeded random order, each
## heading at least MIRV_MIN_DIVERGENCE_DEG away from the ones already chosen.
func mirv_targets(from: Vector2) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	for c: SimCity in cities:
		all.append(Vector2i(SimEnemy.TargetKind.CITY, c.index))
	for b: SimBattery in batteries:
		all.append(Vector2i(SimEnemy.TargetKind.BATTERY, b.index))
	for k: int in range(all.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var tmp := all[k]
		all[k] = all[j]
		all[j] = tmp
	var picks: Array[Vector2i] = []
	var headings: Array[float] = []
	var min_gap := deg_to_rad(Catalog.MIRV_MIN_DIVERGENCE_DEG)
	for t: Vector2i in all:
		var ang := (target_point_of(t.x as SimEnemy.TargetKind, t.y) - from).angle()
		var ok := true
		for h: float in headings:
			if absf(angle_difference(h, ang)) <= min_gap:
				ok = false
				break
		if ok:
			picks.append(t)
			headings.append(ang)
			if picks.size() == Catalog.MIRV_CHILDREN:
				break
	return picks


func _impact(enemy: SimEnemy) -> void:
	if enemy.def.kind == EnemyDef.Kind.EMP_DRONE:
		# A drone reaching its silo is consumed and disables it (no blast, no crater).
		var arrived := _emit(SimEvent.Type.DRONE_ARRIVED, enemy.target_point)
		arrived.enemy_id = enemy.id
		arrived.battery = enemy.target_index
		apply_emp(enemy.target_index)
		return
	add_explosion(enemy.target_point, Catalog.IMPACT_RADIUS, Catalog.IMPACT_GROW, Catalog.IMPACT_HOLD,
		Catalog.IMPACT_FADE, 0, 0, -1, 1.0, false)
	var e := _emit(SimEvent.Type.IMPACT, enemy.target_point)
	e.enemy_id = enemy.id
	if enemy.target_kind == SimEnemy.TargetKind.CITY:
		e.city = enemy.target_index
		strike_city(enemy.target_index)
	else:
		e.battery = enemy.target_index
		set_battery_offline(enemy.target_index)


## A warhead or a beam reaches a city: a shield absorbs it (one charge), otherwise the city falls.
func strike_city(index: int) -> void:
	var city := cities[index]
	if not city.alive:
		return
	if city.shield > 0:
		city.shield -= 1
		var absorbed := _emit(SimEvent.Type.SHIELD_ABSORB, city.target_point())
		absorbed.city = city.index
		absorbed.value = city.shield
		return
	city.alive = false
	wave_perfect = false
	var cd := _emit(SimEvent.Type.CITY_DESTROYED, city.target_point())
	cd.city = city.index
	if cities_alive() == 0 and not game_over:
		game_over = true
		wave_active = false
		_emit(SimEvent.Type.GAME_OVER)


func _advance_explosions() -> void:
	var k := 0
	while k < scheduled.size():
		var pending := scheduled[k]
		if tick >= pending.due_tick:
			scheduled.remove_at(k)
			_activate(pending)
		else:
			k += 1
	_index_enemies()
	var i := 0
	while i < explosions.size():
		var x := explosions[i]
		x.advance(DT)
		if x.harmful:
			_collide(x)
		if x.is_finished(DT):
			explosions.remove_at(i)
		else:
			i += 1


## Enemy positions, radii and boss flags as packed arrays, rebuilt once per tick before the blasts
## collide (DESIGN §16: 150 enemies × 40 blasts per tick). _collide keeps them in step with
## `enemies` as it removes kills; enemies are only removed, never added, during that phase.
func _index_enemies() -> void:
	var n := enemies.size()
	_ex.resize(n)
	_ey.resize(n)
	_er.resize(n)
	_eboss.resize(n)
	for k: int in n:
		var e := enemies[k]
		_ex[k] = e.pos.x
		_ey[k] = e.pos.y
		_er[k] = e.radius
		_eboss[k] = 1 if e.is_boss else 0


func _unindex_enemy(k: int) -> void:
	_ex.remove_at(k)
	_ey.remove_at(k)
	_er.remove_at(k)
	_eboss.remove_at(k)


func _collide(x: SimExplosion) -> void:
	# touches() needs radius_now > 0 (enemies and boss parts alike), so a blast that hasn't
	# grown yet can skip the loop. Per enemy, a box test on the packed index rejects before the
	# exact circle test; enemies are visited in array order, so results are unchanged.
	var rn := x.radius_now
	if rn <= 0.0:
		return
	var cx := x.pos.x
	var cy := x.pos.y
	var n := enemies.size()
	var i := 0
	while i < n:
		if _eboss[i] == 1:
			if _collide_boss(x, enemies[i] as SimBoss):
				enemies.remove_at(i)
				_unindex_enemy(i)
			else:
				i += 1
			n = _resync_index()
			continue
		# BOX_EPSILON keeps the box strictly looser than the exact (float32) circle test.
		var reach := rn + _er[i] + BOX_EPSILON
		var dx := _ex[i] - cx
		if dx > reach or dx < -reach:
			i += 1
			continue
		var dy := _ey[i] - cy
		if dy > reach or dy < -reach:
			i += 1
			continue
		var enemy := enemies[i]
		if x.hit_set.has(enemy.id) or not x.touches(enemy.pos, enemy.radius):
			i += 1
			continue
		x.hit_set[enemy.id] = true
		_mark_family_hit(x.family_id, enemy.id)
		enemy.hp -= x.damage
		_note_hit(x)
		var hit := _emit(SimEvent.Type.ENEMY_HIT, enemy.pos)
		hit.enemy_id = enemy.id
		hit.explosion_id = x.id
		hit.family_id = x.family_id
		hit.battery = x.owner_battery
		if enemy.hp <= 0:
			enemy.alive = false
			enemies.remove_at(i)
			_unindex_enemy(i)
			_award_kill(enemy, enemy.def.points, x)
		else:
			i += 1
		n = _resync_index()


## Guards the packed index after anything that might touch `enemies`; returns its size.
func _resync_index() -> int:
	if _ex.size() != enemies.size():
		_index_enemies()
	return enemies.size()


## Damages every vulnerable boss part the blast touches, once per part per instance (DESIGN §5).
## Touching a part while it is immune (shielded core, closed bay, plate out of order) uses up that
## instance's one hit on it, so a lingering blast can't wait out a shield. Vulnerability is decided
## before any damage this tick. Returns true when the core broke (the caller removes the boss).
func _collide_boss(x: SimExplosion, boss: SimBoss) -> bool:
	var vulnerable: Array[bool] = []
	for k: int in boss.parts.size():
		vulnerable.append(boss.is_vulnerable(k))
	var defeated := false
	for k: int in boss.parts.size():
		var part := boss.parts[k]
		if part.is_broken():
			continue
		var key := -(boss.id * BOSS_PART_KEY_STRIDE + k) - 1
		var at := boss.part_pos(part)
		if x.hit_set.has(key) or not x.touches(at, part.radius):
			continue
		x.hit_set[key] = true
		if not vulnerable[k]:
			var deflect := _emit(SimEvent.Type.BOSS_DEFLECT, at)
			deflect.enemy_id = boss.id
			deflect.value = k
			continue
		part.hp = maxi(0, part.hp - x.damage)
		boss.hp = boss.total_hp()
		_note_hit(x)
		var hit := _emit(SimEvent.Type.ENEMY_HIT, at)
		hit.enemy_id = boss.id
		hit.explosion_id = x.id
		hit.family_id = x.family_id
		hit.battery = x.owner_battery
		hit.value = k
		boss.on_damaged(self, k)
		if not part.is_broken():
			continue
		if part.is_core:
			defeated = true
		else:
			var points := _score_points(part.points, x)
			var broke := _emit(SimEvent.Type.BOSS_PLATE_BROKEN, at)
			broke.enemy_id = boss.id
			broke.family_id = x.family_id
			broke.battery = x.owner_battery
			broke.value = k
			broke.points = points
	if defeated:
		boss.alive = false
		_award_kill(boss, boss.core().points, x)
		boss.on_defeated(self)
		var done := _emit(SimEvent.Type.BOSS_DEFEATED, boss.pos)
		done.enemy_id = boss.id
		done.value = boss.def.kind
	return defeated


## Scores a boss part like a kill (combo, multipliers) without an ENEMY_DESTROYED event.
func _score_points(base_points: int, x: SimExplosion) -> int:
	var count := int(_family_kills.get(x.family_id, 0)) + 1
	_family_kills[x.family_id] = count
	var k := mini(count, Catalog.COMBO_CAP)
	var points := roundi(float(base_points) * Catalog.wave_multiplier(wave) * x.score_mult * float(k))
	score += points
	stats.best_combo = maxi(stats.best_combo, k)
	return points


func _note_hit(x: SimExplosion) -> void:
	if x.owner_battery >= 0 and not _family_hit.has(x.family_id):
		_family_hit[x.family_id] = true
		stats.hits += 1


## Scores a kill (DESIGN §8): base × wave multiplier × battery multiplier (Twin-Rail ×1.5) × k,
## where k is this kill's place in its explosion family (capped at ×8). Emits ENEMY_DESTROYED,
## then CLOSE_CALL (+50 × m, no combo) when a non-boss dies low over the cities (D042).
func _award_kill(enemy: SimEnemy, base_points: int, x: SimExplosion) -> int:
	var points := _score_points(base_points, x)
	var k := mini(int(_family_kills[x.family_id]), Catalog.COMBO_CAP)
	stats.kills += 1
	if x.owner_battery >= 0 and x.owner_battery < stats.intercepts_by_battery.size():
		stats.intercepts_by_battery[x.owner_battery] += 1
	var kill := _emit(SimEvent.Type.ENEMY_DESTROYED, enemy.pos)
	kill.enemy_id = enemy.id
	kill.kind = enemy.def.kind
	kill.explosion_id = x.id
	kill.family_id = x.family_id
	kill.battery = x.owner_battery
	kill.points = points
	kill.value = k
	if not enemy.is_boss and enemy.pos.y >= Catalog.CLOSE_CALL_Y:
		var bonus := roundi(float(Catalog.CLOSE_CALL_POINTS) * Catalog.wave_multiplier(wave))
		score += bonus
		stats.close_calls += 1
		var close := _emit(SimEvent.Type.CLOSE_CALL, enemy.pos)
		close.enemy_id = enemy.id
		close.battery = x.owner_battery
		close.family_id = x.family_id
		close.points = bonus
	_on_kill(enemy, x)
	return points


## Upgrade effects that hang off a kill: chain arcs and the EMP-hardened drone burst.
func _on_kill(enemy: SimEnemy, x: SimExplosion) -> void:
	if mods.arcs_add > 0 and x.arc_generation < mods.arc_generations and not enemy.def.is_boss():
		var req := ArcRequest.new()
		req.from = enemy.pos
		req.source = x
		req.generation = x.arc_generation + 1
		_arc_queue.append(req)
	if enemy.def.kind == EnemyDef.Kind.EMP_DRONE and mods.drone_burst_radius > 0.0:
		var burst := add_explosion(enemy.pos, mods.drone_burst_radius, Catalog.DRONE_BURST_GROW,
			Catalog.DRONE_BURST_HOLD, Catalog.DRONE_BURST_FADE, mods.drone_burst_damage, x.family_id,
			x.owner_battery, x.score_mult)
		burst.drone_burst = true


## Chain-Lightning Arcs (DESIGN §9): each queued kill jumps to the arcs_add nearest enemies within
## arc_range that neither the source blast nor this family's arcs have hit, for arc_damage each. An
## arc kill queues one more generation (arcs chain once). Bosses are never arc targets.
func _resolve_arcs() -> void:
	while not _arc_queue.is_empty():
		var req: ArcRequest = _arc_queue.pop_front()
		var src := req.source
		for _k: int in mods.arcs_add:
			var hit_by_family: Dictionary = _family_enemy_hits.get(src.family_id, {})
			var best: SimEnemy = null
			var best_d := mods.arc_range
			for enemy: SimEnemy in enemies:
				if enemy.def.is_boss() or hit_by_family.has(enemy.id):
					continue
				var d := enemy.pos.distance_to(req.from)
				if d <= best_d:
					best_d = d
					best = enemy
			if best == null:
				break
			var arc := _new_explosion(best.pos, 0.0, 0.0, 0.0, 0.0, mods.arc_damage, src.family_id,
				src.owner_battery, src.score_mult, true)
			arc.arc_generation = req.generation
			var e := _emit(SimEvent.Type.ARC, best.pos)
			e.from_pos = req.from
			e.enemy_id = best.id
			e.family_id = src.family_id
			e.value = req.generation
			direct_hit(best, arc)


## Damages one enemy outside the blast collision (arcs, CIWS): emits ENEMY_HIT, and on a kill removes
## it and scores it through `x`. Returns true on a kill.
func direct_hit(enemy: SimEnemy, x: SimExplosion) -> bool:
	x.hit_set[enemy.id] = true
	_mark_family_hit(x.family_id, enemy.id)
	enemy.hp -= x.damage
	_note_hit(x)
	var hit := _emit(SimEvent.Type.ENEMY_HIT, enemy.pos)
	hit.enemy_id = enemy.id
	hit.explosion_id = x.id
	hit.family_id = x.family_id
	hit.battery = x.owner_battery
	if enemy.hp > 0:
		return false
	enemy.alive = false
	enemies.erase(enemy)
	_award_kill(enemy, enemy.def.points, x)
	return true


func _mark_family_hit(family: int, enemy_id: int) -> void:
	if not _family_enemy_hits.has(family):
		_family_enemy_hits[family] = {}
	var hits: Dictionary = _family_enemy_hits[family]
	hits[enemy_id] = true


## Auto-CIWS (DESIGN §9): each owned turret shoots the nearest non-boss threat below ciws_floor_y
## within ciws_range of its mount, ciws_damage per shot, one shot per ciws_interval.
func _advance_turrets() -> void:
	for k: int in mods.turret_count():
		if turret_cooldowns[k] > 0:
			turret_cooldowns[k] -= 1
		if turret_cooldowns[k] > 0:
			continue
		var mount := turret_mount(k)
		var best: SimEnemy = null
		var best_d := mods.ciws_range
		for enemy: SimEnemy in enemies:
			if enemy.def.is_boss() or enemy.pos.y < mods.ciws_floor_y:
				continue
			var d := enemy.pos.distance_to(mount)
			if d <= best_d:
				best_d = d
				best = enemy
		if best == null:
			continue
		turret_cooldowns[k] = maxi(1, roundi(mods.ciws_interval / DT))
		var shot := _new_explosion(best.pos, 0.0, 0.0, 0.0, 0.0, mods.ciws_damage, 0, -1, 1.0, true)
		shot.family_id = shot.id
		var e := _emit(SimEvent.Type.CIWS_SHOT, best.pos)
		e.from_pos = mount
		e.enemy_id = best.id
		e.value = k
		direct_hit(best, shot)


static func turret_mount(k: int) -> Vector2:
	return Vector2(Catalog.CIWS_MOUNT_XS[k], Catalog.CIWS_MOUNT_Y)


## Adds the wave tally (DESIGN §8) to the score. Called once when a wave clears.
func tally_wave() -> WaveTally:
	var ammo := 0
	for b: SimBattery in batteries:
		ammo += b.ammo
	var t := WaveTally.compute(wave, cities_alive(), ammo, wave_perfect)
	last_tally = t
	score += t.total
	stats.waves_cleared += 1
	stats.tally_points += t.total
	if t.perfect:
		stats.perfect_waves += 1
	var e := _emit(SimEvent.Type.WAVE_TALLY)
	e.value = t.total
	e.points = t.total
	return t


func _check_wave_clear() -> void:
	if wave_active and _spawns.is_empty() and enemies.is_empty() and interceptors.is_empty() and scheduled.is_empty():
		wave_active = false
		var e := _emit(SimEvent.Type.WAVE_CLEAR)
		e.value = wave
		tally_wave()


func _take_id() -> int:
	var id := _next_id
	_next_id += 1
	return id


# ---------------------------------------------------------------- determinism

## Hash over every piece of mutable sim state.
func state_hash() -> int:
	var parts: Array = [tick, wave, wave_active, game_over, score, shots_fired, rng.state, _next_id,
		_commands.size(), _spawns.size(), wave_perfect, _resupply_ticks]
	parts.append_array(stats.hash_parts())
	parts.append_array(mods.hash_parts())
	parts.append_array(draft.hash_parts())
	for b: SimBattery in batteries:
		parts.append_array([b.ammo, b.cooldown_ticks, b.emp_ticks, b.offline])
	for c: SimCity in cities:
		parts.append_array([c.alive, c.skyline_seed, c.shield])
	parts.append_array(turret_cooldowns)
	parts.append(_arc_queue.size())
	for e: SimEnemy in enemies:
		parts.append_array([e.id, e.hp, e.pos, e.speed, e.target_kind, e.target_index, e.aux, e.age_ticks,
			e.slow_ticks])
		parts.append_array(e.hash_parts())
	for it: SimInterceptor in interceptors:
		parts.append_array([it.id, it.family_id, it.battery, it.pos, it.target, it.elapsed_ticks, it.flight_ticks])
	for x: SimExplosion in explosions:
		parts.append_array([x.id, x.family_id, x.pos, x.age_ticks, x.radius_now, x.damage, x.hit_set.keys()])
	for x: SimExplosion in scheduled:
		parts.append_array([x.id, x.pos, x.due_tick])
	return hash(parts)

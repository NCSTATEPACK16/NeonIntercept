class_name WaveDirector
extends RefCounted
## Turns (run_seed, wave, modifiers) into a WaveDef (DESIGN §7). Pure and deterministic: it draws
## only from its own RNG, seeded from the run seed and the wave, so the same inputs always give the
## same spawn list, whatever else the sim has done.
##   Budget B(w) = 8 + 4w (60 % for escorts on boss waves), spent on unlocked enemies by weight with
##   an ICBM floor; salvos of 2–5 with a gap that shrinks from 3.0 s to 1.4 s; the last 20 % of the
##   budget lands as one final-push salvo after a lull.

const SEED_WAVE_STRIDE := 1_000_003
const SEED_SALT := 0x5EED


static func build(run_seed: int, wave: int, _mods: Modifiers = null) -> WaveDef:
	var rng := RandomNumberGenerator.new()
	rng.seed = wave_seed(run_seed, wave)
	var def := WaveDef.new()
	def.wave = wave
	def.run_seed = run_seed
	def.budget = Catalog.wave_budget(wave)
	def.speed_scale = Catalog.enemy_speed_scale(wave)
	def.boss = Catalog.boss_for_wave(wave)
	def.escort_budget = def.budget
	if def.boss != null:
		def.escort_budget = floori(float(def.budget) * Catalog.BOSS_ESCORT_SHARE)
	var bought := buy(rng, wave, def.escort_budget)
	_shuffle(rng, bought)
	_schedule(rng, def, bought)
	return def


static func wave_seed(run_seed: int, wave: int) -> int:
	return (run_seed * SEED_WAVE_STRIDE + wave * 7919) ^ SEED_SALT


## Enemies unlocked by `wave` that the director may buy.
static func unlocked(wave: int) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	for d: EnemyDef in Catalog.threat_roster():
		if d.threat_cost > 0 and d.unlock_wave <= wave:
			out.append(d)
	return out


static func icbm_share(wave: int) -> float:
	return Catalog.ICBM_SHARE_EARLY if wave <= Catalog.ICBM_SHARE_EARLY_LAST_WAVE else Catalog.ICBM_SHARE_LATE


## Spends `budget` exactly: an ICBM floor first, then weighted picks among affordable unlocked enemies.
static func buy(rng: RandomNumberGenerator, wave: int, budget: int) -> Array[EnemyDef]:
	var roster := unlocked(wave)
	var icbm: EnemyDef = roster[0]
	var out: Array[EnemyDef] = []
	var floor_count := ceili(float(budget) * icbm_share(wave))
	for _i: int in floor_count:
		out.append(icbm)
	var left := budget - floor_count
	while left > 0:
		var total := 0.0
		for d: EnemyDef in roster:
			if d.threat_cost <= left:
				total += d.mix_weight
		var roll := rng.randf() * total
		var pick: EnemyDef = icbm
		for d: EnemyDef in roster:
			if d.threat_cost > left:
				continue
			roll -= d.mix_weight
			if roll <= 0.0:
				pick = d
				break
		out.append(pick)
		left -= pick.threat_cost
	return out


static func _shuffle(rng: RandomNumberGenerator, items: Array[EnemyDef]) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := items[i]
		items[i] = items[j]
		items[j] = tmp


static func _schedule(rng: RandomNumberGenerator, def: WaveDef, bought: Array[EnemyDef]) -> void:
	var dt := BattleSim.DT
	var at := roundi(Catalog.FIRST_SALVO_DELAY / dt)
	if def.boss != null:
		def.spawns.append(spawn_for(rng, at, def.boss))
	# The final push takes enemies from the end until it holds ≥ 20 % of the escort budget.
	var push_cost := ceili(float(def.escort_budget) * Catalog.FINAL_PUSH_SHARE)
	var split := bought.size()
	var cost := 0
	while split > 0 and cost < push_cost:
		split -= 1
		cost += bought[split].threat_cost
	var gap := roundi(Catalog.salvo_gap(def.wave) / dt)
	var spread := roundi(Catalog.SALVO_SPREAD_SECONDS / dt)
	var i := 0
	while i < split:
		var salvo := mini(rng.randi_range(Catalog.SALVO_MIN, Catalog.SALVO_MAX), split - i)
		for k: int in salvo:
			def.spawns.append(spawn_for(rng, at + k * spread, bought[i + k]))
		i += salvo
		at += gap + salvo * spread
	if split > 0:
		at += roundi(Catalog.FINAL_PUSH_LULL_SECONDS / dt)
	def.final_push_start = def.spawns.size()
	var push_spread := roundi(Catalog.FINAL_PUSH_SPREAD_SECONDS / dt)
	for k: int in bought.size() - split:
		def.spawns.append(spawn_for(rng, at + k * push_spread, bought[split + k]))


## One spawn with its entry point, target and per-kind extra (see SimSpawn.aux).
static func spawn_for(rng: RandomNumberGenerator, at_tick: int, d: EnemyDef) -> SimSpawn:
	if d.is_boss():
		# Bosses enter at the top centre; aux picks the first sideways direction.
		return SimSpawn.new(at_tick, d, Catalog.FIELD_SIZE.x * 0.5, SimEnemy.TargetKind.CITY, -1,
			1.0 if rng.randf() < 0.5 else -1.0)
	var x := rng.randf_range(Catalog.SPAWN_X_MIN, Catalog.SPAWN_X_MAX)
	var target_kind := SimEnemy.TargetKind.CITY
	var target_index := 0
	if rng.randf() < d.city_target_chance:
		target_index = rng.randi_range(0, Catalog.CITY_XS.size() - 1)
	else:
		target_kind = SimEnemy.TargetKind.BATTERY
		target_index = rng.randi_range(0, 2)
	var aux := 0.0
	match d.kind:
		EnemyDef.Kind.MIRV:
			aux = Catalog.MIRV_SPLIT_Y + rng.randf_range(-Catalog.MIRV_SPLIT_JITTER, Catalog.MIRV_SPLIT_JITTER)
		EnemyDef.Kind.STEALTH:
			var offset := rng.randf_range(Catalog.STEALTH_CTRL_MIN, Catalog.STEALTH_CTRL_MAX) * Catalog.FIELD_SIZE.x
			aux = offset if rng.randf() < 0.5 else -offset
		EnemyDef.Kind.EMP_DRONE:
			var from_left := rng.randf() < 0.5
			x = -Catalog.DRONE_EDGE_MARGIN if from_left else Catalog.FIELD_SIZE.x + Catalog.DRONE_EDGE_MARGIN
			aux = rng.randf_range(Catalog.DRONE_BAND_TOP + Catalog.DRONE_ZIGZAG_AMPLITUDE,
				Catalog.DRONE_BAND_BOTTOM - Catalog.DRONE_ZIGZAG_AMPLITUDE)
			target_kind = SimEnemy.TargetKind.BATTERY
			target_index = -1
		EnemyDef.Kind.BUNKER:
			aux = rng.randf_range(0.0, TAU)
	return SimSpawn.new(at_tick, d, x, target_kind, target_index, aux)

class_name BasicSpawner
extends RefCounted
## S1 stand-in for the WaveDirector (S2): spends B(w) on Standard ICBMs in salvos of 2–5, with the
## salvo gap from DESIGN §7. Pure and deterministic: it only draws from the RNG it is given.


static func build(rng: RandomNumberGenerator, wave: int, icbm: EnemyDef, dt: float) -> Array[SimSpawn]:
	var out: Array[SimSpawn] = []
	@warning_ignore("integer_division")
	var remaining := Catalog.wave_budget(wave) / icbm.threat_cost
	var gap_ticks := roundi(Catalog.salvo_gap(wave) / dt)
	var spread_ticks := roundi(Catalog.SALVO_SPREAD_SECONDS / dt)
	var at := roundi(Catalog.FIRST_SALVO_DELAY / dt)
	while remaining > 0:
		var salvo := mini(rng.randi_range(Catalog.SALVO_MIN, Catalog.SALVO_MAX), remaining)
		for i: int in salvo:
			out.append(random_spawn(rng, at + i * spread_ticks, icbm))
		remaining -= salvo
		at += gap_ticks + salvo * spread_ticks
	return out


static func random_spawn(rng: RandomNumberGenerator, at_tick: int, def: EnemyDef) -> SimSpawn:
	var x := rng.randf_range(Catalog.SPAWN_X_MIN, Catalog.SPAWN_X_MAX)
	if rng.randf() < def.city_target_chance:
		return SimSpawn.new(at_tick, def, x, SimEnemy.TargetKind.CITY, rng.randi_range(0, Catalog.CITY_XS.size() - 1))
	return SimSpawn.new(at_tick, def, x, SimEnemy.TargetKind.BATTERY, rng.randi_range(0, 2))

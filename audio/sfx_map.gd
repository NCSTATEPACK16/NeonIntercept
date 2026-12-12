class_name SfxMap
extends RefCounted
## Pure SFX rules (DESIGN §12): which sounds a sim event makes, and the radar ping tempo.
## Kept apart from SfxDirector (a Node) so tests and tools use them without the scene graph.

## Radar ping interval (s): RADAR_SLOW with no threat close, RADAR_FAST when one is about to land;
## TENSION_RATE multiplies it at ≤ 2 cities. A threat counts as "close" at ≤ RADAR_HORIZON s out.
const RADAR_SLOW := 2.4
const RADAR_FAST := 0.6
const RADAR_HORIZON := 6.0
const TENSION_RATE := 0.6
## v3 close call (D042) reuses the top combo arpeggio step (k = 8 → take 6).
const CLOSE_CALL_TAKE := 6

## The SFX for one event: [id, variant] pairs (variant -1 = random take).
static func sounds_for(e: SimEvent, s: BattleSim) -> Array[Array]:
	var out: Array[Array] = []
	match e.type:
		SimEvent.Type.FIRED:
			if s != null and e.battery >= 0:
				match s.batteries[e.battery].def.kind:
					WeaponDef.Kind.FLAK:
						out.append([&"launch_flak", -1])
					WeaponDef.Kind.PLASMA:
						out.append([&"launch_plasma", -1])
					WeaponDef.Kind.RAIL:
						out.append([&"launch_rail", -1])
		SimEvent.Type.DRY_FIRE:
			out.append([&"dry_click", -1])
		SimEvent.Type.EXPLOSION:
			var big := false
			if s != null and e.battery >= 0:
				big = s.batteries[e.battery].def.kind == WeaponDef.Kind.PLASMA
			out.append([&"blast_big" if big else &"blast_small", -1])
		SimEvent.Type.CITY_DESTROYED:
			out.append([&"city_hit", -1])
		SimEvent.Type.BATTERY_EMP:
			out.append([&"emp_crackle", -1])
		SimEvent.Type.CIWS_SHOT:
			out.append([&"ciws_laser", -1])
		SimEvent.Type.MIRV_SPLIT:
			out.append([&"mirv_split", -1])
		SimEvent.Type.SHIELD_ABSORB, SimEvent.Type.EMP_BLOCKED:
			out.append([&"shield_absorb", -1])
		SimEvent.Type.ENEMY_DESTROYED:
			if e.value >= 2:
				out.append([&"combo_k", clampi(e.value, 2, 8) - 2])
		SimEvent.Type.CLOSE_CALL:
			out.append([&"combo_k", CLOSE_CALL_TAKE])
		SimEvent.Type.LANCER_CHARGE_START:
			out.append([&"lancer_charge", -1])
		SimEvent.Type.LANCER_BEAM:
			out.append([&"lancer_beam", -1])
		SimEvent.Type.BOSS_PLATE_BROKEN:
			out.append([&"plate_break", -1])
		SimEvent.Type.BAY_OPEN:
			out.append([&"bay_open", -1])
		SimEvent.Type.BOSS_DEFEATED:
			out.append([&"blast_big", -1])
	return out


## Seconds between radar pings for a nearest time-to-impact `tti` (s) and cities left.
static func radar_interval(tti: float, cities: int) -> float:
	var near := 1.0 - clampf(tti / RADAR_HORIZON, 0.0, 1.0)
	var interval := lerpf(RADAR_SLOW, RADAR_FAST, near)
	if cities <= Catalog.TENSION_CITIES:
		interval *= TENSION_RATE
	return interval


## The soonest any threat reaches its target (s), INF with none.
static func nearest_impact(s: BattleSim) -> float:
	var best := INF
	for e: SimEnemy in s.enemies:
		if e.def.is_boss():
			continue
		best = minf(best, e.ticks_to_impact(BattleSim.DT) * BattleSim.DT)
	return best

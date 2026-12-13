class_name Catalog
extends RefCounted
## Every gameplay number, mirrored from docs/DESIGN.md. Gameplay code reads from here only.

# ---------------------------------------------------------------- layout (DESIGN §3)
const FIELD_SIZE := Vector2(1440.0, 1080.0)
const SKY_BOTTOM_Y := 960.0
const SPAWN_Y := -20.0
const SPAWN_X_MIN := 40.0
const SPAWN_X_MAX := 1400.0
const LAUNCH_Y := 950.0
const CITY_BASE_Y := 975.0
const GROUND_Y := 1080.0
## Lowest point an interceptor may be aimed at (just above the silos).
const AIM_FLOOR_Y := 930.0
const CITY_XS: Array[float] = [300.0, 420.0, 540.0, 900.0, 1020.0, 1140.0]
## Silo centres: Flak, Plasma, Rail.
const BATTERY_XS: Array[float] = [140.0, 720.0, 1300.0]
const CITY_HALF_WIDTH := 46.0
const SILO_HALF_WIDTH := 44.0
## Silo tap target (arms the battery): ≥ 88 logical px wide and tall (DESIGN §1).
const SILO_TAP_HALF_WIDTH := 64.0
const SILO_TAP_TOP_Y := 900.0

# ---------------------------------------------------------------- batteries (DESIGN §4)
const EMP_DISABLE_SECONDS := 6.0
## Boss waves: every online battery regains one round this often while the boss lives.
const BOSS_RESUPPLY_SECONDS := 4.0
const RAIL_LAUNCH_ANGLE_DEG := 14.0
const RAIL_CTRL_OFFSET := 0.18

# ---------------------------------------------------------------- impacts (DESIGN §6)
const IMPACT_RADIUS := 48.0
const IMPACT_GROW := 0.15
const IMPACT_HOLD := 0.10
const IMPACT_FADE := 0.45

# ---------------------------------------------------------------- waves (DESIGN §6/§7)
## Enemy speed ×(2.6 + 0.10·(wave−1)), capped ×6.0 for endless (DESIGN §6, D029).
const SPEED_SCALE_BASE := 2.6
const SPEED_SCALE_PER_WAVE := 0.10
const SPEED_SCALE_CAP := 6.0
## Wave budget B(w) = 14 + 10w (DESIGN §7, D030).
const BUDGET_BASE := 14
const BUDGET_PER_WAVE := 10
const SALVO_MIN := 2
const SALVO_MAX := 5
const SALVO_GAP_FIRST := 3.0
const SALVO_GAP_LAST := 1.4
const RUN_WAVES := 15
const WAVE_INTRO_SECONDS := 1.5
const FIRST_SALVO_DELAY := 0.5
const SALVO_SPREAD_SECONDS := 0.35
const WAVE_CLEAR_SECONDS := 1.0
const TALLY_SECONDS := 2.0
const RETRY_DELAY_SECONDS := 1.0
## V2.1 attract mode (title screen): the directed waves the demo cycles through, the bot that plays
## them, and the pause after a demo wave clears or falls before the next one starts.
const ATTRACT_WAVES: Array[int] = [4, 7, 5, 11, 9, 13]
const ATTRACT_SKILL := &"ace"
const ATTRACT_RESTART_SECONDS := 2.0
## v3.4 (D046): every ATTRACT_REPLAY_EVERY-th attract plays the saved best run for up to
## ATTRACT_REPLAY_SECONDS of sim time, fast-forwarding ATTRACT_IDLE_SPEED× through empty skies.
const ATTRACT_REPLAY_EVERY := 3
const ATTRACT_REPLAY_SECONDS := 75.0
const ATTRACT_IDLE_SPEED := 4.0
## Boss waves spend this share of B(w) on escorts (DESIGN §7).
const BOSS_ESCORT_SHARE := 0.6
## Minimum share of the escort budget spent on Standard ICBMs: waves 2–4 (DESIGN §7) / later waves.
const ICBM_SHARE_EARLY := 0.5
const ICBM_SHARE_EARLY_LAST_WAVE := 4
const ICBM_SHARE_LATE := 0.3
## The last 20 % of the budget lands as one final-push salvo after a lull of at least 2 s.
const FINAL_PUSH_SHARE := 0.2
const FINAL_PUSH_LULL_SECONDS := 2.0
const FINAL_PUSH_SPREAD_SECONDS := 0.25
## Boss slots on the 15-wave pattern (wave mod 15): 5 Lancer, 10 Mothership, 0 Carrier.
const BOSS_CYCLE := 15
const LANCER_SLOT := 5
const MOTHERSHIP_SLOT := 10
const CARRIER_SLOT := 0

# ---------------------------------------------------------------- game feel (DESIGN §10, §14)
## Shake: offset = SHAKE_OFFSET · trauma² · noise, rotation ±SHAKE_ROTATION_DEG · trauma².
const SHAKE_OFFSET := 26.0
const SHAKE_ROTATION_DEG := 1.2
const TRAUMA_DECAY := 1.6
## For this long after a hit the shake leans along the impact direction.
const SHAKE_BIAS_SECONDS := 0.12
const SHAKE_NOISE_HZ := 18.0
const TRAUMA_CITY_HIT := 0.55
const TRAUMA_BATTERY_HIT := 0.35
const TRAUMA_EMP := 0.25
const TRAUMA_BUNKER_KILL := 0.2
const TRAUMA_BOSS_PART := 0.4
const TRAUMA_LANCER_BEAM := 0.6
const TRAUMA_MINIBOSS_KILL := 0.7
## Hit-stop (sim paused; VFX keep animating at HITSTOP_VFX_SCALE).
const HITSTOP_CITY_HIT := 0.09
const HITSTOP_BUNKER_KILL := 0.06
const HITSTOP_BOSS_PART := 0.08
const HITSTOP_MINIBOSS_KILL := 0.12
const HITSTOP_COMBO := 0.05
const HITSTOP_COMBO_MIN := 4
const HITSTOP_VFX_SCALE := 0.2
## Slow-mo finale: sim scale for a real-time duration; camera zoom toward the kill.
const FINALE_TIME_SCALE := 0.2
## V2.4 last-kill cam: when a wave clears within KILLCAM_WINDOW s of its last kill, the sim runs at
## KILLCAM_TIME_SCALE for KILLCAM_SECONDS while the camera pushes in KILLCAM_ZOOM toward the kill.
const KILLCAM_WINDOW := 0.6
const KILLCAM_TIME_SCALE := 0.3
const KILLCAM_SECONDS := 0.55
const KILLCAM_ZOOM := 1.12
const FINALE_SECONDS := 1.2
const FINALE_ZOOM := 1.35
## Reduce Motion: shake multiplier (and no camera zoom).
const REDUCE_MOTION_SHAKE := 0.25
## Tension (≤ this many cities): HUD alarm pulse, faster radar ping, music +1.
const TENSION_CITIES := 2

# ---------------------------------------------------------------- music director (DESIGN §12)
## Threat → intensity (0 pad+bass · 1 drums · 2 arp · 3 lead). Crowded = this many live threats;
## near = a threat this many seconds from impact. Boss waves and the finale play intensity 3.
const MUSIC_CROWD_ENEMIES := 10
const MUSIC_NEAR_TTI := 3.0
## A lower intensity must hold this long before the music drops (rises are immediate).
const MUSIC_HOLD_SECONDS := 2.0
## Layer fade time (s) for a full 0 → 1 crossfade.
const MUSIC_FADE_SECONDS := 1.0
## Big explosions and stingers duck the music by MUSIC_DUCK_DB for MUSIC_DUCK_SECONDS, then it
## recovers over MUSIC_DUCK_RELEASE.
const MUSIC_DUCK_DB := -4.0
const MUSIC_DUCK_SECONDS := 0.25
const MUSIC_DUCK_RELEASE := 0.1

# ---------------------------------------------------------------- scoring (DESIGN §8)
const WAVE_MULT_PER_WAVE := 0.1
const COMBO_CAP := 8
const TALLY_CITY_POINTS := 100
const TALLY_AMMO_POINTS := 5
const TALLY_PERFECT_POINTS := 500
## v3 close call (D042): a non-boss kill at y ≥ CLOSE_CALL_Y (the last ~115 px above the city
## bases) scores CLOSE_CALL_POINTS × m on top of the kill, with no combo multiplier.
const CLOSE_CALL_Y := 860.0
const CLOSE_CALL_POINTS := 50

# ---------------------------------------------------------------- enemy specifics (DESIGN §3/§6)
const MIRV_SPLIT_Y := 486.0
const MIRV_SPLIT_JITTER := 43.0
const MIRV_CHILDREN := 3
const MIRV_CHILD_SPEED_MULT := 1.25
## Warhead headings out of a split differ pairwise by more than this (DESIGN §6 "diverging").
const MIRV_MIN_DIVERGENCE_DEG := 6.0
const DRONE_BAND_TOP := 130.0
const DRONE_BAND_BOTTOM := 325.0
const DRONE_ZIGZAG_AMPLITUDE := 40.0
const DRONE_ZIGZAG_PERIOD := 1.6
const DRONE_DIVE_SPEED := 260.0
const DRONE_ALIGN_DX := 24.0
## Drones enter and leave this far outside the playfield's side edges.
const DRONE_EDGE_MARGIN := 20.0
const STEALTH_VISIBLE_SECONDS := 1.4
const STEALTH_HIDDEN_SECONDS := 1.0
const STEALTH_SHIMMER_SECONDS := 0.2
const STEALTH_CTRL_MIN := 0.15
const STEALTH_CTRL_MAX := 0.30
const BUNKER_WOBBLE_AMPLITUDE := 6.0
const BUNKER_WOBBLE_PERIOD := 2.4

# ---------------------------------------------------------------- bosses (DESIGN §6/§7)
## Bosses enter from above the top edge at this speed until they reach their working line.
const BOSS_SPAWN_Y := -90.0
const BOSS_ENTRY_SPEED := 60.0
## Endless: boss part HP ×(1 + 0.5·cycle), cycle = ⌊(wave − 1) / 15⌋.
const BOSS_HP_PER_CYCLE := 0.5
const CARRIER_Y := 90.0
const CARRIER_HALF_WIDTH := 130.0
const CARRIER_POD_XS: Array[float] = [-72.0, 0.0, 72.0]
const CARRIER_POD_Y := 22.0
const CARRIER_POD_RADIUS := 16.0
const CARRIER_POD_HP := 2
const CARRIER_POD_POINTS := 500
const CARRIER_CORE_RADIUS := 24.0
const CARRIER_LAUNCH_MIN := 4.0
const CARRIER_LAUNCH_MAX := 6.0
const CARRIER_MIRV_CHANCE := 0.5
const CARRIER_DRONES_PER_LAUNCH := 2
const LANCER_HOLD_Y := 420.0
const LANCER_FRONT_HP := 3
const LANCER_FLANK_HP := 2
const LANCER_PLATE_POINTS := 300
const LANCER_PLATE_RADIUS := 15.0
const LANCER_FRONT_OFFSET := Vector2(0.0, 44.0)
## The right flank; the left one mirrors it.
const LANCER_FLANK_OFFSET := Vector2(30.0, -4.0)
const LANCER_TIP_OFFSET := Vector2(0.0, 66.0)
const LANCER_CHARGE_SECONDS := 6.0
const MOTHERSHIP_Y := 140.0
const MOTHERSHIP_HALF_WIDTH := 160.0
const MOTHERSHIP_BAY_OFFSET := Vector2(0.0, 18.0)
const MOTHERSHIP_BAY_CLOSED_SECONDS := 3.4
const MOTHERSHIP_BAY_OPEN_SECONDS := 1.6
## Iris open/close animation length (view only).
const MOTHERSHIP_IRIS_TICKS := 12
const MOTHERSHIP_DRONES_PER_LAUNCH := 3
const MOTHERSHIP_GLIDERS_PER_LAUNCH := 2
## Launched drones drop this far either side of the launcher.
const LAUNCH_SIDE_OFFSET := 40.0


# ---------------------------------------------------------------- upgrades & draft (DESIGN §9)
const DRAFT_OFFER_SIZE := 3
## Rarity roll per slot: Common / Uncommon / Rare.
const DRAFT_RARITY_WEIGHTS: Array[float] = [60.0, 30.0, 10.0]
## After this many drafts in a row without a Rare, the next draft's slot 3 is Rare.
const DRAFT_PITY_DRAFTS := 3
## Rebuild City takes slot 1 with this chance when at least DRAFT_REBUILD_SLOT1_MIN_DOWN cities are down.
const DRAFT_REBUILD_SLOT1_CHANCE := 0.5
const DRAFT_REBUILD_SLOT1_MIN_DOWN := 2
const DRAFT_REROLLS_PER_RUN := 1
## Auto-CIWS turret mounts on the ridge (DESIGN §3): the first turret, then the second.
const CIWS_MOUNT_XS: Array[float] = [620.0, 820.0]
const CIWS_MOUNT_Y := 962.0
## EMP Hardening drone burst lifecycle (radius and damage come from the upgrade's params).
const DRONE_BURST_GROW := 0.18
const DRONE_BURST_HOLD := 0.10
const DRONE_BURST_FADE := 0.30

static func weapons() -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	out.append(_weapon(&"flak", "RAPID FLAK", WeaponDef.Kind.FLAK, 1, BATTERY_XS[0], 14, 0.22, 1500.0, 64.0,
		0.25, 0.15, 0.35, 1, 1, 1.0))
	out.append(_weapon(&"plasma", "PLASMA NOVA", WeaponDef.Kind.PLASMA, 2, BATTERY_XS[1], 6, 1.10, 560.0, 118.0,
		0.30, 1.40, 0.40, 2, 1, 1.0))
	var rail := _weapon(&"rail", "TWIN-RAIL", WeaponDef.Kind.RAIL, 3, BATTERY_XS[2], 8, 0.55, 1150.0, 40.0,
		0.18, 0.10, 0.25, 1, 2, 1.5)
	rail.rail_launch_angle_deg = RAIL_LAUNCH_ANGLE_DEG
	rail.rail_ctrl_offset = RAIL_CTRL_OFFSET
	out.append(rail)
	return out


static func icbm() -> EnemyDef:
	return _enemy(&"icbm", "STANDARD ICBM", EnemyDef.Kind.ICBM, 1, 6.0, 60.0, 25, 1, 1, 4.0, 0.7)


## "Any" target: uniform over the 6 cities and 3 batteries.
static func mirv() -> EnemyDef:
	return _enemy(&"mirv", "MIRV SPLITTER", EnemyDef.Kind.MIRV, 1, 8.0, 52.0, 75, 3, 2, 1.6, 6.0 / 9.0)


static func mirv_child() -> EnemyDef:
	return _enemy(&"mirv_child", "MIRV WARHEAD", EnemyDef.Kind.MIRV_CHILD, 1, 6.0, 52.0 * MIRV_CHILD_SPEED_MULT,
		25, 0, 0, 0.0, 6.0 / 9.0)


static func emp_drone() -> EnemyDef:
	return _enemy(&"emp_drone", "EMP DRONE", EnemyDef.Kind.EMP_DRONE, 1, 10.0, 120.0, 80, 2, 3, 1.4, 0.0)


static func stealth() -> EnemyDef:
	return _enemy(&"stealth", "STEALTH GLIDER", EnemyDef.Kind.STEALTH, 1, 7.0, 70.0, 60, 2, 4, 1.4, 1.0)


static func bunker() -> EnemyDef:
	return _enemy(&"bunker", "BUNKER BUSTER", EnemyDef.Kind.BUNKER, 2, 11.0, 38.0, 100, 3, 5, 1.2, 0.4)


## Every enemy the WaveDirector may buy, in unlock order.
static func threat_roster() -> Array[EnemyDef]:
	var out: Array[EnemyDef] = [icbm(), mirv(), emp_drone(), stealth(), bunker()]
	return out


## Orbital Carrier: the stats are the core's (hp 6, 2500 points); pods are in the constants above.
static func carrier() -> EnemyDef:
	return _enemy(&"carrier", "ORBITAL CARRIER", EnemyDef.Kind.CARRIER, 6, CARRIER_CORE_RADIUS, 30.0, 2500, 0,
		CARRIER_SLOT + BOSS_CYCLE, 0.0, 0.0)


## Siege Lancer: the stats are the core's (hp 4, radius 22, 1500 points); plates are constants above.
static func lancer() -> EnemyDef:
	return _enemy(&"lancer", "SIEGE LANCER", EnemyDef.Kind.LANCER, 4, 22.0, 18.0, 1500, 0, LANCER_SLOT, 0.0, 0.0)


## Swarm Mothership: the core is the bay (hp 8, radius 26, 3000 points).
static func mothership() -> EnemyDef:
	return _enemy(&"mothership", "SWARM MOTHERSHIP", EnemyDef.Kind.MOTHERSHIP, 8, 26.0, 26.0, 3000, 0,
		MOTHERSHIP_SLOT, 0.0, 0.0)


## The boss for `wave` (W5 Lancer, W10 Mothership, W15 Carrier; endless repeats on wave mod 15).
static func boss_for_wave(wave: int) -> EnemyDef:
	match boss_slot(wave):
		LANCER_SLOT:
			return lancer()
		MOTHERSHIP_SLOT:
			return mothership()
		CARRIER_SLOT:
			return carrier()
	return null


static func boss_hp_scale(wave: int) -> float:
	@warning_ignore("integer_division")
	var cycle := (maxi(wave, 1) - 1) / BOSS_CYCLE
	return 1.0 + BOSS_HP_PER_CYCLE * float(cycle)


static func boss_slot(wave: int) -> int:
	return maxi(wave, 1) % BOSS_CYCLE


static func is_boss_wave(wave: int) -> bool:
	var slot := boss_slot(wave)
	return slot == LANCER_SLOT or slot == MOTHERSHIP_SLOT or slot == CARRIER_SLOT


static func enemy_speed_scale(wave: int) -> float:
	return minf(SPEED_SCALE_BASE + SPEED_SCALE_PER_WAVE * float(maxi(wave, 1) - 1), SPEED_SCALE_CAP)


## Score multiplier m = 1 + 0.1·(wave − 1).
static func wave_multiplier(wave: int) -> float:
	return 1.0 + WAVE_MULT_PER_WAVE * float(maxi(wave, 1) - 1)


static func wave_budget(wave: int) -> int:
	return BUDGET_BASE + BUDGET_PER_WAVE * maxi(wave, 1)


static func salvo_gap(wave: int) -> float:
	var t := clampf(float(maxi(wave, 1) - 1) / float(RUN_WAVES - 1), 0.0, 1.0)
	return lerpf(SALVO_GAP_FIRST, SALVO_GAP_LAST, t)


# ---------------------------------------------------------------- AutoPilot (DESIGN §17)
const BOT_SKILLS: Array[StringName] = [&"novice", &"veteran", &"ace"]
## Bot draft heuristics (DESIGN §17, S3.6): the value of each card per draft style.
## STATS (Veteran) trusts the big numbers: ammo and blast size first.
const BOT_CARD_VALUES_STATS: Dictionary = {
	&"deep_magazines": 9.0, &"wide_warheads": 8.0, &"overclock": 7.0, &"cluster_flak": 7.0,
	&"rapid_loaders": 6.0, &"rail_overcharge": 6.0, &"plasma_afterburn": 5.0, &"hot_propellant": 5.0,
	&"city_shields": 6.0, &"ciws_turret": 6.0, &"chain_arcs": 5.0, &"proximity_fuzes": 4.0,
	&"cryo_shells": 4.0, &"emp_hardening": 3.0, &"overwatch_radar": 3.0, &"rebuild_city": 2.0,
}
## EXPERT (Ace) values what the S3.6 gauntlet showed wins runs: defence that costs no ammo
## (CIWS, arcs, shields) next to ammo and blast size.
const BOT_CARD_VALUES_EXPERT: Dictionary = {
	&"ciws_turret": 10.0, &"deep_magazines": 9.0, &"chain_arcs": 8.0, &"wide_warheads": 8.0,
	&"city_shields": 7.0, &"cluster_flak": 7.0, &"emp_hardening": 6.0, &"plasma_afterburn": 6.0,
	&"overwatch_radar": 5.0, &"overclock": 5.0, &"rapid_loaders": 5.0, &"cryo_shells": 4.0,
	&"proximity_fuzes": 4.0, &"rail_overcharge": 4.0, &"hot_propellant": 3.0, &"rebuild_city": 2.0,
}
## Rebuild City gains this much value per destroyed city.
const BOT_REBUILD_VALUE_PER_CITY := 3.0
## EXPERT: each stack already owned lowers a card's value by this share (diminishing returns).
const BOT_STACK_DISCOUNT := 0.15
## EXPERT: rerolls when the best card on offer is worth less than this.
const BOT_REROLL_BELOW := 6.0


static func bot_skill(id: StringName) -> BotSkillDef:
	var d := BotSkillDef.new()
	d.id = id
	match id:
		&"novice":
			d.reaction = 0.45
			d.aim_sigma = 22.0
			d.lead_factor = 0.75
			d.priority = BotSkillDef.Priority.NEAREST
			d.battery_choice = BotSkillDef.BatteryChoice.AUTO
			d.tracks_hidden = false
			d.draft_style = BotSkillDef.DraftStyle.FIRST
		&"ace":
			d.reaction = 0.12
			d.aim_sigma = 4.0
			d.lead_factor = 1.0
			d.priority = BotSkillDef.Priority.TIME_TO_IMPACT
			d.battery_choice = BotSkillDef.BatteryChoice.SPECIALIST
			d.draft_style = BotSkillDef.DraftStyle.EXPERT
		_:
			d.id = &"veteran"
			d.reaction = 0.25
			d.aim_sigma = 10.0
			d.lead_factor = 1.0
			d.priority = BotSkillDef.Priority.TIME_TO_IMPACT
			d.battery_choice = BotSkillDef.BatteryChoice.SENSIBLE
			d.draft_style = BotSkillDef.DraftStyle.STATS
	return d


static func _enemy(id: StringName, display_name: String, kind: EnemyDef.Kind, hp: int, radius: float,
		speed: float, points: int, cost: int, unlock: int, weight: float, city_chance: float) -> EnemyDef:
	var d := EnemyDef.new()
	d.id = id
	d.display_name = display_name
	d.kind = kind
	d.hp = hp
	d.radius = radius
	d.speed = speed
	d.points = points
	d.threat_cost = cost
	d.unlock_wave = unlock
	d.mix_weight = weight
	d.city_target_chance = city_chance
	return d


static func _weapon(id: StringName, display_name: String, kind: WeaponDef.Kind, hotkey: int, silo_x: float,
		ammo: int, cooldown: float, speed: float, radius: float, grow: float, hold: float, fade: float,
		damage: int, warheads: int, score_mult: float) -> WeaponDef:
	var w := WeaponDef.new()
	w.id = id
	w.display_name = display_name
	w.kind = kind
	w.hotkey = hotkey
	w.silo_x = silo_x
	w.ammo = ammo
	w.cooldown = cooldown
	w.speed = speed
	w.blast_radius = radius
	w.grow = grow
	w.hold = hold
	w.fade = fade
	w.damage = damage
	w.warheads = warheads
	w.kill_score_mult = score_mult
	return w


static func upgrades() -> Array[UpgradeDef]:
	var C := UpgradeDef.Rarity.COMMON
	var U := UpgradeDef.Rarity.UNCOMMON
	var R := UpgradeDef.Rarity.RARE
	var out: Array[UpgradeDef] = []
	out.append(_upgrade(&"wide_warheads", "WIDER WARHEADS", C, 3, ["flak", "plasma", "rail"],
		"Blast radius x{blast_mult} for every battery.", {"blast_mult": 1.25}))
	out.append(_upgrade(&"rapid_loaders", "RAPID LOADERS", C, 3, ["economy"],
		"Cooldowns x{cooldown_mult}.", {"cooldown_mult": 0.8}))
	out.append(_upgrade(&"deep_magazines", "DEEP MAGAZINES", C, 3, ["economy"],
		"+{ammo_add} ammo per battery per wave (Twin-Rail +{rail_ammo_add} salvos).",
		{"ammo_add": 3, "rail_ammo_add": 2}))
	out.append(_upgrade(&"hot_propellant", "HOT PROPELLANT", C, 3, ["control"],
		"Interceptor speed x{speed_mult}.", {"speed_mult": 1.25}))
	out.append(_upgrade(&"rebuild_city", "REBUILD CITY", C, 0, ["defense"],
		"Restore {rebuild_cities} destroyed city now.", {"rebuild_cities": 1}))
	out.append(_upgrade(&"city_shields", "CITY ENERGY SHIELDS", U, 2, ["defense"],
		"Every living city gets a shield that absorbs {shield_hits_add} hit. Recharges each wave.",
		{"shield_hits_add": 1}))
	out.append(_upgrade(&"chain_arcs", "CHAIN-LIGHTNING ARCS", U, 3, ["control"],
		"Each kill arcs to {arcs_add} nearest unhit enemy within {arc_range} px for {arc_damage} damage. Arcs chain once.",
		{"arcs_add": 1, "arc_range": 140.0, "arc_damage": 1, "arc_generations": 2}))
	out.append(_upgrade(&"ciws_turret", "AUTO-CIWS POINT DEFENSE", U, 2, ["defense"],
		"A ridge turret shoots threats below y {ciws_floor_y} within {ciws_range} px: 1 shot / {ciws_interval} s.",
		{"turrets_add": 1, "ciws_floor_y": 840.0, "ciws_range": 260.0, "ciws_interval": 0.6, "ciws_damage": 1}))
	out.append(_upgrade(&"proximity_fuzes", "PROXIMITY FUZES", U, 1, ["control"],
		"Interceptors detonate early when an enemy passes within {fuze_radius} px.", {"fuze_radius": 28.0}))
	out.append(_upgrade(&"plasma_afterburn", "PLASMA AFTERBURN", U, 2, ["plasma"],
		"Plasma cloud lasts +{plasma_hold_add} s and grows x{plasma_radius_mult}.",
		{"plasma_hold_add": 0.7, "plasma_radius_mult": 1.2}))
	out.append(_upgrade(&"rail_overcharge", "TWIN-RAIL OVERCHARGE", U, 1, ["rail"],
		"Twin-Rail fires {rail_warheads} converging warheads. Rail kills x{rail_score_mult}.",
		{"rail_warheads": 3, "rail_score_mult": 2.0}))
	out.append(_upgrade(&"cluster_flak", "CLUSTER FLAK", R, 1, ["flak"],
		"Flak blasts throw {cluster_bomblets} bomblets ({cluster_pct}% radius) in a {cluster_ring} px ring.",
		{"cluster_bomblets": 3, "cluster_radius_frac": 0.4, "cluster_pct": 40, "cluster_ring": 50.0,
			"cluster_delay": 0.15}))
	out.append(_upgrade(&"overwatch_radar", "OVERWATCH RADAR", R, 1, ["control"],
		"Stealth Gliders always visible. Every threat shows its predicted path.", {"radar": true}))
	out.append(_upgrade(&"emp_hardening", "EMP HARDENING", R, 1, ["defense"],
		"Batteries ignore EMP. Destroyed drones burst (radius {drone_burst_radius}, {drone_burst_damage} damage).",
		{"emp_immune": true, "drone_burst_radius": 90.0, "drone_burst_damage": 1}))
	out.append(_upgrade(&"cryo_shells", "CRYO SHELLS", R, 1, ["control"],
		"Enemies within {cryo_radius_mult}x blast radius are slowed {cryo_pct}% for {cryo_seconds} s.",
		{"cryo_radius_mult": 1.5, "cryo_slow": 0.4, "cryo_pct": 40, "cryo_seconds": 2.0}))
	var oc := _upgrade(&"overclock", "OVERCLOCK", R, 1, ["economy"],
		"Blast radius x{blast_mult}, interceptor speed x{speed_mult}, but ammo x{ammo_mult}.",
		{"blast_mult": 1.4, "speed_mult": 1.4, "ammo_mult": 0.75})
	oc.trade_off = true
	out.append(oc)
	return out


static func upgrade(id: StringName) -> UpgradeDef:
	for u: UpgradeDef in upgrades():
		if u.id == id:
			return u
	return null


static func _upgrade(id: StringName, display_name: String, rarity: UpgradeDef.Rarity, max_stacks: int,
		tags: Array[String], text: String, params: Dictionary) -> UpgradeDef:
	var u := UpgradeDef.new()
	u.id = id
	u.display_name = display_name
	u.rarity = rarity
	u.max_stacks = max_stacks
	u.tags = PackedStringArray(tags)
	u.text = text
	u.params = params
	return u

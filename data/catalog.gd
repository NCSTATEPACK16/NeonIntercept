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
const CITY_HALF_WIDTH := 46.0
const SILO_HALF_WIDTH := 44.0
## Silo tap target (arms the battery): ≥ 88 logical px wide and tall (DESIGN §1).
const SILO_TAP_HALF_WIDTH := 64.0
const SILO_TAP_TOP_Y := 900.0

# ---------------------------------------------------------------- batteries (DESIGN §4)
const EMP_DISABLE_SECONDS := 6.0
const RAIL_LAUNCH_ANGLE_DEG := 14.0
const RAIL_CTRL_OFFSET := 0.18

# ---------------------------------------------------------------- impacts (DESIGN §6)
const IMPACT_RADIUS := 48.0
const IMPACT_GROW := 0.15
const IMPACT_HOLD := 0.10
const IMPACT_FADE := 0.45

# ---------------------------------------------------------------- waves (DESIGN §6/§7)
const SPEED_SCALE_PER_WAVE := 0.06
const SPEED_SCALE_CAP := 1.8
const BUDGET_BASE := 8
const BUDGET_PER_WAVE := 4
const SALVO_MIN := 2
const SALVO_MAX := 5
const SALVO_GAP_FIRST := 3.0
const SALVO_GAP_LAST := 1.4
const RUN_WAVES := 15
const WAVE_INTRO_SECONDS := 1.5
const FIRST_SALVO_DELAY := 0.5
const SALVO_SPREAD_SECONDS := 0.35
const WAVE_CLEAR_SECONDS := 2.5
const RETRY_DELAY_SECONDS := 1.0


static func weapons() -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	out.append(_weapon(&"flak", "RAPID FLAK", WeaponDef.Kind.FLAK, 1, 140.0, 14, 0.22, 1500.0, 64.0,
		0.25, 0.15, 0.35, 1, 1, 1.0))
	out.append(_weapon(&"plasma", "PLASMA NOVA", WeaponDef.Kind.PLASMA, 2, 720.0, 6, 1.10, 560.0, 118.0,
		0.30, 1.40, 0.40, 2, 1, 1.0))
	var rail := _weapon(&"rail", "TWIN-RAIL", WeaponDef.Kind.RAIL, 3, 1300.0, 8, 0.55, 1150.0, 40.0,
		0.18, 0.10, 0.25, 1, 2, 1.5)
	rail.rail_launch_angle_deg = RAIL_LAUNCH_ANGLE_DEG
	rail.rail_ctrl_offset = RAIL_CTRL_OFFSET
	out.append(rail)
	return out


static func icbm() -> EnemyDef:
	var d := EnemyDef.new()
	d.id = &"icbm"
	d.display_name = "STANDARD ICBM"
	d.kind = EnemyDef.Kind.ICBM
	d.hp = 1
	d.radius = 6.0
	d.speed = 60.0
	d.points = 25
	d.threat_cost = 1
	d.city_target_chance = 0.7
	return d


static func enemy_speed_scale(wave: int) -> float:
	return minf(1.0 + SPEED_SCALE_PER_WAVE * float(maxi(wave, 1) - 1), SPEED_SCALE_CAP)


static func wave_budget(wave: int) -> int:
	return BUDGET_BASE + BUDGET_PER_WAVE * maxi(wave, 1)


static func salvo_gap(wave: int) -> float:
	var t := clampf(float(maxi(wave, 1) - 1) / float(RUN_WAVES - 1), 0.0, 1.0)
	return lerpf(SALVO_GAP_FIRST, SALVO_GAP_LAST, t)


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

class_name SimBattery
extends RefCounted
## One launcher: ammo, cooldown, EMP disable and offline state (DESIGN §4).

var index: int = 0
var def: WeaponDef
var ammo: int = 0
var cooldown_ticks: int = 0
var emp_ticks: int = 0
var offline: bool = false


func _init(battery_index: int, weapon: WeaponDef) -> void:
	index = battery_index
	def = weapon
	ammo = weapon.ammo


func x() -> float:
	return def.silo_x


func launch_point() -> Vector2:
	return Vector2(def.silo_x, Catalog.LAUNCH_Y)


func is_emp_disabled() -> bool:
	return emp_ticks > 0


func is_ready() -> bool:
	return ammo > 0 and cooldown_ticks == 0 and emp_ticks == 0 and not offline


## Called at every wave start: rebuilt, reloaded, cooled down.
func rearm() -> void:
	ammo = def.ammo
	cooldown_ticks = 0
	emp_ticks = 0
	offline = false


func tick_timers() -> void:
	if cooldown_ticks > 0:
		cooldown_ticks -= 1
	if emp_ticks > 0:
		emp_ticks -= 1


## 0 = just fired, 1 = ready (for the HUD reload arc).
func reload_fraction(cooldown_total_ticks: int) -> float:
	if cooldown_total_ticks <= 0:
		return 1.0
	return 1.0 - float(cooldown_ticks) / float(cooldown_total_ticks)

class_name Modifiers
extends RefCounted
## The single aggregate of everything the player's upgrades change (DESIGN §9). Every system reads
## these fields; gameplay never checks upgrade ids. The aggregate is recomputed from the owned stack
## list (one UpgradeDef entry per stack, in pick order) by folding each def's params:
##   *_mult keys multiply per stack (so ×1.25 three times is ×1.953), *_add keys add per stack, and
##   every other key is a setting (numbers keep the largest value seen, flags turn on).
## A default instance means "no upgrades".

## Owned stacks in pick order.
var stack_list: Array[UpgradeDef] = []

# ---- weapons (applied through effective_weapon())
var blast_mult: float = 1.0
var cooldown_mult: float = 1.0
var speed_mult: float = 1.0
var ammo_mult: float = 1.0
var ammo_add: int = 0
var rail_ammo_add: int = 0
var plasma_hold_add: float = 0.0
var plasma_radius_mult: float = 1.0
## 0 = the weapon's own count.
var rail_warheads: int = 0
## 0 = the weapon's own multiplier.
var rail_score_mult: float = 0.0
# ---- defensive systems
var shield_hits_add: int = 0
var arcs_add: int = 0
var arc_range: float = 0.0
var arc_damage: int = 0
## Arc generations: 1 = arcs from kills only, 2 = an arc kill arcs once more ("chains once").
var arc_generations: int = 0
var turrets_add: int = 0
var ciws_floor_y: float = 0.0
var ciws_range: float = 0.0
var ciws_interval: float = 0.0
var ciws_damage: int = 0
var fuze_radius: float = 0.0
var cluster_bomblets: int = 0
var cluster_radius_frac: float = 0.0
var cluster_ring: float = 0.0
var cluster_delay: float = 0.0
var radar: bool = false
var emp_immune: bool = false
var drone_burst_radius: float = 0.0
var drone_burst_damage: int = 0
var cryo_radius_mult: float = 0.0
var cryo_slow: float = 0.0
var cryo_seconds: float = 0.0
## Instant effects (applied once per pick by BattleSim.apply_upgrade, not folded here).
const INSTANT_KEYS: Array[String] = ["rebuild_cities"]
## Card-text-only params.
const DISPLAY_KEYS: Array[String] = ["cluster_pct", "cryo_pct"]
const MULT_KEYS: Array[String] = ["blast_mult", "cooldown_mult", "speed_mult", "ammo_mult", "plasma_radius_mult"]
const ADD_KEYS: Array[String] = ["ammo_add", "rail_ammo_add", "plasma_hold_add", "shield_hits_add", "arcs_add",
	"turrets_add"]
const SET_KEYS: Array[String] = ["rail_warheads", "rail_score_mult", "arc_range", "arc_damage", "arc_generations",
	"ciws_floor_y", "ciws_range", "ciws_interval", "ciws_damage", "fuze_radius", "cluster_bomblets",
	"cluster_radius_frac", "cluster_ring", "cluster_delay", "radar", "emp_immune", "drone_burst_radius",
	"drone_burst_damage", "cryo_radius_mult", "cryo_slow", "cryo_seconds"]


## Adds one stack and recomputes. Returns false (and changes nothing) when it's already maxed.
func add(def: UpgradeDef) -> bool:
	if def.is_maxed(stacks_of(def.id)):
		return false
	stack_list.append(def)
	recompute()
	return true


func stacks_of(id: StringName) -> int:
	var n := 0
	for d: UpgradeDef in stack_list:
		if d.id == id:
			n += 1
	return n


func is_maxed(def: UpgradeDef) -> bool:
	return def.is_maxed(stacks_of(def.id))


## Distinct owned upgrades in first-pick order (for the HUD strip).
func owned() -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	var ids: Dictionary = {}
	for d: UpgradeDef in stack_list:
		if not ids.has(d.id):
			ids[d.id] = true
			out.append(d)
	return out


func recompute() -> void:
	_reset()
	for d: UpgradeDef in stack_list:
		for key: Variant in d.params:
			apply_param(str(key), d.params[key])


func _reset() -> void:
	for key: String in MULT_KEYS:
		set(key, 1.0)
	for keys: Array[String] in [ADD_KEYS, SET_KEYS]:
		for key: String in keys:
			match typeof(get(key)):
				TYPE_BOOL:
					set(key, false)
				TYPE_INT:
					set(key, 0)
				_:
					set(key, 0.0)


## Folds one stack's param into the aggregate.
func apply_param(key: String, value: Variant) -> void:
	if key in INSTANT_KEYS or key in DISPLAY_KEYS:
		return
	if key in MULT_KEYS:
		set(key, float(get(key)) * float(value))
	elif key in ADD_KEYS:
		var cur: Variant = get(key)
		if typeof(cur) == TYPE_INT:
			set(key, int(cur) + int(value))
		else:
			set(key, float(cur) + float(value))
	elif key in SET_KEYS:
		var cur: Variant = get(key)
		match typeof(cur):
			TYPE_BOOL:
				set(key, bool(cur) or bool(value))
			TYPE_INT:
				set(key, maxi(int(cur), int(value)))
			_:
				set(key, maxf(float(cur), float(value)))
	else:
		push_error("Modifiers: unknown upgrade param '%s'" % key)


## Sum of an instant-effect param over one def (e.g. how many cities a pick rebuilds).
static func instant(def: UpgradeDef, key: String) -> int:
	return int(def.params.get(key, 0))


## The battery's tuning with every upgrade applied. Ammo = round((base + add) × ammo_mult), ≥ 1.
func effective_weapon(base: WeaponDef) -> WeaponDef:
	var w := base.duplicate() as WeaponDef
	w.blast_radius = base.blast_radius * blast_mult
	w.cooldown = base.cooldown * cooldown_mult
	w.speed = base.speed * speed_mult
	var bonus := rail_ammo_add if base.kind == WeaponDef.Kind.RAIL else ammo_add
	w.ammo = maxi(1, roundi(float(base.ammo + bonus) * ammo_mult))
	if base.kind == WeaponDef.Kind.PLASMA:
		w.hold = base.hold + plasma_hold_add
		w.blast_radius *= plasma_radius_mult
	if base.kind == WeaponDef.Kind.RAIL:
		w.warheads = maxi(base.warheads, rail_warheads)
		if rail_score_mult > 0.0:
			w.kill_score_mult = rail_score_mult
	return w


func turret_count() -> int:
	return mini(turrets_add, Catalog.CIWS_MOUNT_XS.size())


func hash_parts() -> Array:
	var ids: Array[StringName] = []
	for d: UpgradeDef in stack_list:
		ids.append(d.id)
	return ids

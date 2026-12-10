class_name SimBoss
extends SimEnemy
## Base for the mini-bosses and the boss (DESIGN §6): a set of BossParts with rules for which are
## vulnerable, its own motion, and hooks BattleSim calls on damage and defeat. Bosses never impact;
## the wave can only clear once the boss is dead.

var parts: Array[BossPart] = []
## Endless scaling: part HP ×(1 + 0.5·cycle) (DESIGN §7). 1.0 during the 15-wave run.
var hp_scale: float = 1.0


## Builds the parts (subclasses), scaled by hp_scale.
func build_parts() -> void:
	pass


func add_part(part: BossPart) -> BossPart:
	part.hp = maxi(1, roundi(float(part.hp) * hp_scale))
	part.max_hp = part.hp
	parts.append(part)
	return part


func setup() -> void:
	build_parts()
	hp = total_hp()


func part_pos(part: BossPart) -> Vector2:
	return pos + part.offset


func core() -> BossPart:
	for p: BossPart in parts:
		if p.is_core:
			return p
	return null


## May `parts[index]` take damage right now?
func is_vulnerable(index: int) -> bool:
	return not parts[index].is_broken()


func total_hp() -> int:
	var n := 0
	for p: BossPart in parts:
		n += maxi(p.hp, 0)
	return n


func max_total_hp() -> int:
	var n := 0
	for p: BossPart in parts:
		n += p.max_hp
	return n


## The part a sensible player shoots next (first vulnerable one, in part order).
func aim_part() -> BossPart:
	for i: int in parts.size():
		if not parts[i].is_broken() and is_vulnerable(i):
			return parts[i]
	return core()


func aim_offset() -> Vector2:
	var p := aim_part()
	return p.offset if p != null else Vector2.ZERO


## Could a blast arriving `ticks` from now damage the aim part? (The Mothership's bay must be open.)
func damageable_in(_ticks: int) -> bool:
	var p := aim_part()
	return p != null and not p.is_broken() and is_vulnerable(parts.find(p))


## Called by BattleSim after any part took damage.
func on_damaged(_sim: BattleSim, _part_index: int) -> void:
	pass


## Called by BattleSim when the core breaks, before the boss is removed.
func on_defeated(_sim: BattleSim) -> void:
	pass


func ticks_to_impact(_dt: float) -> float:
	return INF


func hash_parts() -> Array:
	var out: Array = [hp_scale]
	for p: BossPart in parts:
		out.append(p.hp)
	return out

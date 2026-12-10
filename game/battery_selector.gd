class_name BatterySelector
extends RefCounted
## Player-side battery choice (DESIGN §2): AUTO by default; 1/2/3 or a silo tap arms a battery,
## the same key/tap again (or Q) returns to AUTO. Turns taps into sim FireCommands.

const AUTO := FireCommand.AUTO

var armed: int = AUTO


func arm(battery: int) -> void:
	if battery == armed or battery < 0:
		armed = AUTO
	else:
		armed = battery


func set_auto() -> void:
	armed = AUTO


## Index of the silo whose tap target contains `point` (playfield coords), or -1.
static func silo_at(point: Vector2, weapons: Array[WeaponDef]) -> int:
	if point.y < Catalog.SILO_TAP_TOP_Y or point.y > Catalog.GROUND_Y:
		return -1
	for i: int in weapons.size():
		if absf(point.x - weapons[i].silo_x) <= Catalog.SILO_TAP_HALF_WIDTH:
			return i
	return -1


func command_for(target: Vector2, at_tick: int) -> FireCommand:
	return FireCommand.new(at_tick, armed, target)

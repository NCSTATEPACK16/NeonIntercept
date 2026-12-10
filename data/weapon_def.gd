class_name WeaponDef
extends Resource
## One player battery's tuning (DESIGN §4). Built by Catalog; never authored as .tres.

enum Kind { FLAK, PLASMA, RAIL }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.FLAK
## Keyboard arm key (1/2/3) and battery index + 1.
@export var hotkey: int = 1
@export var silo_x: float = 0.0
@export var ammo: int = 0
@export var cooldown: float = 0.0
@export var speed: float = 0.0
@export var blast_radius: float = 0.0
@export var grow: float = 0.0
@export var hold: float = 0.0
@export var fade: float = 0.0
## Damage per explosion instance.
@export var damage: int = 1
## Interceptors per shot (Twin-Rail fires 2 converging warheads).
@export var warheads: int = 1
## Kill score multiplier for explosions this battery owns.
@export var kill_score_mult: float = 1.0
## Twin-Rail: launch angle off the chord, degrees (±).
@export var rail_launch_angle_deg: float = 0.0
## Twin-Rail: perpendicular control-point offset as a fraction of the shot distance.
@export var rail_ctrl_offset: float = 0.0


func lifetime() -> float:
	return grow + hold + fade

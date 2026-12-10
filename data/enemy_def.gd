class_name EnemyDef
extends Resource
## One enemy type's tuning (DESIGN §6). Built by Catalog; never authored as .tres.

enum Kind { ICBM, MIRV, MIRV_CHILD, EMP_DRONE, STEALTH, BUNKER, LANCER, MOTHERSHIP, CARRIER }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.ICBM
@export var hp: int = 1
@export var radius: float = 6.0
## Wave-1 speed in px/s (scaled per wave by Catalog.enemy_speed_scale).
@export var speed: float = 60.0
@export var points: int = 25
## Cost against the wave's threat budget B(w) (DESIGN §7). 0 = never bought by the WaveDirector.
@export var threat_cost: int = 1
## First wave in which the WaveDirector may buy this enemy.
@export var unlock_wave: int = 1
## Relative weight when the WaveDirector picks what to buy next.
@export var mix_weight: float = 1.0
## Chance that a spawn targets a city (otherwise a battery).
@export var city_target_chance: float = 0.7


func is_boss() -> bool:
	return kind == Kind.LANCER or kind == Kind.MOTHERSHIP or kind == Kind.CARRIER

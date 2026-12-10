class_name EnemyDef
extends Resource
## One enemy type's tuning (DESIGN §6). Built by Catalog; never authored as .tres.

enum Kind { ICBM }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.ICBM
@export var hp: int = 1
@export var radius: float = 6.0
## Wave-1 speed in px/s (scaled per wave by Catalog.enemy_speed_scale).
@export var speed: float = 60.0
@export var points: int = 25
@export var threat_cost: int = 1
## Chance that a spawn targets a city (otherwise a battery).
@export var city_target_chance: float = 0.7

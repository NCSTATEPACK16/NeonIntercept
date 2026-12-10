class_name BotSkillDef
extends Resource
## One AutoPilot skill preset (DESIGN §17). Built by Catalog; never authored as .tres.

## How the bot ranks threats.
enum Priority { NEAREST, TIME_TO_IMPACT }
## How the bot picks a battery: AUTO (the sim's rule) or by threat type (Plasma for clusters,
## Rail for armour/stealth, Flak otherwise).
enum BatteryChoice { AUTO, SPECIALIST }

@export var id: StringName = &""
## Seconds between first seeing a threat and being able to shoot at it.
@export var reaction: float = 0.25
## Gaussian aim noise (σ, px) on each axis of every shot.
@export var aim_sigma: float = 10.0
## How much of the enemy's motion the bot leads: 1 = exact intercept, 0 = aims at where it is now.
@export var lead_factor: float = 1.0
@export var priority: Priority = Priority.TIME_TO_IMPACT
@export var battery_choice: BatteryChoice = BatteryChoice.AUTO

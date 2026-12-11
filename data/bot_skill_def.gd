class_name BotSkillDef
extends Resource
## One AutoPilot skill preset (DESIGN §17). Built by Catalog; never authored as .tres.

## How the bot ranks threats.
enum Priority { NEAREST, TIME_TO_IMPACT }
## How the bot picks a battery: AUTO (the sim's rule); SENSIBLE (AUTO, but Plasma for big
## clusters and never single-damage Flak on armour); SPECIALIST (by threat type: Plasma for
## clusters and bosses, Rail for armour/stealth, Flak otherwise). Falls back to AUTO when the
## wanted battery isn't ready.
enum BatteryChoice { AUTO, SENSIBLE, SPECIALIST }
## How the bot drafts (S3.6): FIRST takes the left-most card (an uninformed pick: offers are
## random) and never rerolls; STATS scores cards by their raw numbers (Catalog.BOT_CARD_VALUES_STATS);
## EXPERT scores them by what wins runs (Catalog.BOT_CARD_VALUES_EXPERT), discounts stacks it
## already owns and spends the reroll on a weak offer. Both scoring styles value Rebuild City more
## for every destroyed city.
enum DraftStyle { FIRST, STATS, EXPERT }

@export var id: StringName = &""
## Seconds between first seeing a threat and being able to shoot at it.
@export var reaction: float = 0.25
## Gaussian aim noise (σ, px) on each axis of every shot.
@export var aim_sigma: float = 10.0
## How much of the enemy's motion the bot leads: 1 = exact intercept, 0 = aims at where it is now.
@export var lead_factor: float = 1.0
@export var priority: Priority = Priority.TIME_TO_IMPACT
@export var battery_choice: BatteryChoice = BatteryChoice.AUTO
## False: hidden Stealth Gliders are ignored until they reappear on radar.
@export var tracks_hidden: bool = true
@export var draft_style: DraftStyle = DraftStyle.STATS

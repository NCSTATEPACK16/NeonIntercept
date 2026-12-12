class_name SimEvent
extends RefCounted
## One thing that happened inside the sim. The presentation drains these each frame.

enum Type {
	FIRED,
	DRY_FIRE,
	EXPLOSION,
	ENEMY_SPAWNED,
	ENEMY_HIT,
	ENEMY_DESTROYED,
	IMPACT,
	CITY_DESTROYED,
	BATTERY_OFFLINE,
	BATTERY_EMP,
	WAVE_START,
	WAVE_CLEAR,
	GAME_OVER,
	## A MIRV split: pos = split point, enemy_id = the parent, value = warheads released.
	MIRV_SPLIT,
	## An enemy left the field without effect (e.g. an EMP Drone with no target).
	ENEMY_EXITED,
	## An EMP Drone reached its battery (battery = which; a BATTERY_EMP follows).
	DRONE_ARRIVED,
	## The wave's tally was added to the score: value = total (details in BattleSim.last_tally).
	WAVE_TALLY,
	## A boss plate/pod broke: value = part index, points = its points.
	BOSS_PLATE_BROKEN,
	## A boss's core broke (ENEMY_DESTROYED with the core points comes first).
	BOSS_DEFEATED,
	## The deciding kill of the run (the Carrier core): the view plays the finale.
	FINALE,
	## A boss released minions: value = how many.
	BOSS_LAUNCH,
	## A blast touched an immune boss part (no damage): value = part index.
	BOSS_DEFLECT,
	## Siege Lancer started charging its beam: city = target.
	LANCER_CHARGE_START,
	## Siege Lancer fired: city = target (a CITY_DESTROYED follows if it stood).
	LANCER_BEAM,
	## Swarm Mothership bay opened (it launches now) / closed.
	BAY_OPEN,
	BAY_CLOSE,
	## Boss-wave resupply: battery regained one round.
	RESUPPLY,
	## An upgrade stack was added to the Modifiers: value = stacks owned in total.
	UPGRADE_APPLIED,
	## Rebuild City restored a city: city = which.
	CITY_REBUILT,
	## Cryo Shells slowed enemies around a blast: value = how many.
	CRYO,
	## A city shield absorbed a hit: city = which, value = charges left.
	SHIELD_ABSORB,
	## Auto-CIWS fired: from_pos = mount, pos = target, value = turret index.
	CIWS_SHOT,
	## A chain-lightning arc jumped: from_pos -> pos, value = generation.
	ARC,
	## A proximity fuze tripped: pos = where the interceptor detonated early.
	FUZED,
	## EMP Hardening: a drone reached a battery but could not disable it.
	EMP_BLOCKED,
	## v3: a kill low over the cities (y ≥ Catalog.CLOSE_CALL_Y): points = the bonus, enemy_id = the kill,
	## family_id = the blast family (the view totals one banner per family).
	CLOSE_CALL,
}

var type: Type = Type.FIRED
var tick: int = 0
var pos: Vector2 = Vector2.ZERO
## ARC / CIWS_SHOT: the other end of the line.
var from_pos: Vector2 = Vector2.ZERO
var battery: int = -1
var city: int = -1
var enemy_id: int = -1
var explosion_id: int = -1
var family_id: int = -1
var points: int = 0
## ENEMY_DESTROYED: the kill's place in its family's combo (1 = first, capped at ×8).
var value: int = 0
## ENEMY_DESTROYED: the EnemyDef.Kind of what died (game feel picks shake / hit-stop by it).
var kind: int = -1
## FIRED: the armed battery wasn't ready and the shot fell back to AUTO.
var flag: bool = false


func _init(event_type: Type = Type.FIRED, at_tick: int = 0) -> void:
	type = event_type
	tick = at_tick


func type_name() -> String:
	return Type.keys()[type]

class_name AutoPilot
extends RefCounted
## The bot player (DESIGN §17). Reads sim state and returns FireCommands for the current tick.
## Human-like limits: a reaction delay before it can shoot at a newly seen threat, Gaussian aim
## noise from its own seeded RNG, and lead prediction (it solves for the point where the
## interceptor's arrival meets the enemy). It never touches the sim's RNG, so recorded commands
## replay to the same state without the bot.

const LEAD_ITERATIONS := 4
## Threats above this line (still near the spawn line) are ignored.
const ENGAGE_MIN_Y := 40.0
## A blast is assumed to cover an enemy inside this share of its radius.
const COVER_RADIUS_SHARE := 0.8
const PRUNE_INTERVAL_TICKS := 600
## Bosses rank like a threat this many ticks from impact: anything sooner is shot first.
const BOSS_RANK_TICKS := 600.0
## A Plasma shot is worth it when this many other enemies will sit inside its cloud (by skill).
const CLUSTER_EXTRA_SPECIALIST := 1
const CLUSTER_EXTRA_SENSIBLE := 2

var skill: BotSkillDef
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var shots: int = 0

## enemy id -> tick the bot first saw it.
var _seen: Dictionary = {}
## enemy id -> tick until which a shot already in the air is expected to deal with it.
var _covered: Dictionary = {}


func _init(seed_value: int, skill_def: BotSkillDef) -> void:
	rng.seed = seed_value
	skill = skill_def


## Commands for this tick (at most one shot per tick).
func think(sim: BattleSim) -> Array[FireCommand]:
	var out: Array[FireCommand] = []
	if sim.game_over:
		return out
	if sim.tick % PRUNE_INTERVAL_TICKS == 0:
		_prune(sim)
	var reaction_ticks := roundi(skill.reaction / BattleSim.DT)
	var best: SimEnemy = null
	var best_rank := INF
	for e: SimEnemy in sim.enemies:
		if not _seen.has(e.id):
			_seen[e.id] = sim.tick
		if sim.tick - int(_seen[e.id]) < reaction_ticks:
			continue
		if int(_covered.get(e.id, -1)) >= sim.tick or not worth_shooting(sim, e):
			continue
		if not skill.tracks_hidden and e is SimGlider and not (e as SimGlider).is_visible():
			continue
		var boss := e as SimBoss
		if boss != null and not _boss_window(sim, boss):
			continue
		var r := rank(e)
		if r < best_rank:
			best_rank = r
			best = e
	if best == null:
		return out
	var battery := pick_battery(sim, best)
	if battery < 0:
		return out
	var aim := lead_point(sim, battery, best)
	aim += Vector2(rng.randfn(0.0, skill.aim_sigma), rng.randfn(0.0, skill.aim_sigma))
	aim = Vector2(clampf(aim.x, 0.0, Catalog.FIELD_SIZE.x), clampf(aim.y, 0.0, Catalog.AIM_FLOOR_Y))
	out.append(FireCommand.new(sim.tick, battery, aim))
	shots += 1
	_mark_covered(sim, battery, aim, best)
	return out


## False for threats that can't hurt anything (a warhead bound for a destroyed city) or that are
## still on the spawn line.
func worth_shooting(sim: BattleSim, e: SimEnemy) -> bool:
	if e.pos.y < ENGAGE_MIN_Y or e.pos.x < 0.0 or e.pos.x > Catalog.FIELD_SIZE.x:
		return false
	if e.def.is_boss() or e.def.kind == EnemyDef.Kind.MIRV or e.def.kind == EnemyDef.Kind.EMP_DRONE:
		return true
	if e.target_kind == SimEnemy.TargetKind.CITY and e.target_index >= 0:
		return sim.cities[e.target_index].alive
	return true


## Lower is more urgent.
func rank(e: SimEnemy) -> float:
	if e.def.is_boss():
		return minf(BOSS_RANK_TICKS, e.ticks_to_impact(BattleSim.DT))
	if skill.priority == BotSkillDef.Priority.NEAREST:
		return Catalog.SKY_BOTTOM_Y - e.pos.y
	return e.ticks_to_impact(BattleSim.DT)


## True when a shot fired now would land while the boss can be damaged: from first contact (the
## blast touches an immune hull at once and spends its hit) to the end of the blast's growth.
func _boss_window(sim: BattleSim, boss: SimBoss) -> bool:
	var battery := pick_battery(sim, boss)
	if battery < 0:
		return false
	var def := sim.batteries[battery].def
	var at := boss.pos + boss.aim_offset()
	var flight := roundi(sim.batteries[battery].launch_point().distance_to(at) / def.speed / BattleSim.DT)
	return boss.damageable_in(flight) and boss.damageable_in(flight + roundi(def.grow / BattleSim.DT))


func pick_battery(sim: BattleSim, e: SimEnemy) -> int:
	var auto := sim.auto_battery(e.pos)
	if auto < 0 or skill.battery_choice == BotSkillDef.BatteryChoice.AUTO:
		return auto
	var want := preferred_kind(sim, e)
	if want < 0:
		return auto
	for b: SimBattery in sim.batteries:
		if b.def.kind == want and b.is_ready():
			return b.index
	return auto


## The weapon kind this skill wants for `e`, or -1 for "whatever AUTO picks".
func preferred_kind(sim: BattleSim, e: SimEnemy) -> int:
	var armoured := e.hp > 1 and not e.def.is_boss()
	if skill.battery_choice == BotSkillDef.BatteryChoice.SENSIBLE:
		if cluster_size(sim, e) >= CLUSTER_EXTRA_SENSIBLE:
			return WeaponDef.Kind.PLASMA
		if armoured and sim.auto_battery(e.pos) >= 0 \
				and sim.batteries[sim.auto_battery(e.pos)].def.kind == WeaponDef.Kind.FLAK:
			return WeaponDef.Kind.RAIL
		return -1
	if e.def.is_boss() or cluster_size(sim, e) >= CLUSTER_EXTRA_SPECIALIST:
		return WeaponDef.Kind.PLASMA
	if armoured or e.def.kind == EnemyDef.Kind.STEALTH:
		return WeaponDef.Kind.RAIL
	return WeaponDef.Kind.FLAK


## How many other enemies sit within a Plasma cloud's reach of `e` right now.
func cluster_size(sim: BattleSim, e: SimEnemy) -> int:
	var reach := 0.0
	for b: SimBattery in sim.batteries:
		if b.def.kind == WeaponDef.Kind.PLASMA:
			reach = b.def.blast_radius * COVER_RADIUS_SHARE
	var n := 0
	for o: SimEnemy in sim.enemies:
		if o != e and not o.def.is_boss() and o.pos.distance_to(e.pos) <= reach + o.radius:
			n += 1
	return n


## Where to aim so the blast meets `e`: iterate flight time ↔ predicted position.
func lead_point(sim: BattleSim, battery: int, e: SimEnemy) -> Vector2:
	var def := sim.batteries[battery].def
	var start := sim.batteries[battery].launch_point()
	var grow_ticks := roundi(def.grow * 0.5 / BattleSim.DT)
	var offset := e.aim_offset()
	var guess := e.pos + offset
	for _i: int in LEAD_ITERATIONS:
		var flight := maxi(1, roundi(start.distance_to(guess) / def.speed / BattleSim.DT))
		guess = e.predict(flight + grow_ticks, BattleSim.DT) + offset
	return (e.pos + offset).lerp(guess, skill.lead_factor)


## The target waits until this shot has landed; anything else the blast should kill outright waits
## until the blast is over.
func _mark_covered(sim: BattleSim, battery: int, aim: Vector2, target: SimEnemy) -> void:
	var def := sim.batteries[battery].def
	var flight := maxi(1, roundi(sim.batteries[battery].launch_point().distance_to(aim) / def.speed / BattleSim.DT))
	var grow_ticks := roundi(def.grow / BattleSim.DT)
	var until := sim.tick + flight + roundi(def.lifetime() / BattleSim.DT)
	_covered[target.id] = sim.tick + flight + grow_ticks
	for e: SimEnemy in sim.enemies:
		var at := e.predict(flight + grow_ticks, BattleSim.DT)
		if at.distance_to(aim) <= def.blast_radius * COVER_RADIUS_SHARE + e.radius and e.hp <= def.damage:
			_covered[e.id] = until


func _prune(sim: BattleSim) -> void:
	var live: Dictionary = {}
	for e: SimEnemy in sim.enemies:
		live[e.id] = true
	for table: Dictionary in [_seen, _covered]:
		for id: int in table.keys():
			if not live.has(id):
				table.erase(id)


# ---------------------------------------------------------------- drafting (DESIGN §17)

## Which card to take (index into `offer`), or -1 for an empty offer.
func choose_card(sim: BattleSim, offer: Array[UpgradeDef]) -> int:
	var best := -1
	var best_score := -INF
	for i: int in offer.size():
		var s := card_score(sim, offer[i])
		if s > best_score:
			best_score = s
			best = i
	return best


## How much this skill wants `card` right now (higher is better).
func card_score(sim: BattleSim, card: UpgradeDef) -> float:
	if skill.draft_style == BotSkillDef.DraftStyle.FIRST:
		return 0.0
	var table := Catalog.BOT_CARD_VALUES_EXPERT if skill.draft_style == BotSkillDef.DraftStyle.EXPERT \
		else Catalog.BOT_CARD_VALUES_STATS
	var value := float(table.get(card.id, 0.0))
	if Draft.is_rebuild(card):
		value += Catalog.BOT_REBUILD_VALUE_PER_CITY * float(sim.cities_down())
	if skill.draft_style == BotSkillDef.DraftStyle.EXPERT:
		value *= maxf(0.0, 1.0 - Catalog.BOT_STACK_DISCOUNT * float(sim.mods.stacks_of(card.id)))
	return value


## Whether to spend the run's one reroll on `offer` (EXPERT only, when nothing on it is worth much).
func wants_reroll(sim: BattleSim, offer: Array[UpgradeDef]) -> bool:
	if skill.draft_style != BotSkillDef.DraftStyle.EXPERT or offer.is_empty() or not sim.draft.can_reroll():
		return false
	var best := -INF
	for card: UpgradeDef in offer:
		best = maxf(best, card_score(sim, card))
	return best < Catalog.BOT_REROLL_BELOW

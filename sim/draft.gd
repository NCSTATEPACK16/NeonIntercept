class_name Draft
extends RefCounted
## The upgrade draft (DESIGN §9): 3 distinct cards per draft, a rarity roll per slot (Common 60 /
## Uncommon 30 / Rare 10), pity (after 3 drafts in a row without a Rare, slot 3 is Rare), maxed
## upgrades excluded, Rebuild City only while a city is down (it takes slot 1 with 50 % chance when
## ≥ 2 are down) and one reroll per run. It draws only from its own RNG, seeded by the run seed
## (Daily Strike runs use the daily seed), so the same run gives the same offers whatever happens
## in battle.
## When the rolled rarity has nothing left to offer, the slot falls back to the next rarity in the
## order Common → Uncommon → Rare (wrapping).

const SEED_SALT := 0xD7AF7
## Instant-effect param that marks a card as "only while a city is down" (Rebuild City).
const REBUILD_KEY := "rebuild_cities"

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var pool: Array[UpgradeDef] = []
var rerolls_left: int = Catalog.DRAFT_REROLLS_PER_RUN
## Drafts in a row whose offer had no Rare.
var rareless_streak: int = 0
var drafts: int = 0
## The cards on the table right now.
var current: Array[UpgradeDef] = []
## Tests measure the raw rarity roll with pity off.
var pity_enabled: bool = true

var _streak_before: int = 0


func _init(run_seed: int = 1, upgrade_pool: Array[UpgradeDef] = []) -> void:
	rng.seed = hash([run_seed, SEED_SALT])
	pool = upgrade_pool if not upgrade_pool.is_empty() else Catalog.upgrades()


## Opens a new draft and returns its offer.
func offer(mods: Modifiers, cities_down: int) -> Array[UpgradeDef]:
	drafts += 1
	_streak_before = rareless_streak
	_deal(mods, cities_down)
	return current


func can_reroll() -> bool:
	return rerolls_left > 0 and not current.is_empty()


## Replaces the current offer (once per run). The pity state is the one this draft opened with.
func reroll(mods: Modifiers, cities_down: int) -> Array[UpgradeDef]:
	if not can_reroll():
		return current
	rerolls_left -= 1
	rareless_streak = _streak_before
	_deal(mods, cities_down)
	return current


## Takes card `index` off the table. Returns null for a bad index.
func take(index: int) -> UpgradeDef:
	if index < 0 or index >= current.size():
		return null
	var pick := current[index]
	current = []
	return pick


func _deal(mods: Modifiers, cities_down: int) -> void:
	var pity := pity_enabled and rareless_streak >= Catalog.DRAFT_PITY_DRAFTS
	current = _generate(mods, cities_down, pity)
	var has_rare := false
	for d: UpgradeDef in current:
		if d.rarity == UpgradeDef.Rarity.RARE:
			has_rare = true
	rareless_streak = 0 if has_rare else rareless_streak + 1


func _generate(mods: Modifiers, cities_down: int, pity: bool) -> Array[UpgradeDef]:
	var picks: Array[UpgradeDef] = []
	if cities_down >= Catalog.DRAFT_REBUILD_SLOT1_MIN_DOWN:
		if rng.randf() < Catalog.DRAFT_REBUILD_SLOT1_CHANCE:
			var rebuild := _first_rebuild(mods)
			if rebuild != null:
				picks.append(rebuild)
	while picks.size() < Catalog.DRAFT_OFFER_SIZE:
		var slot := picks.size()
		var rarity := UpgradeDef.Rarity.RARE if pity and slot == Catalog.DRAFT_OFFER_SIZE - 1 else roll_rarity()
		var pick: UpgradeDef = null
		for step: int in UpgradeDef.Rarity.size():
			var r := ((rarity as int) + step) % UpgradeDef.Rarity.size()
			var options := candidates(r as UpgradeDef.Rarity, mods, cities_down, picks)
			if not options.is_empty():
				pick = options[rng.randi_range(0, options.size() - 1)]
				break
		if pick == null:
			break
		picks.append(pick)
	return picks


## Rarity for one slot by the 60/30/10 weights.
func roll_rarity() -> UpgradeDef.Rarity:
	var total := 0.0
	for w: float in Catalog.DRAFT_RARITY_WEIGHTS:
		total += w
	var roll := rng.randf() * total
	for i: int in Catalog.DRAFT_RARITY_WEIGHTS.size():
		roll -= Catalog.DRAFT_RARITY_WEIGHTS[i]
		if roll < 0.0:
			return i as UpgradeDef.Rarity
	return UpgradeDef.Rarity.RARE


## Cards of `rarity` that may be offered now, in pool order.
func candidates(rarity: UpgradeDef.Rarity, mods: Modifiers, cities_down: int,
		taken: Array[UpgradeDef]) -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	for d: UpgradeDef in pool:
		if d.rarity != rarity or taken.has(d) or mods.is_maxed(d):
			continue
		if is_rebuild(d) and cities_down <= 0:
			continue
		out.append(d)
	return out


static func is_rebuild(d: UpgradeDef) -> bool:
	return Modifiers.instant(d, REBUILD_KEY) > 0


func _first_rebuild(mods: Modifiers) -> UpgradeDef:
	for d: UpgradeDef in pool:
		if is_rebuild(d) and not mods.is_maxed(d):
			return d
	return null


func hash_parts() -> Array:
	var ids: Array[StringName] = []
	for d: UpgradeDef in current:
		ids.append(d.id)
	return [rng.state, rerolls_left, rareless_streak, drafts, ids]

extends NeonTestCase
## S3.1: the upgrade draft (DESIGN §9): rarity weights, distinct cards, max stacks, Rebuild City
## rules, pity, the reroll limit and seeding.

const SEED := 4242
const OFFERS := 10_000


func _ids(cards: Array[UpgradeDef]) -> PackedStringArray:
	var out := PackedStringArray()
	for d: UpgradeDef in cards:
		out.append(str(d.id))
	return out


func test_catalog_has_sixteen_upgrades() -> void:
	var all := Catalog.upgrades()
	expect_eq(all.size(), 16, "16 upgrades")
	var by_rarity: Array[int] = [0, 0, 0]
	var ids: Dictionary = {}
	for d: UpgradeDef in all:
		by_rarity[d.rarity] += 1
		ids[d.id] = true
		expect_false(d.describe().contains("{"), "%s card text fully formatted: %s" % [d.id, d.describe()])
		expect_false(d.tags.is_empty(), "%s has a synergy tag" % d.id)
	expect_eq(ids.size(), 16, "ids are unique")
	expect_eq(by_rarity, [5, 6, 5] as Array[int], "5 common / 6 uncommon / 5 rare")
	expect_true(Catalog.upgrade(&"rebuild_city").is_unlimited(), "Rebuild City has no max")
	expect_eq(Catalog.upgrade(&"wide_warheads").describe(), "Blast radius x1.25 for every battery.", "real numbers")
	expect_true(Catalog.upgrade(&"overclock").trade_off, "Overclock is the trade-off card")


func test_rarity_weights_within_two_percent() -> void:
	var draft := Draft.new(SEED)
	draft.pity_enabled = false
	var mods := Modifiers.new()
	var counts: Array[int] = [0, 0, 0]
	var cards := 0
	for _i: int in OFFERS:
		for d: UpgradeDef in draft.offer(mods, 0):
			counts[d.rarity] += 1
			cards += 1
	expect_eq(cards, OFFERS * 3, "3 cards per offer")
	var want: Array[float] = [0.6, 0.3, 0.1]
	for r: int in 3:
		expect_near(float(counts[r]) / float(cards), want[r], 0.02, "rarity %d share" % r)


func test_offers_are_distinct() -> void:
	var draft := Draft.new(SEED)
	var mods := Modifiers.new()
	for i: int in 2000:
		var offer := draft.offer(mods, i % 4)
		var seen: Dictionary = {}
		for d: UpgradeDef in offer:
			seen[d.id] = true
		if not expect_eq(seen.size(), offer.size(), "offer %d has no duplicates %s" % [i, _ids(offer)]):
			return
		expect_eq(offer.size(), 3, "3 cards")


func test_max_stacks_excluded() -> void:
	var draft := Draft.new(SEED)
	var mods := Modifiers.new()
	for _i: int in 3:
		expect_true(mods.add(Catalog.upgrade(&"wide_warheads")), "stack wide warheads")
	expect_false(mods.add(Catalog.upgrade(&"wide_warheads")), "a 4th stack is refused")
	expect_true(mods.add(Catalog.upgrade(&"proximity_fuzes")), "one fuze stack")
	expect_eq(mods.stacks_of(&"wide_warheads"), 3, "3 stacks owned")
	for i: int in 3000:
		for d: UpgradeDef in draft.offer(mods, 0):
			if d.id == &"wide_warheads" or d.id == &"proximity_fuzes":
				fail("maxed %s offered in draft %d" % [d.id, i])
				return


func test_rebuild_only_when_a_city_is_down() -> void:
	var mods := Modifiers.new()
	var none := Draft.new(SEED)
	for _i: int in 3000:
		for d: UpgradeDef in none.offer(mods, 0):
			if Draft.is_rebuild(d):
				fail("Rebuild offered with every city standing")
				return
	var one := Draft.new(SEED)
	var seen_one := 0
	var slot1_one := 0
	for _i: int in 3000:
		var offer := one.offer(mods, 1)
		for k: int in offer.size():
			if Draft.is_rebuild(offer[k]):
				seen_one += 1
				if k == 0:
					slot1_one += 1
	expect_gt(float(seen_one), 0.0, "Rebuild appears when one city is down")
	var two := Draft.new(SEED)
	var slot1_two := 0
	for _i: int in 3000:
		var offer := two.offer(mods, 2)
		if Draft.is_rebuild(offer[0]):
			slot1_two += 1
	# Slot 1 with ≥ 2 down: 50 % forced plus the ordinary common roll (~12 %) → ~56 %.
	expect_near(float(slot1_two) / 3000.0, 0.56, 0.04, "slot-1 Rebuild with two cities down")
	expect_lt(float(slot1_one) / 3000.0, 0.2, "no slot-1 rule with only one city down")


func test_pity_after_three_rareless_drafts() -> void:
	var draft := Draft.new(SEED)
	var mods := Modifiers.new()
	var fired := 0
	for i: int in 3000:
		var streak := draft.rareless_streak
		var offer := draft.offer(mods, 0)
		if streak >= 3:
			fired += 1
			if not expect_eq(offer[2].rarity, UpgradeDef.Rarity.RARE, "draft %d after %d rare-less drafts: slot 3 Rare" % [i, streak]):
				return
		var has_rare := false
		for d: UpgradeDef in offer:
			has_rare = has_rare or d.rarity == UpgradeDef.Rarity.RARE
		expect_eq(draft.rareless_streak, 0 if has_rare else streak + 1, "streak bookkeeping")
	expect_gt(float(fired), 100.0, "pity fired often over 3000 drafts")


func test_one_reroll_per_run() -> void:
	var draft := Draft.new(SEED)
	var mods := Modifiers.new()
	var first := _ids(draft.offer(mods, 0))
	expect_true(draft.can_reroll(), "a reroll is available")
	var second := _ids(draft.reroll(mods, 0))
	expect_eq(draft.rerolls_left, 0, "used up")
	expect_false(draft.can_reroll(), "no second reroll")
	var third := _ids(draft.reroll(mods, 0))
	expect_eq(third, second, "a refused reroll keeps the offer")
	expect_eq(draft.drafts, 1, "a reroll is not a new draft")
	draft.offer(mods, 0)
	expect_false(draft.can_reroll(), "still none next draft (once per run)")
	expect_true(first.size() == 3 and second.size() == 3, "full offers")


func test_same_seed_same_offers() -> void:
	var a := Draft.new(SEED)
	var b := Draft.new(SEED)
	var c := Draft.new(SEED + 1)
	var mods := Modifiers.new()
	var differs := false
	for i: int in 50:
		var oa := _ids(a.offer(mods, i % 3))
		expect_eq(_ids(b.offer(mods, i % 3)), oa, "draft %d identical" % i)
		differs = differs or _ids(c.offer(mods, i % 3)) != oa
	expect_true(differs, "another seed gives other offers")


func test_pick_applies_through_the_sim() -> void:
	var sim := BattleSim.new(SEED)
	sim.cities[2].alive = false
	sim.cities[4].alive = false
	var offer := sim.open_draft()
	expect_eq(offer.size(), 3, "an offer")
	var stacks_before := sim.mods.stack_list.size()
	var pick := sim.pick_draft(0)
	expect_true(pick != null, "picked")
	expect_eq(sim.mods.stack_list.size(), stacks_before + 1, "one stack added")
	expect_true(sim.draft.current.is_empty(), "the table is cleared")
	expect_true(sim.pick_draft(0) == null, "nothing left to pick")
	var rebuild := sim.apply_upgrade(Catalog.upgrade(&"rebuild_city"))
	expect_true(rebuild, "Rebuild applies (unlimited)")
	expect_true(sim.cities[2].alive, "the lowest-index destroyed city stands again")

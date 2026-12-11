extends NeonTestCase
## S2.7: AutoPilot skill presets and battery heuristics (DESIGN §17), and the boss-wave resupply
## (DESIGN §4).

const FLAK := 0
const PLASMA := 1
const RAIL := 2


func _put(sim: BattleSim, def: EnemyDef, at: Vector2) -> SimEnemy:
	var e := sim.spawn_enemy(def, at.x, SimEnemy.TargetKind.CITY, 0, 0.0)
	e.pos = at
	return e


func _bot(id: StringName) -> AutoPilot:
	return AutoPilot.new(7, Catalog.bot_skill(id))


# ---------------------------------------------------------------- presets

func test_presets_follow_design() -> void:
	var novice := Catalog.bot_skill(&"novice")
	var veteran := Catalog.bot_skill(&"veteran")
	var ace := Catalog.bot_skill(&"ace")
	expect_eq([novice.reaction, novice.aim_sigma], [0.45, 22.0], "novice 0.45 s / 22 px")
	expect_eq([veteran.reaction, veteran.aim_sigma], [0.25, 10.0], "veteran 0.25 s / 10 px")
	expect_eq([ace.reaction, ace.aim_sigma], [0.12, 4.0], "ace 0.12 s / 4 px")
	expect_eq(novice.priority, BotSkillDef.Priority.NEAREST, "novice shoots the nearest threat")
	expect_eq(veteran.priority, BotSkillDef.Priority.TIME_TO_IMPACT, "veteran ranks by time to impact")
	expect_eq(novice.battery_choice, BotSkillDef.BatteryChoice.AUTO, "novice uses AUTO")
	expect_eq(veteran.battery_choice, BotSkillDef.BatteryChoice.SENSIBLE, "veteran chooses sensibly")
	expect_eq(ace.battery_choice, BotSkillDef.BatteryChoice.SPECIALIST, "ace specialises")
	expect_false(novice.tracks_hidden, "novice loses hidden gliders")
	expect_true(ace.tracks_hidden, "ace tracks hidden gliders")
	expect_eq(Catalog.bot_skill(&"nonsense").id, &"veteran", "unknown ids fall back to veteran")


# ---------------------------------------------------------------- battery choice

func test_specialist_battery_by_threat() -> void:
	var sim := BattleSim.new(1)
	var bot := _bot(&"ace")
	var lone := _put(sim, Catalog.icbm(), Vector2(720.0, 500.0))
	expect_eq(bot.pick_battery(sim, lone), FLAK, "a lone ICBM gets Flak, even over the centre")
	var bunker := _put(sim, Catalog.bunker(), Vector2(200.0, 300.0))
	expect_eq(bot.pick_battery(sim, bunker), RAIL, "armour gets Twin-Rail")
	var glider := _put(sim, Catalog.stealth(), Vector2(1000.0, 650.0))
	expect_eq(bot.pick_battery(sim, glider), RAIL, "stealth gets Twin-Rail")
	_put(sim, Catalog.icbm(), Vector2(740.0, 520.0))
	expect_eq(bot.pick_battery(sim, lone), PLASMA, "a cluster gets Plasma")
	var boss := sim.spawn_enemy(Catalog.mothership(), 720.0, SimEnemy.TargetKind.CITY, -1, 1.0)
	boss.pos = Vector2(400.0, Catalog.MOTHERSHIP_Y)
	expect_eq(bot.pick_battery(sim, boss), PLASMA, "bosses get Plasma (damage 2)")


func test_specialist_falls_back_to_auto() -> void:
	var sim := BattleSim.new(2)
	var bot := _bot(&"ace")
	var bunker := _put(sim, Catalog.bunker(), Vector2(1250.0, 300.0))
	sim.batteries[RAIL].ammo = 0
	expect_eq(bot.pick_battery(sim, bunker), sim.auto_battery(bunker.pos), "Rail dry → AUTO")
	expect_eq(sim.auto_battery(bunker.pos), PLASMA, "AUTO picks the nearest ready (Plasma)")
	for b: SimBattery in sim.batteries:
		b.ammo = 0
	expect_eq(bot.pick_battery(sim, bunker), -1, "nothing ready → no battery")


func test_sensible_battery_choice() -> void:
	var sim := BattleSim.new(3)
	var bot := _bot(&"veteran")
	var lone := _put(sim, Catalog.icbm(), Vector2(200.0, 500.0))
	expect_eq(bot.pick_battery(sim, lone), FLAK, "a lone ICBM: AUTO (Flak nearest)")
	var bunker := _put(sim, Catalog.bunker(), Vector2(180.0, 200.0))
	expect_eq(bot.pick_battery(sim, bunker), RAIL, "no single-damage Flak on armour")
	var mid_bunker := _put(sim, Catalog.bunker(), Vector2(720.0, 200.0))
	expect_eq(bot.pick_battery(sim, mid_bunker), PLASMA, "armour over Plasma: AUTO is fine")
	var pair := _put(sim, Catalog.icbm(), Vector2(1100.0, 600.0))
	_put(sim, Catalog.icbm(), Vector2(1120.0, 610.0))
	expect_eq(bot.pick_battery(sim, pair), RAIL, "two together isn't a cluster for the veteran")
	_put(sim, Catalog.icbm(), Vector2(1090.0, 630.0))
	expect_eq(bot.pick_battery(sim, pair), PLASMA, "three together is")


func test_auto_skill_uses_the_sim_rule() -> void:
	var sim := BattleSim.new(4)
	var bot := _bot(&"novice")
	var bunker := _put(sim, Catalog.bunker(), Vector2(180.0, 200.0))
	expect_eq(bot.pick_battery(sim, bunker), sim.auto_battery(bunker.pos), "novice = AUTO")


# ---------------------------------------------------------------- stealth tracking

func _glider_shots(id: StringName, hidden: bool) -> int:
	var sim := BattleSim.new(5)
	var skill := Catalog.bot_skill(id)
	skill.reaction = 0.0
	var bot := AutoPilot.new(5, skill)
	var g := _put(sim, Catalog.stealth(), Vector2(600.0, 500.0)) as SimGlider
	var visible_ticks := roundi(Catalog.STEALTH_VISIBLE_SECONDS / BattleSim.DT)
	g.age_ticks = visible_ticks + 5 if hidden else 5
	expect_eq(g.is_visible(), not hidden, "glider visibility set up")
	return bot.think(sim).size()


func test_novice_ignores_hidden_gliders() -> void:
	expect_eq(_glider_shots(&"novice", true), 0, "novice doesn't shoot a hidden glider")
	expect_eq(_glider_shots(&"novice", false), 1, "novice shoots a visible glider")
	expect_eq(_glider_shots(&"ace", true), 1, "ace tracks a hidden glider")


# ---------------------------------------------------------------- boss-wave resupply

func test_boss_wave_resupply() -> void:
	var sim := BattleSim.new(6)
	sim.start_wave(10, [] as Array[SimSpawn])
	var boss := sim.spawn_enemy(Catalog.mothership(), 720.0, SimEnemy.TargetKind.CITY, -1, 1.0)
	for b: SimBattery in sim.batteries:
		b.ammo = 0
	sim.batteries[RAIL].offline = true
	var period := roundi(Catalog.BOSS_RESUPPLY_SECONDS / BattleSim.DT)
	sim.run_ticks(period - 1)
	expect_eq(sim.batteries[FLAK].ammo, 0, "nothing before %d ticks" % period)
	sim.drain_events()
	sim.step()
	expect_eq(sim.batteries[FLAK].ammo, 1, "Flak +1 after %d ticks" % period)
	expect_eq(sim.batteries[PLASMA].ammo, 1, "Plasma +1")
	expect_eq(sim.batteries[RAIL].ammo, 0, "an offline battery gets nothing")
	var resupplies := 0
	for ev: SimEvent in sim.drain_events():
		if ev.type == SimEvent.Type.RESUPPLY:
			resupplies += 1
	expect_eq(resupplies, 2, "one RESUPPLY event per battery topped up")
	sim.batteries[PLASMA].ammo = sim.batteries[PLASMA].def.ammo
	sim.run_ticks(period)
	expect_eq(sim.batteries[PLASMA].ammo, sim.batteries[PLASMA].def.ammo, "never above the wave load")
	boss.hp = 0
	sim.enemies.clear()
	var flak := sim.batteries[FLAK].ammo
	sim.run_ticks(period * 2)
	expect_eq(sim.batteries[FLAK].ammo, flak, "no resupply once the boss is gone")


func test_no_resupply_on_regular_waves() -> void:
	var sim := BattleSim.new(7)
	var plan: Array[SimSpawn] = []
	sim.start_wave(3, plan)
	_put(sim, Catalog.icbm(), Vector2(720.0, 100.0)).speed = 0.0
	sim.batteries[FLAK].ammo = 0
	sim.run_ticks(roundi(Catalog.BOSS_RESUPPLY_SECONDS / BattleSim.DT) * 3)
	expect_eq(sim.batteries[FLAK].ammo, 0, "no boss, no resupply")


# ---------------------------------------------------------------- drafting (S3.6)

func _offer(ids: Array[StringName]) -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	for id: StringName in ids:
		out.append(Catalog.upgrade(id))
	return out


func test_draft_styles_follow_skill() -> void:
	expect_eq(Catalog.bot_skill(&"novice").draft_style, BotSkillDef.DraftStyle.FIRST, "novice picks blind")
	expect_eq(Catalog.bot_skill(&"veteran").draft_style, BotSkillDef.DraftStyle.STATS, "veteran trusts the numbers")
	expect_eq(Catalog.bot_skill(&"ace").draft_style, BotSkillDef.DraftStyle.EXPERT, "ace drafts expertly")
	for table: Dictionary in [Catalog.BOT_CARD_VALUES_STATS, Catalog.BOT_CARD_VALUES_EXPERT]:
		for id: StringName in table.keys():
			expect_true(Catalog.upgrade(id) != null, "card value %s names a real upgrade" % id)
		expect_eq(table.size(), Catalog.upgrades().size(), "every upgrade has a bot value")


func test_choose_card_by_style() -> void:
	var sim := BattleSim.new(11)
	var offer := _offer([&"hot_propellant", &"overwatch_radar", &"deep_magazines"])
	expect_eq(_bot(&"novice").choose_card(sim, offer), 0, "novice takes the left-most card")
	expect_eq(_bot(&"veteran").choose_card(sim, offer), 2, "veteran takes Deep Magazines")
	expect_eq(_bot(&"ace").choose_card(sim, offer), 2, "ace takes Deep Magazines")
	var systems := _offer([&"deep_magazines", &"ciws_turret", &"hot_propellant"])
	expect_eq(_bot(&"veteran").choose_card(sim, systems), 0, "veteran prefers ammo to a turret")
	expect_eq(_bot(&"ace").choose_card(sim, systems), 1, "ace takes the ammo-free CIWS")
	var empty: Array[UpgradeDef] = []
	expect_eq(_bot(&"ace").choose_card(sim, empty), -1, "an empty offer has no pick")


func test_rebuild_value_grows_with_losses() -> void:
	var sim := BattleSim.new(11)
	var offer := _offer([&"rebuild_city", &"rapid_loaders", &"hot_propellant"])
	var vet := _bot(&"veteran")
	expect_eq(vet.choose_card(sim, offer), 1, "no city down: Rapid Loaders over Rebuild")
	sim.cities[0].alive = false
	sim.cities[1].alive = false
	expect_eq(vet.choose_card(sim, offer), 0, "two cities down: Rebuild first")


func test_ace_discounts_stacks_and_rerolls_weak_offers() -> void:
	var sim := BattleSim.new(11)
	var ace := _bot(&"ace")
	var offer := _offer([&"wide_warheads", &"cluster_flak", &"hot_propellant"])
	expect_eq(ace.choose_card(sim, offer), 0, "fresh: Wider Warheads (8) over Cluster Flak (7)")
	sim.apply_upgrade(Catalog.upgrade(&"wide_warheads"))
	sim.apply_upgrade(Catalog.upgrade(&"wide_warheads"))
	expect_eq(ace.choose_card(sim, offer), 1, "two stacks owned: Cluster Flak wins")
	var weak := _offer([&"overwatch_radar", &"hot_propellant", &"proximity_fuzes"])
	sim.open_draft()
	expect_true(ace.wants_reroll(sim, weak), "the ace rerolls a weak offer")
	expect_false(ace.wants_reroll(sim, offer), "but keeps a good one")
	expect_false(_bot(&"veteran").wants_reroll(sim, weak), "the veteran never rerolls")
	sim.draft.rerolls_left = 0
	expect_false(ace.wants_reroll(sim, weak), "no reroll left: no reroll")

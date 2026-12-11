extends NeonTestCase
## S3.1: the Modifiers aggregate (DESIGN §9): recomputed from the owned stack list, stacking rules,
## and the effective battery tuning every system reads.

const FLAK := 0
const PLASMA := 1
const RAIL := 2


func test_default_is_no_upgrades() -> void:
	var m := Modifiers.new()
	expect_eq(m.blast_mult, 1.0, "blast")
	expect_eq(m.cooldown_mult, 1.0, "cooldown")
	expect_eq(m.ammo_add, 0, "ammo")
	expect_false(m.radar, "radar off")
	for w: WeaponDef in Catalog.weapons():
		var e := m.effective_weapon(w)
		expect_eq(e.blast_radius, w.blast_radius, "%s radius unchanged" % w.id)
		expect_eq(e.ammo, w.ammo, "%s ammo unchanged" % w.id)
		expect_eq(e.warheads, w.warheads, "%s warheads unchanged" % w.id)


func test_mult_stacks_multiply_and_adds_add() -> void:
	var m := Modifiers.new()
	for _i: int in 3:
		m.add(Catalog.upgrade(&"wide_warheads"))
		m.add(Catalog.upgrade(&"deep_magazines"))
	expect_near(m.blast_mult, 1.25 * 1.25 * 1.25, 0.0001, "×1.25 three times")
	expect_eq(m.ammo_add, 9, "+3 × 3")
	expect_eq(m.rail_ammo_add, 6, "+2 × 3")
	m.add(Catalog.upgrade(&"overclock"))
	expect_near(m.blast_mult, 1.25 * 1.25 * 1.25 * 1.4, 0.0001, "overclock multiplies in")
	expect_near(m.ammo_mult, 0.75, 0.0001, "overclock ammo ×0.75")
	var flak := m.effective_weapon(Catalog.weapons()[FLAK])
	expect_eq(flak.ammo, roundi((14.0 + 9.0) * 0.75), "Flak ammo = round((14 + 9) × 0.75)")


func test_recompute_from_stack_list() -> void:
	var m := Modifiers.new()
	m.add(Catalog.upgrade(&"rapid_loaders"))
	m.add(Catalog.upgrade(&"city_shields"))
	m.add(Catalog.upgrade(&"city_shields"))
	m.stack_list.remove_at(0)
	m.recompute()
	expect_eq(m.cooldown_mult, 1.0, "removed stack no longer counts")
	expect_eq(m.shield_hits_add, 2, "two shield stacks")
	expect_eq(m.owned().size(), 1, "one distinct upgrade owned")


func test_settings_and_flags() -> void:
	var m := Modifiers.new()
	m.add(Catalog.upgrade(&"rail_overcharge"))
	m.add(Catalog.upgrade(&"overwatch_radar"))
	m.add(Catalog.upgrade(&"emp_hardening"))
	m.add(Catalog.upgrade(&"chain_arcs"))
	m.add(Catalog.upgrade(&"chain_arcs"))
	expect_true(m.radar, "radar on")
	expect_true(m.emp_immune, "EMP immune")
	expect_eq(m.drone_burst_radius, 90.0, "drone burst radius")
	expect_eq(m.arcs_add, 2, "two arcs")
	expect_eq(m.arc_range, 140.0, "arc range is a setting, not summed")
	var rail := m.effective_weapon(Catalog.weapons()[RAIL])
	expect_eq(rail.warheads, 3, "3 warheads")
	expect_eq(rail.kill_score_mult, 2.0, "Rail kills ×2.0")


func test_every_param_is_known() -> void:
	for d: UpgradeDef in Catalog.upgrades():
		for key: Variant in d.params:
			var k := str(key)
			var known := k in Modifiers.MULT_KEYS or k in Modifiers.ADD_KEYS or k in Modifiers.SET_KEYS \
				or k in Modifiers.INSTANT_KEYS or k in Modifiers.DISPLAY_KEYS
			expect_true(known, "%s param %s is a Modifiers key" % [d.id, k])


func test_sim_batteries_read_the_aggregate() -> void:
	var sim := BattleSim.new(7)
	sim.apply_upgrade(Catalog.upgrade(&"plasma_afterburn"))
	var plasma := sim.batteries[PLASMA].def
	expect_near(plasma.hold, 1.4 + 0.7, 0.0001, "Plasma hold +0.7 s")
	expect_near(plasma.blast_radius, 118.0 * 1.2, 0.0001, "Plasma radius ×1.2")
	expect_near(sim.batteries[FLAK].def.blast_radius, 64.0, 0.0001, "Flak untouched by afterburn")
	expect_near(sim.weapons[PLASMA].hold, 1.4, 0.0001, "base defs never change")

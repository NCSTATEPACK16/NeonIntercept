extends NeonTestCase
## S1.4: any-aspect layout. Playfield fit and centred, HUD inside the safe rect, top-left 120×80
## free of Controls, and procedural cities are unique.

const WINDOWS: Array[Vector2] = [
	Vector2(1440.0, 1080.0), Vector2(1920.0, 1080.0), Vector2(2732.0, 2048.0),
	Vector2(1180.0, 820.0), Vector2(900.0, 1200.0),
]
const WINDOW_CONTROLS_ZONE := Rect2(0.0, 0.0, 120.0, 80.0)


func test_logical_size_matches_expand_rules() -> void:
	expect_eq(PlayfieldLayout.logical_size(Vector2(1440.0, 1080.0)), Vector2(1440.0, 1080.0), "4:3")
	expect_eq(PlayfieldLayout.logical_size(Vector2(1920.0, 1080.0)), Vector2(1920.0, 1080.0), "16:9 widens")
	var tall := PlayfieldLayout.logical_size(Vector2(900.0, 1200.0))
	expect_near(tall.x, 1440.0, 0.01, "portrait keeps the width")
	expect_near(tall.y, 1920.0, 0.01, "portrait adds sky")
	for w: Vector2 in WINDOWS:
		var l := PlayfieldLayout.logical_size(w)
		expect_true(l.x >= 1439.99 and l.y >= 1079.99, "logical canvas never smaller than the playfield at %s" % w)
		expect_near(l.x / l.y, w.x / w.y, 0.001, "aspect preserved at %s" % w)


func test_playfield_inside_visible_rect_at_every_size() -> void:
	var weapons := Catalog.weapons()
	for w: Vector2 in WINDOWS:
		var view := PlayfieldLayout.world_view_rect(PlayfieldLayout.logical_size(w))
		expect_near(view.get_center().x, Catalog.FIELD_SIZE.x * 0.5, 0.01, "centred horizontally at %s" % w)
		expect_near(view.end.y, Catalog.FIELD_SIZE.y, 0.01, "ground on the bottom edge at %s" % w)
		expect_true(view.encloses(Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)), "whole playfield visible at %s" % w)
		for wd: WeaponDef in weapons:
			var silo := Rect2(wd.silo_x - Catalog.SILO_TAP_HALF_WIDTH, Catalog.SILO_TAP_TOP_Y,
				Catalog.SILO_TAP_HALF_WIDTH * 2.0, Catalog.GROUND_Y - Catalog.SILO_TAP_TOP_Y)
			expect_true(view.encloses(silo), "%s silo visible at %s" % [wd.id, w])
		for cx: float in Catalog.CITY_XS:
			var city := Rect2(cx - Catalog.CITY_HALF_WIDTH, Catalog.CITY_BASE_Y - 90.0, Catalog.CITY_HALF_WIDTH * 2.0, 90.0)
			expect_true(view.encloses(city), "city at %.0f visible at %s" % [cx, w])


func _hud_controls(node: Node, out: Array[Control]) -> void:
	for child: Node in node.get_children():
		var c := child as Control
		if c != null:
			out.append(c)
		_hud_controls(child, out)


func _check_hud(main: Main, logical: Vector2, safe: Rect2, label: String) -> void:
	main.apply_layout(logical, safe)
	expect_true(main.camera.position.is_equal_approx(PlayfieldLayout.camera_center(logical)), "%s camera centre" % label)
	expect_eq(main.hud.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s HUD root never eats taps" % label)
	var controls: Array[Control] = []
	_hud_controls(main.hud, controls)
	expect_true(controls.size() >= 4, "%s HUD has its labels" % label)
	for c: Control in controls:
		var r := Rect2(c.position, c.size)
		expect_true(safe.encloses(r), "%s %s %s inside safe %s" % [label, c.name, r, safe])
		expect_false(r.intersects(WINDOW_CONTROLS_ZONE), "%s %s clear of the top-left 120x80" % [label, c.name])


func test_hud_inside_safe_rect_and_clear_of_window_controls() -> void:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main instantiates"):
		return
	await wait_frames(2)
	for w: Vector2 in WINDOWS:
		var logical := PlayfieldLayout.logical_size(w)
		_check_hud(main, logical, Rect2(Vector2.ZERO, logical), "full %s" % w)
		var notch := Rect2(Vector2(44.0, 24.0), logical - Vector2(88.0, 44.0))
		_check_hud(main, logical, notch, "inset %s" % w)
	var mapped := SafeArea.map_safe(Vector2(1554.0, 1080.0), Vector2(2360.0, 1640.0), Rect2(0.0, 48.0, 2360.0, 1572.0))
	expect_near(mapped.position.y, 48.0 * 1080.0 / 1640.0, 0.01, "safe area maps px to logical")
	expect_near(mapped.end.y, 1620.0 * 1080.0 / 1640.0, 0.01, "safe area bottom")


func test_city_skylines_are_unique_and_stable() -> void:
	var sim := BattleSim.new(99)
	var outlines: Array[PackedVector2Array] = []
	for c: SimCity in sim.cities:
		var a := CitySkyline.build(c.skyline_seed, Catalog.CITY_HALF_WIDTH)
		var b := CitySkyline.build(c.skyline_seed, Catalog.CITY_HALF_WIDTH)
		expect_eq(a.outline, b.outline, "skyline %d stable for its seed" % c.index)
		expect_true(a.outline.size() >= 6, "skyline %d has buildings" % c.index)
		for prev: PackedVector2Array in outlines:
			expect_true(prev != a.outline, "skyline %d unique" % c.index)
		outlines.append(a.outline)

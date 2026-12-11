class_name StructuresLayer
extends ViewLayer
## Cities (procedural skylines) and silos with ammo racks, reload arcs, arming bracket and state.

const EMP_SPARKS := 4
const EMP_SPARK_RATE := 14.0
const PIP_SIZE := Vector2(6.0, 10.0)
const PIP_GAP := 9.0
## Racks up to this many pips in one row; bigger magazines split evenly over two rows.
const MAX_PIPS_ONE_ROW := 8
const PIP_TOP := 1000.0
const LABEL_Y := 1066.0
const LABEL_SIZE := 15
const RELOAD_RADIUS := 34.0
const SILO_BASE_Y := 982.0
const SILO_TOP_Y := 956.0

## Rebuild City rise animation length, and the shield dome / CIWS turret shapes.
const RISE_SECONDS := 1.2
const DOME_RADIUS := 62.0
const DOME_ROWS := 3
const TURRET_BASE := 14.0
const TURRET_BARREL := 18.0

var _skylines: Array[CitySkyline] = []
var _skyline_seeds: Array[int] = []


func _draw() -> void:
	var s := sim()
	if s == null:
		return
	_ensure_skylines(s)
	for c: SimCity in s.cities:
		_draw_city(c, _skylines[c.index], _rise(s, c))
		if c.alive and c.shield > 0:
			_draw_dome(c)
	for b: SimBattery in s.batteries:
		_draw_silo(s, b)
	for k: int in s.mods.turret_count():
		_draw_turret(s, k)


## 0 → 1 over RISE_SECONDS after a Rebuild City (1 = standing).
func _rise(s: BattleSim, c: SimCity) -> float:
	if c.rebuilt_tick < 0:
		return 1.0
	return clampf(float(s.tick - c.rebuilt_tick) * BattleSim.DT / RISE_SECONDS, 0.0, 1.0)


## City Energy Shield: a hexagon-latticed dome over the skyline; brighter with 2 charges.
func _draw_dome(c: SimCity) -> void:
	var base := Vector2(c.x, Catalog.CITY_BASE_Y)
	var strength := 0.55 if c.shield <= 1 else 0.9
	var shimmer := 0.8 + 0.2 * sin(anim_time * 2.5 + float(c.index))
	var color := Color(Palette.SHIELD, strength * shimmer)
	var pts := PackedVector2Array()
	for i: int in 25:
		pts.append(base + Vector2.from_angle(PI + PI * float(i) / 24.0) * DOME_RADIUS)
	draw_colored_polygon(pts, Color(Palette.SHIELD, 0.07 * strength))
	Neon.polyline(self, pts, color, 0.6)
	for row: int in range(1, DOME_ROWS + 1):
		var r := DOME_RADIUS * float(row) / float(DOME_ROWS + 1)
		var a0 := PI + 0.15 * float(row)
		for k: int in 6:
			var a := a0 + PI * float(k) / 6.0
			if a > TAU:
				break
			draw_line(base + Vector2.from_angle(a) * r, base + Vector2.from_angle(a + PI / 12.0) * (r + 8.0),
				Color(Palette.SHIELD, 0.35 * strength * shimmer), 1.0, true)


## Auto-CIWS turret on its ridge mount, barrel tracking the nearest threat.
func _draw_turret(s: BattleSim, k: int) -> void:
	var at := BattleSim.turret_mount(k)
	var aim := Vector2.UP
	var best := s.mods.ciws_range * 1.5
	for e: SimEnemy in s.enemies:
		var d := e.pos.distance_to(at)
		if d < best and not e.def.is_boss():
			best = d
			aim = (e.pos - at).normalized()
	var body := PackedVector2Array([at + Vector2(-TURRET_BASE, 6.0), at + Vector2(-TURRET_BASE * 0.6, -6.0),
		at + Vector2(TURRET_BASE * 0.6, -6.0), at + Vector2(TURRET_BASE, 6.0)])
	draw_colored_polygon(body, Palette.TERRAIN_FILL)
	Neon.polyline(self, body, Palette.TRACER, 0.6)
	var pivot := at + Vector2(0.0, -6.0)
	Neon.line(self, pivot, pivot + aim * TURRET_BARREL, Palette.TRACER, 0.6)


func _ensure_skylines(s: BattleSim) -> void:
	var seeds: Array[int] = []
	for c: SimCity in s.cities:
		seeds.append(c.skyline_seed)
	if seeds == _skyline_seeds:
		return
	_skyline_seeds = seeds
	_skylines.clear()
	for c: SimCity in s.cities:
		_skylines.append(CitySkyline.build(c.skyline_seed, Catalog.CITY_HALF_WIDTH))


func _draw_city(c: SimCity, sky: CitySkyline, rise: float = 1.0) -> void:
	var base := Vector2(c.x, Catalog.CITY_BASE_Y)
	var xf := Transform2D(0.0, base)
	if c.alive and rise < 1.0:
		# Rebuild City: the skyline grows up out of its rubble, scaffold-bright.
		var grown := Transform2D(Vector2(1.0, 0.0), Vector2(0.0, maxf(rise, 0.02)), base)
		draw_colored_polygon(xf * sky.rubble, Color(Palette.TERRAIN_FILL, 0.95))
		draw_colored_polygon(grown * sky.outline, Color(Palette.TERRAIN_FILL, 0.95))
		Neon.polyline(self, grown * sky.outline, Palette.CITY_LINE.lerp(Palette.BLAST_CORE_A, 1.0 - rise), 0.8)
		return
	if c.alive:
		draw_colored_polygon(xf * sky.outline, Color(Palette.TERRAIN_FILL, 0.95))
		Neon.polyline(self, xf * sky.outline, Palette.CITY_LINE, 0.8)
		draw_multiline(xf * sky.windows, Color(Palette.CITY_WINDOW, 0.75), 2.0)
		Neon.polyline(self, xf * sky.antennas, Palette.CITY_LINE, 0.6)
		for tip: Vector2 in sky.tips:
			var blink := 0.5 + 0.5 * sin(anim_time * 3.0 + float(c.index))
			draw_circle(xf * tip, 2.0, Color(Palette.HUD_WARN, 0.4 + 0.6 * blink))
	else:
		draw_colored_polygon(xf * sky.rubble, Color(Palette.TERRAIN_FILL, 0.95))
		Neon.polyline(self, xf * sky.rubble, Palette.CITY_DEAD, 0.8)
		for i: int in range(1, sky.rubble.size() - 1, 2):
			var glow := 0.35 + 0.25 * sin(anim_time * 2.0 + float(i))
			draw_circle(xf * sky.rubble[i], 2.4, Color(Palette.BLAST_CORE_C, glow + 0.2))


func _silo_color(s: BattleSim, b: SimBattery) -> Color:
	if b.offline:
		return Palette.SILO_OFFLINE
	if b.is_emp_disabled():
		return Palette.SILO_EMP
	if run != null and run.selector.armed == b.index:
		return Palette.battery_color(b.def.kind)
	return Palette.SILO_LINE if b.ammo > 0 else Palette.CITY_DEAD


func _draw_silo(s: BattleSim, b: SimBattery) -> void:
	var x := b.x()
	var color := _silo_color(s, b)
	var body := PackedVector2Array([Vector2(x - 40.0, SILO_BASE_Y), Vector2(x - 24.0, SILO_TOP_Y),
		Vector2(x + 24.0, SILO_TOP_Y), Vector2(x + 40.0, SILO_BASE_Y)])
	draw_colored_polygon(body, Palette.TERRAIN_FILL)
	if b.offline:
		var broken := PackedVector2Array([Vector2(x - 40.0, SILO_BASE_Y), Vector2(x - 22.0, SILO_TOP_Y + 8.0),
			Vector2(x - 6.0, SILO_TOP_Y + 14.0), Vector2(x + 8.0, SILO_TOP_Y + 4.0), Vector2(x + 26.0, SILO_TOP_Y + 12.0),
			Vector2(x + 40.0, SILO_BASE_Y)])
		Neon.polyline(self, broken, color)
	else:
		Neon.polyline(self, body, color)
		# Radar dish on the roof.
		var dish_angle := sin(anim_time * 1.4 + float(b.index) * 2.0) * 0.5
		var dish_c := Vector2(x + 12.0, SILO_TOP_Y - 6.0)
		Neon.arc(self, dish_c, 7.0, PI + dish_angle, TAU + dish_angle, color, 0.6, 10)
		draw_line(dish_c, Vector2(x + 12.0, SILO_TOP_Y), color, 1.5, true)
		# Launch rail.
		Neon.line(self, Vector2(x - 8.0, SILO_TOP_Y), Vector2(x - 8.0, Catalog.LAUNCH_Y - 4.0), color, 0.6)
	var cd_total := s.cooldown_ticks_for(b.index)
	if b.cooldown_ticks > 0 and not b.offline:
		var f := b.reload_fraction(cd_total)
		Neon.arc(self, Vector2(x, SILO_BASE_Y - 8.0), RELOAD_RADIUS, PI, PI + PI * f, Palette.battery_color(b.def.kind), 0.6, 24)
	if b.is_emp_disabled():
		var left := float(b.emp_ticks) / (Catalog.EMP_DISABLE_SECONDS / BattleSim.DT)
		Neon.arc(self, Vector2(x, SILO_BASE_Y - 8.0), RELOAD_RADIUS + 6.0, -PI * 0.5, -PI * 0.5 + TAU * left,
			Palette.SILO_EMP, 0.6, 32)
		_draw_emp_sparks(x)
	if run != null and run.selector.armed == b.index:
		_draw_bracket(x, Palette.battery_color(b.def.kind))
	_draw_pips(b)
	_draw_label(s, b, color)


func _draw_bracket(x: float, color: Color) -> void:
	var pulse := 0.65 + 0.35 * sin(anim_time * 6.0)
	var c := Color(color, pulse)
	var l := x - 50.0
	var r := x + 50.0
	var t := SILO_TOP_Y - 18.0
	var btm := PIP_TOP + 2.0 * (PIP_SIZE.y + 4.0) + 2.0
	Neon.polyline(self, PackedVector2Array([Vector2(l + 12.0, t), Vector2(l, t), Vector2(l, btm), Vector2(l + 12.0, btm)]), c, 0.8)
	Neon.polyline(self, PackedVector2Array([Vector2(r - 12.0, t), Vector2(r, t), Vector2(r, btm), Vector2(r - 12.0, btm)]), c, 0.8)


func _draw_pips(b: SimBattery) -> void:
	var total := b.def.ammo
	var per_row := total if total <= MAX_PIPS_ONE_ROW else ceili(float(total) / 2.0)
	var color := Palette.battery_color(b.def.kind)
	for i: int in total:
		@warning_ignore("integer_division")
		var row := i / per_row
		var in_row := mini(per_row, total - row * per_row)
		var col := i % per_row
		var row_w := float(in_row) * PIP_GAP
		var px := b.x() - row_w * 0.5 + float(col) * PIP_GAP
		var py := PIP_TOP + float(row) * (PIP_SIZE.y + 4.0)
		var rect := Rect2(Vector2(px, py), PIP_SIZE)
		if i < b.ammo:
			draw_rect(rect.grow(1.5), Color(color, 0.25))
			draw_rect(rect, color)
		else:
			draw_rect(rect, Color(Palette.CITY_DEAD, 0.9), false, 1.0)


func _draw_label(s: BattleSim, b: SimBattery, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var text := "%d  %s" % [b.def.hotkey, b.def.display_name]
	var state := ""
	var state_color := Palette.HUD_TEXT
	if b.offline:
		state = "OFFLINE"
		state_color = Palette.SILO_OFFLINE
	elif b.is_emp_disabled():
		state = "EMP %.1f" % (float(b.emp_ticks) * BattleSim.DT)
		state_color = Palette.SILO_EMP
	elif b.ammo == 0:
		state = "EMPTY"
		state_color = Palette.HUD_WARN
	elif run != null and run.selector.armed == b.index:
		state = "ARMED"
		state_color = color
	if not state.is_empty():
		text = "%s  ·  %s" % [text, state]
	draw_string(font, Vector2(b.x() - 120.0, LABEL_Y), text, HORIZONTAL_ALIGNMENT_CENTER, 240.0, LABEL_SIZE,
		Color(state_color, 0.9))


## Crackling amber sparks jumping around a disabled silo (EMP Drone hit).
func _draw_emp_sparks(x: float) -> void:
	var frame := floori(anim_time * EMP_SPARK_RATE)
	for k: int in EMP_SPARKS:
		var h := hash([frame, k, x])
		var a := float(h % 628) / 100.0
		var r := 18.0 + float((h >> 10) % 22)
		var c := Vector2(x, SILO_BASE_Y - 14.0) + Vector2.from_angle(a) * r
		var mid := c + Vector2.from_angle(a + 1.7) * 6.0
		var end := mid + Vector2.from_angle(a - 0.9) * 7.0
		draw_polyline(PackedVector2Array([c, mid, end]), Color(Palette.SILO_EMP, 0.9), 1.5, true)

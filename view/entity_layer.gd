class_name EntityLayer
extends ViewLayer
## Enemies (one silhouette + trail per kind, DESIGN §6 "Read") and interceptors (bright tapered
## trails, target marks).

const ICBM_TIP := 11.0
const ICBM_BACK := 7.0
const ICBM_HALF := 5.0
const SMOKE_WIDTH := 3.0
const TRAIL_SAMPLES := 14
const TARGET_MARK := 6.0
const MIRV_CLUSTER := 11.0
const MIRV_SPIN := 1.6
const CHILD_SCALE := 0.85
const BUNKER_SIZE := 18.0
const GLIDER_SPAN := 17.0
const GLIDER_LEN := 12.0
const GLIDER_TRAIL_SAMPLES := 18
const DRONE_SIZE := 13.0
const ROTOR_RADIUS := 9.0
const ROTOR_SPIN := 14.0
const CARRIER_HULL: Array[Vector2] = [Vector2(-130.0, -8.0), Vector2(-96.0, -34.0), Vector2(-30.0, -42.0),
	Vector2(30.0, -42.0), Vector2(96.0, -34.0), Vector2(130.0, -8.0), Vector2(104.0, 16.0), Vector2(44.0, 30.0),
	Vector2(-44.0, 30.0), Vector2(-104.0, 16.0)]
const SHIELD_GAP := 12.0
const POD_SIDES := 6


func _ready() -> void:
	use_additive_blend()


func _draw() -> void:
	var s := sim()
	if s == null:
		return
	for e: SimEnemy in s.enemies:
		draw_enemy(e)
	for it: SimInterceptor in s.interceptors:
		_draw_interceptor(s, it)


func draw_enemy(e: SimEnemy) -> void:
	match e.def.kind:
		EnemyDef.Kind.MIRV:
			_draw_mirv(e)
		EnemyDef.Kind.MIRV_CHILD:
			_draw_smoke(e, Palette.ENEMY_MIRV, 0.8)
			_draw_arrowhead(e.pos, _dir(e), Palette.ENEMY_MIRV, CHILD_SCALE)
		EnemyDef.Kind.BUNKER:
			_draw_bunker(e)
		EnemyDef.Kind.STEALTH:
			_draw_glider(e as SimGlider)
		EnemyDef.Kind.EMP_DRONE:
			_draw_drone(e as SimDrone)
		EnemyDef.Kind.CARRIER:
			_draw_carrier(e as SimCarrier)
		_:
			_draw_smoke(e, Palette.ENEMY_ICBM, 1.0)
			_draw_arrowhead(e.pos, _dir(e), Palette.ENEMY_ICBM, 1.0)


func _dir(e: SimEnemy) -> Vector2:
	var d := e.heading()
	return d if d != Vector2.ZERO else Vector2.DOWN


func _draw_smoke(e: SimEnemy, color: Color, width_scale: float) -> void:
	var trail := PackedVector2Array([e.origin, e.origin.lerp(e.pos, 0.6), e.pos])
	var colors := PackedColorArray([Color(color, 0.0), Color(color, 0.12), Color(color, 0.45)])
	draw_polyline_colors(trail, colors, SMOKE_WIDTH * 2.5 * width_scale, true)
	draw_polyline_colors(trail, PackedColorArray([Color(color, 0.0), Color(color, 0.35), Color(color, 0.9)]), 1.2, true)


func _draw_arrowhead(at: Vector2, dir: Vector2, color: Color, scale: float) -> void:
	var perp := dir.orthogonal()
	var head := PackedVector2Array([at + dir * ICBM_TIP * scale, at - dir * ICBM_BACK * scale + perp * ICBM_HALF * scale,
		at - dir * (ICBM_BACK * 0.4 * scale), at - dir * ICBM_BACK * scale - perp * ICBM_HALF * scale])
	draw_colored_polygon(head, Color(color, 0.35))
	Neon.closed(self, head, color, 0.7)


## Amber tri-cluster: three small warheads circling a shared core, a thick amber trail and a
## ring that tightens as the split line nears.
func _draw_mirv(e: SimEnemy) -> void:
	var color := Palette.ENEMY_MIRV
	_draw_smoke(e, color, 1.4)
	var dir := _dir(e)
	var spin := anim_time * MIRV_SPIN
	for k: int in 3:
		var off := Vector2.from_angle(spin + TAU * float(k) / 3.0) * MIRV_CLUSTER * 0.55
		_draw_arrowhead(e.pos + off, dir, color, 0.8)
	draw_circle(e.pos, 3.0, Color(Palette.BLAST_CORE_B, 0.9))
	var mirv := e as SimMirv
	if mirv != null:
		var left := clampf((mirv.split_y() - e.pos.y) / mirv.split_y(), 0.0, 1.0)
		Neon.circle(self, e.pos, MIRV_CLUSTER + 4.0 + 22.0 * left, Color(color, 0.25 + 0.5 * (1.0 - left)), 0.45, 24)


## Orange armoured hexagon with plate seams; cracked plates (and sparks) after the first hit.
func _draw_bunker(e: SimEnemy) -> void:
	var color := Palette.ENEMY_BUNKER
	_draw_smoke(e, color, 1.8)
	var dir := _dir(e)
	var rot := dir.angle()
	var hex := PackedVector2Array()
	for k: int in 6:
		hex.append(e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0) * BUNKER_SIZE)
	draw_colored_polygon(hex, Color(color, 0.28))
	Neon.closed(self, hex, color, 0.9)
	var inner := PackedVector2Array()
	for k: int in 6:
		inner.append(e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0) * BUNKER_SIZE * 0.5)
	Neon.closed(self, inner, Color(color, 0.7), 0.5)
	draw_circle(e.pos + dir * 4.0, 2.5, Color(Palette.BLAST_CORE_B, 0.9))
	if e.is_damaged():
		var crack := Palette.BLAST_CORE_B
		for k: int in [0, 2, 4]:
			var a := e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0) * BUNKER_SIZE
			var mid := e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0 + 0.35) * BUNKER_SIZE * 0.55
			draw_polyline(PackedVector2Array([a, mid, e.pos]), Color(crack, 0.85), 1.5, true)
		var flick := 0.5 + 0.5 * sin(anim_time * 23.0 + float(e.id))
		draw_circle(e.pos - dir * BUNKER_SIZE, 2.0 + 2.0 * flick, Color(crack, 0.6 * flick))


## Grey chevron on a faint curved vapour trail. Off radar it vanishes, except for a flickering
## shimmer in the last 0.2 s before it reappears.
func _draw_glider(g: SimGlider) -> void:
	if g == null:
		return
	var color := Palette.ENEMY_STEALTH
	var dir := _dir(g)
	var perp := dir.orthogonal()
	var chevron := PackedVector2Array([g.pos - dir * GLIDER_LEN * 0.6 + perp * GLIDER_SPAN, g.pos + dir * GLIDER_LEN,
		g.pos - dir * GLIDER_LEN * 0.6 - perp * GLIDER_SPAN, g.pos - dir * GLIDER_LEN * 0.1])
	if g.is_visible():
		var pts := PackedVector2Array()
		for i: int in GLIDER_TRAIL_SAMPLES + 1:
			pts.append(g.point_at(g.u * float(i) / float(GLIDER_TRAIL_SAMPLES)))
		Neon.trail(self, pts, Color(color, 0.35), 4.0)
		draw_colored_polygon(chevron, Color(color, 0.3))
		Neon.closed(self, chevron, color, 0.8)
		draw_circle(g.pos + dir * 2.0, 2.0, Color(Palette.HUD_TEXT, 0.9))
	elif g.is_shimmering():
		var flick := 0.5 + 0.5 * sin(anim_time * 40.0 + float(g.id))
		var jitter := perp * sin(anim_time * 63.0) * 2.0
		var ghost := PackedVector2Array()
		for p: Vector2 in chevron:
			ghost.append(p + jitter)
		Neon.closed(self, ghost, Color(color, 0.25 + 0.3 * flick), 0.5)


## Green diamond with two spinning rotor arcs; a dashed line to its silo once it dives.
func _draw_drone(d: SimDrone) -> void:
	if d == null:
		return
	var color := Palette.ENEMY_EMP
	var diamond := PackedVector2Array([d.pos + Vector2(0.0, -DRONE_SIZE), d.pos + Vector2(DRONE_SIZE, 0.0),
		d.pos + Vector2(0.0, DRONE_SIZE), d.pos + Vector2(-DRONE_SIZE, 0.0)])
	draw_colored_polygon(diamond, Color(color, 0.25))
	Neon.closed(self, diamond, color, 0.8)
	draw_circle(d.pos, 3.0, Color(Palette.BLAST_CORE_A, 0.9))
	var spin := anim_time * ROTOR_SPIN + float(d.id)
	for side: float in [-1.0, 1.0]:
		var hub := d.pos + Vector2(side * (DRONE_SIZE + ROTOR_RADIUS * 0.6), -DRONE_SIZE * 0.6)
		Neon.arc(self, hub, ROTOR_RADIUS, spin * side, spin * side + PI * 0.7, color, 0.45, 10)
		Neon.arc(self, hub, ROTOR_RADIUS, spin * side + PI, spin * side + PI * 1.7, color, 0.45, 10)
	if d.diving:
		var to := d.target_point
		var n := 12
		for i: int in n:
			if i % 2 == 0:
				var a := d.pos.lerp(to, float(i) / float(n))
				var b := d.pos.lerp(to, float(i + 1) / float(n))
				draw_line(a, b, Color(color, 0.35), 1.5, true)
	else:
		var tail := d.pos - Vector2(d.direction, 0.0) * 46.0
		draw_line(tail, d.pos - Vector2(d.direction, 0.0) * DRONE_SIZE, Color(color, 0.25), 3.0, true)


## Magenta faceted hull, three hexagonal pods and a core under a rotating shield while pods stand.
func _draw_carrier(c: SimCarrier) -> void:
	if c == null:
		return
	var color := Palette.BOSS
	var hull := PackedVector2Array()
	for v: Vector2 in CARRIER_HULL:
		hull.append(c.pos + v)
	draw_colored_polygon(hull, Color(color, 0.18))
	Neon.closed(self, hull, color, 1.1)
	for k: int in [1, 2, 3, 4, 7, 8]:
		draw_line(c.pos, c.pos + CARRIER_HULL[k] * 0.8, Color(color, 0.35), 1.5, true)
	var thrust := 0.6 + 0.4 * sin(anim_time * 11.0)
	for x: float in [-60.0, 60.0]:
		var nozzle := c.pos + Vector2(x, -40.0)
		draw_line(nozzle, nozzle + Vector2(0.0, -14.0 * thrust), Color(Palette.BLAST_CORE_B, 0.6), 4.0, true)
	for p: BossPart in c.parts:
		if not p.is_core:
			_draw_pod(c, p, color)
	var core := c.core()
	var at := c.part_pos(core)
	var pulse := 0.5 + 0.5 * sin(anim_time * 5.0)
	draw_circle(at, core.radius, Color(color, 0.25 + 0.15 * pulse))
	draw_circle(at, core.radius * 0.45, Color(Palette.BLAST_CORE_A, 0.6 + 0.3 * pulse))
	Neon.circle(self, at, core.radius, color, 0.8, 32)
	_draw_hp_ticks(at + Vector2(0.0, -core.radius - 9.0), core.hp, core.max_hp, color)
	if c.is_shielded():
		var r := core.radius + SHIELD_GAP
		var spin := anim_time * 1.3
		for k: int in 6:
			var a := spin + TAU * float(k) / 6.0
			Neon.arc(self, at, r, a, a + TAU / 6.0 * 0.7, Color(Palette.CITY_LINE, 0.8), 0.5, 8)


func _draw_pod(c: SimCarrier, p: BossPart, color: Color) -> void:
	var at := c.part_pos(p)
	var hex := PackedVector2Array()
	for k: int in POD_SIDES:
		hex.append(at + Vector2.from_angle(TAU * float(k) / float(POD_SIDES) + PI / 6.0) * p.radius)
	if p.is_broken():
		Neon.closed(self, hex, Color(Palette.CITY_DEAD, 0.9), 0.5)
		var flick := 0.5 + 0.5 * sin(anim_time * 19.0 + p.offset.x)
		draw_circle(at, 3.0 + 2.0 * flick, Color(Palette.BLAST_CORE_C, 0.5 * flick))
		return
	draw_colored_polygon(hex, Color(color, 0.35))
	Neon.closed(self, hex, Palette.PLASMA_B, 0.8)
	draw_circle(at, 4.0, Color(Palette.BLAST_CORE_A, 0.9))
	_draw_hp_ticks(at + Vector2(0.0, p.radius + 8.0), p.hp, p.max_hp, color)


## A row of small pips: filled for remaining HP.
func _draw_hp_ticks(center: Vector2, hp: int, max_hp: int, color: Color) -> void:
	var w := 7.0
	var left := center.x - float(max_hp - 1) * w * 0.5
	for k: int in max_hp:
		var at := Vector2(left + float(k) * w, center.y)
		if k < hp:
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color(color, 0.95))
		else:
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color(color, 0.3), false, 1.0)


func _draw_interceptor(s: BattleSim, it: SimInterceptor) -> void:
	var color := Palette.battery_color(s.batteries[it.battery].def.kind)
	var p := minf(it.progress(), 1.0)
	var pts := PackedVector2Array()
	for i: int in TRAIL_SAMPLES + 1:
		pts.append(it.position_at(p * float(i) / float(TRAIL_SAMPLES)))
	Neon.trail(self, pts, Color(color, 0.25), 5.0)
	Neon.trail(self, pts, Color(color, 0.95), 1.5)
	draw_circle(it.pos, 3.0, Color(Palette.BLAST_CORE_A, 0.95))
	draw_circle(it.pos, 6.0, Color(color, 0.25))
	var t := it.target
	var mark := Color(color, 0.7)
	draw_line(t + Vector2(-TARGET_MARK, -TARGET_MARK), t + Vector2(TARGET_MARK, TARGET_MARK), mark, 1.5, true)
	draw_line(t + Vector2(-TARGET_MARK, TARGET_MARK), t + Vector2(TARGET_MARK, -TARGET_MARK), mark, 1.5, true)

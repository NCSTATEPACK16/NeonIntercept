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

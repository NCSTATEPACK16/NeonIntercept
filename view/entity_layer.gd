class_name EntityLayer
extends ViewLayer
## Enemies (arrowheads + smoke trails) and interceptors (bright tapered trails, target marks).

const ICBM_TIP := 11.0
const ICBM_BACK := 7.0
const ICBM_HALF := 5.0
const SMOKE_WIDTH := 3.0
const TRAIL_SAMPLES := 14
const TARGET_MARK := 6.0


func _ready() -> void:
	use_additive_blend()


func _draw() -> void:
	var s := sim()
	if s == null:
		return
	for e: SimEnemy in s.enemies:
		_draw_icbm(e)
	for it: SimInterceptor in s.interceptors:
		_draw_interceptor(s, it)


func _draw_icbm(e: SimEnemy) -> void:
	var color := Palette.ENEMY_ICBM
	var trail := PackedVector2Array([e.origin, e.origin.lerp(e.pos, 0.6), e.pos])
	var colors := PackedColorArray([Color(color, 0.0), Color(color, 0.12), Color(color, 0.45)])
	draw_polyline_colors(trail, colors, SMOKE_WIDTH * 2.5, true)
	draw_polyline_colors(trail, PackedColorArray([Color(color, 0.0), Color(color, 0.35), Color(color, 0.9)]), 1.2, true)
	var dir := e.heading()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var perp := dir.orthogonal()
	var head := PackedVector2Array([e.pos + dir * ICBM_TIP, e.pos - dir * ICBM_BACK + perp * ICBM_HALF,
		e.pos - dir * (ICBM_BACK * 0.4), e.pos - dir * ICBM_BACK - perp * ICBM_HALF])
	draw_colored_polygon(head, Color(color, 0.35))
	Neon.closed(self, head, color, 0.7)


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

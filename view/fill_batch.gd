class_name FillBatch
extends RefCounted
## Solid fills (polygons, discs) gathered into one triangle array and drawn by flush() in a
## single call (DESIGN §16 draw calls). Concave shapes are triangulated by Geometry2D.

const CIRCLE_SEGMENTS := 18
## Strips: antialiasing feather (px), thinnest core half-width, and the mitre cap.
const FEATHER := 1.0
const MIN_HALF_WIDTH := 0.3
const MIN_MITER_COS := 0.5

var _points: PackedVector2Array = PackedVector2Array()
var _colors: PackedColorArray = PackedColorArray()
var _indices: PackedInt32Array = PackedInt32Array()


func add_polygon(pts: PackedVector2Array, color: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var tri := Geometry2D.triangulate_polygon(pts)
	var base := _points.size()
	_points.append_array(pts)
	for _i: int in n:
		_colors.append(color)
	if tri.is_empty():
		for i: int in range(1, n - 1):
			_indices.append_array(PackedInt32Array([base, base + i, base + i + 1]))
		return
	for i: int in tri:
		_indices.append(base + i)


func add_circle(center: Vector2, radius: float, color: Color, segments: int = CIRCLE_SEGMENTS) -> void:
	if radius <= 0.0:
		return
	var base := _points.size()
	_points.append(center)
	_colors.append(color)
	for k: int in segments:
		_points.append(center + Vector2.from_angle(TAU * float(k) / float(segments)) * radius)
		_colors.append(color)
	for k: int in segments:
		_indices.append_array(PackedInt32Array([base, base + 1 + k, base + 1 + (k + 1) % segments]))


## A gradient stroke as one seamless triangle strip: per-vertex colours along the line, a
## feathered (alpha 0) edge on both sides for antialiasing, mitred joints. Trails and smoke.
func add_strip(pts: PackedVector2Array, colors: PackedColorArray, width: float) -> void:
	var n := pts.size()
	if n < 2 or colors.size() != n:
		return
	var core := maxf(width * 0.5 - FEATHER * 0.5, MIN_HALF_WIDTH)
	var outer := core + FEATHER
	var base := _points.size()
	for i: int in n:
		var d_in := (pts[i] - pts[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var d_out := (pts[i + 1] - pts[i]).normalized() if i < n - 1 else Vector2.ZERO
		var d := (d_in + d_out).normalized()
		if d == Vector2.ZERO:
			d = d_out if d_out != Vector2.ZERO else Vector2.RIGHT
		var nrm := d.orthogonal()
		# Mitre: keep the strip's width across the joint (capped so sharp turns don't spike).
		var ref := d_out if d_out != Vector2.ZERO else d_in
		var cos_half := absf(nrm.dot(ref.orthogonal())) if ref != Vector2.ZERO else 1.0
		var miter := 1.0 / maxf(cos_half, MIN_MITER_COS)
		var c := colors[i]
		var clear := Color(c, 0.0)
		_points.append_array(PackedVector2Array([pts[i] + nrm * outer * miter, pts[i] + nrm * core * miter,
			pts[i] - nrm * core * miter, pts[i] - nrm * outer * miter]))
		_colors.append_array(PackedColorArray([clear, c, c, clear]))
	for i: int in n - 1:
		var a := base + i * 4
		var b := a + 4
		for k: int in 3:
			_indices.append_array(PackedInt32Array([a + k, b + k, b + k + 1, a + k, b + k + 1, a + k + 1]))


## A strip fading from transparent at the tail to `color` at the head (as Neon.trail).
func add_fading_strip(pts: PackedVector2Array, color: Color, width: float) -> void:
	var colors := PackedColorArray()
	var last := float(maxi(pts.size() - 1, 1))
	for i: int in pts.size():
		colors.append(Color(color, color.a * float(i) / last))
	add_strip(pts, colors, width)


func is_empty() -> bool:
	return _indices.is_empty()


func flush(ci: CanvasItem) -> void:
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _indices, _points, _colors)
	_points.clear()
	_colors.clear()
	_indices.clear()

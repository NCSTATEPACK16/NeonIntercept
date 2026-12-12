class_name LineBatch
extends RefCounted
## Antialiased lines gathered by width and drawn by flush() as one multiline per width
## (DESIGN §16 draw calls). Gradient trails keep one colour per segment.

## Gradient segments are split into pieces about this long (px), at most MAX_GRADIENT_STEPS.
const GRADIENT_STEP_PX := 24.0
const MAX_GRADIENT_STEPS := 8

var _widths: Array[float] = []
var _points: Array[Array] = []
var _colors: Array[Array] = []


func _slot(width: float) -> int:
	var k := _widths.find(width)
	if k < 0:
		k = _widths.size()
		_widths.append(width)
		_points.append([])
		_colors.append([])
	return k


func add_line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var k := _slot(width)
	_points[k].append(a)
	_points[k].append(b)
	_colors[k].append(color)


func add_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var k := _slot(width)
	var seg: Array = _points[k]
	var col: Array = _colors[k]
	for i: int in pts.size() - 1:
		seg.append(pts[i])
		seg.append(pts[i + 1])
		col.append(color)


## Per-vertex colours (as draw_polyline_colors). Long segments are split so the gradient
## stays smooth with one colour per piece.
func add_colors(pts: PackedVector2Array, colors: PackedColorArray, width: float) -> void:
	if pts.size() < 2 or colors.size() != pts.size():
		return
	var k := _slot(width)
	var seg: Array = _points[k]
	var col: Array = _colors[k]
	for i: int in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var steps := clampi(ceili(a.distance_to(b) / GRADIENT_STEP_PX), 1, MAX_GRADIENT_STEPS)
		for j: int in steps:
			var t0 := float(j) / float(steps)
			var t1 := float(j + 1) / float(steps)
			seg.append(a.lerp(b, t0))
			seg.append(a.lerp(b, t1))
			col.append(colors[i].lerp(colors[i + 1], (t0 + t1) * 0.5))


## A trail fading from transparent at the tail to `color` at the head (as Neon.trail).
func add_fading(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var k := _slot(width)
	var seg: Array = _points[k]
	var col: Array = _colors[k]
	var last := float(pts.size() - 1)
	for i: int in pts.size() - 1:
		seg.append(pts[i])
		seg.append(pts[i + 1])
		col.append(Color(color, color.a * (float(i) + 0.5) / last))


func is_empty() -> bool:
	return _widths.is_empty()


func flush(ci: CanvasItem) -> void:
	for k: int in _widths.size():
		ci.draw_multiline_colors(PackedVector2Array(_points[k]), PackedColorArray(_colors[k]), _widths[k], true)
	_widths.clear()
	_points.clear()
	_colors.clear()

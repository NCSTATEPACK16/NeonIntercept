class_name NeonBatch
extends RefCounted
## Batched neon tubes (DESIGN §11, §16 draw-call budget). Strokes added here are drawn by flush()
## as antialiased multilines: one draw call per tube pass and scale, however many strokes were
## added, instead of three per stroke. Passes keep Neon's order (wide glow first, core last), and
## the batch draws where flush() is called, so callers flush before anything that must sit on top.
## Corners join as separate segments; at tube widths of a few pixels this matches Neon.polyline.

## Per slot (scale index × pass): segment end points and one colour per segment. Plain Arrays
## (reference types) so appends happen in place; they become packed arrays once, at flush.
var _points: Array[Array] = []
var _colors: Array[Array] = []
var _scales: Array[float] = []
var _segments: int = 0


func _slot(scale: float) -> int:
	var k := _scales.find(scale)
	if k < 0:
		k = _scales.size()
		_scales.append(scale)
		for _i: int in Neon.WIDTHS.size():
			_points.append([])
			_colors.append([])
	return k * Neon.WIDTHS.size()


func add_polyline(points: PackedVector2Array, color: Color, scale: float = 1.0) -> void:
	var n := points.size()
	if n < 2:
		return
	var base := _slot(scale)
	for i: int in Neon.WIDTHS.size():
		var tint := Color(color, color.a * Neon.ALPHAS[i])
		var seg: Array = _points[base + i]
		var col: Array = _colors[base + i]
		for k: int in n - 1:
			seg.append(points[k])
			seg.append(points[k + 1])
			col.append(tint)
	_segments += n - 1


func add_closed(points: PackedVector2Array, color: Color, scale: float = 1.0) -> void:
	if points.size() < 2:
		return
	var loop := points.duplicate()
	loop.append(points[0])
	add_polyline(loop, color, scale)


func add_line(a: Vector2, b: Vector2, color: Color, scale: float = 1.0) -> void:
	add_polyline(PackedVector2Array([a, b]), color, scale)


func add_arc(center: Vector2, radius: float, from: float, to: float, color: Color, scale: float = 1.0,
		segments: int = 32) -> void:
	if radius <= 0.5:
		return
	var pts := PackedVector2Array()
	for k: int in segments + 1:
		pts.append(center + Vector2.from_angle(lerpf(from, to, float(k) / float(segments))) * radius)
	add_polyline(pts, color, scale)


func is_empty() -> bool:
	return _segments == 0


func segment_count() -> int:
	return _segments


## Draws everything added on `ci` (inside its _draw) and empties the batch.
func flush(ci: CanvasItem) -> void:
	var passes := Neon.WIDTHS.size()
	for i: int in passes:
		for k: int in _scales.size():
			var seg: Array = _points[k * passes + i]
			if seg.is_empty():
				continue
			ci.draw_multiline_colors(PackedVector2Array(seg), PackedColorArray(_colors[k * passes + i]),
				Neon.WIDTHS[i] * _scales[k], true)
	_points.clear()
	_colors.clear()
	_scales.clear()
	_segments = 0

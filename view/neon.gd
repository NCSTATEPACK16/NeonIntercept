class_name Neon
extends RefCounted
## Neon-tube strokes (DESIGN §11): every path drawn 3× at widths 7 / 3.5 / 1.5 px and
## alpha 0.10 / 0.30 / 1.0, antialiased.

const WIDTHS: Array[float] = [7.0, 3.5, 1.5]
const ALPHAS: Array[float] = [0.10, 0.30, 1.0]
## Default segment count for a full circle.
const CIRCLE_SEGMENTS := 48


static func polyline(ci: CanvasItem, points: PackedVector2Array, color: Color, scale: float = 1.0) -> void:
	if points.size() < 2:
		return
	for i: int in WIDTHS.size():
		ci.draw_polyline(points, Color(color, color.a * ALPHAS[i]), WIDTHS[i] * scale, true)


static func closed(ci: CanvasItem, points: PackedVector2Array, color: Color, scale: float = 1.0) -> void:
	if points.size() < 2:
		return
	var loop := points.duplicate()
	loop.append(points[0])
	polyline(ci, loop, color, scale)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, scale: float = 1.0) -> void:
	polyline(ci, PackedVector2Array([a, b]), color, scale)


static func circle(ci: CanvasItem, center: Vector2, radius: float, color: Color, scale: float = 1.0,
		segments: int = 48) -> void:
	if radius <= 0.5:
		return
	for i: int in WIDTHS.size():
		ci.draw_arc(center, radius, 0.0, TAU, segments, Color(color, color.a * ALPHAS[i]), WIDTHS[i] * scale, true)


static func arc(ci: CanvasItem, center: Vector2, radius: float, from: float, to: float, color: Color,
		scale: float = 1.0, segments: int = 32) -> void:
	for i: int in WIDTHS.size():
		ci.draw_arc(center, radius, from, to, segments, Color(color, color.a * ALPHAS[i]), WIDTHS[i] * scale, true)


## A trail that fades from transparent at the tail to `color` at the head.
static func trail(ci: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	if points.size() < 2:
		return
	var colors := PackedColorArray()
	var last := float(points.size() - 1)
	for i: int in points.size():
		colors.append(Color(color, color.a * float(i) / last))
	ci.draw_polyline_colors(points, colors, width, true)

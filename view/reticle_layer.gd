class_name ReticleLayer
extends ViewLayer
## Mouse reticle (hidden after touch input) and expanding tap markers at touch points.

const RETICLE_GAP := 6.0
const RETICLE_ARM := 14.0
const TAP_LIFE := 0.4
const TAP_RADIUS := 30.0

var show_mouse: bool = false
var _taps: PackedVector2Array = PackedVector2Array()
var _tap_ages: PackedFloat32Array = PackedFloat32Array()


func mark_tap(at: Vector2) -> void:
	_taps.append(at)
	_tap_ages.append(0.0)


func _process(delta: float) -> void:
	super._process(delta)
	var i := 0
	while i < _taps.size():
		_tap_ages[i] += delta
		if _tap_ages[i] >= TAP_LIFE:
			_taps.remove_at(i)
			_tap_ages.remove_at(i)
		else:
			i += 1


func _color() -> Color:
	var s := sim()
	if s != null and run.selector.armed >= 0:
		return Palette.battery_color(s.batteries[run.selector.armed].def.kind)
	return Palette.HUD_TEXT


func _draw() -> void:
	var color := _color()
	for i: int in _taps.size():
		var k := _tap_ages[i] / TAP_LIFE
		Neon.circle(self, _taps[i], TAP_RADIUS * (0.3 + 0.7 * k), Color(color, 1.0 - k), 0.6, 32)
	if not show_mouse:
		return
	var m := get_local_mouse_position()
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		Neon.line(self, m + dir * RETICLE_GAP, m + dir * (RETICLE_GAP + RETICLE_ARM), color, 0.5)
	draw_circle(m, 1.5, color)

class_name Main
extends Node2D
## Starter root for the S1.1 walking skeleton. Session 1 replaces the visuals and wires the real
## RunController, but must keep three contracts:
##   1. WebHooks.mark_ready() / set_state() / set_shots() (the web smoke test depends on them)
##   2. shots_fired() (used by tests)
##   3. the touch-first input routing rule below (see CLAUDE.md, DECISIONS D006)

const FIELD := Vector2(1440.0, 1080.0)
const CYAN := Color("3DF5FF")
const EDGE := Color("2F6BFF")
## Browsers (notably iPad Safari) may synthesise a real-looking mouse click after a tap.
const TOUCH_MOUSE_GUARD_MS := 600

var _shots: int = 0
var _last_touch_msec: int = -100_000
var _rings: Array[Vector2] = []
var _stars: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1983
	for _i: int in 140:
		_stars.append(Vector2(rng.randf_range(0.0, FIELD.x), rng.randf_range(0.0, FIELD.y * 0.8)))
	get_viewport().size_changed.connect(queue_redraw)
	print("NEON_BOOT ok")
	WebHooks.set_state("PLAYING")
	WebHooks.set_shots(0)
	WebHooks.mark_ready()
	queue_redraw()


func shots_fired() -> int:
	return _shots


func _unhandled_input(event: InputEvent) -> void:
	# Every touch index fires. Real mouse clicks fire. Mouse events emulated from touch
	# (device == DEVICE_ID_EMULATION) and browser-synthesised clicks right after a touch are
	# ignored, so one finger never fires twice.
	var touch := event as InputEventScreenTouch
	if touch != null:
		_last_touch_msec = Time.get_ticks_msec()
		if touch.pressed:
			_fire_at(touch.position)
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and click.device != InputEvent.DEVICE_ID_EMULATION \
			and Time.get_ticks_msec() - _last_touch_msec > TOUCH_MOUSE_GUARD_MS:
		_fire_at(click.position)


func _fire_at(screen_position: Vector2) -> void:
	_shots += 1
	WebHooks.set_shots(_shots)
	_rings.append(get_canvas_transform().affine_inverse() * screen_position)
	if _rings.size() > 12:
		_rings.remove_at(0)
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect()
	var top := Color("03050D")
	var horizon := Color("0A1030")
	var sky := PackedVector2Array([
		view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)])
	draw_polygon(sky, PackedColorArray([top, top, horizon, horizon]))
	for star: Vector2 in _stars:
		draw_rect(Rect2(star, Vector2(2.0, 2.0)), Color(0.81, 0.91, 1.0, 0.55))
	var ridge := PackedVector2Array([
		Vector2(view.position.x, 1000.0), Vector2(140.0, 962.0), Vector2(300.0, 978.0), Vector2(540.0, 970.0),
		Vector2(720.0, 958.0), Vector2(900.0, 972.0), Vector2(1140.0, 976.0), Vector2(1300.0, 962.0),
		Vector2(maxf(view.end.x, FIELD.x), 1000.0)])
	_neon_polyline(ridge, EDGE)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0.0, 430.0), "NEON INTERCEPT", HORIZONTAL_ALIGNMENT_CENTER, FIELD.x, 72, CYAN)
	draw_string(font, Vector2(0.0, 486.0), "WALKING SKELETON  -  TAP TO FIRE", HORIZONTAL_ALIGNMENT_CENTER,
		FIELD.x, 24, Color("E6FBFF"))
	for ring: Vector2 in _rings:
		draw_arc(ring, 28.0, 0.0, TAU, 40, CYAN, 2.0, true)


func _neon_polyline(points: PackedVector2Array, color: Color) -> void:
	# Neon-tube stroke (DESIGN §11): wide faint, medium, thin bright.
	draw_polyline(points, Color(color, 0.10), 7.0, true)
	draw_polyline(points, Color(color, 0.30), 3.5, true)
	draw_polyline(points, color, 1.5, true)

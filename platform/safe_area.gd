class_name SafeArea
extends RefCounted
## Maps the display safe area (notch, home indicator, iPad window controls) to logical canvas
## coordinates for HUD anchoring.


static func logical_safe_rect(viewport: Viewport) -> Rect2:
	var logical := viewport.get_visible_rect().size
	if not OS.has_feature("mobile"):
		return Rect2(Vector2.ZERO, logical)
	var window_px := Vector2(DisplayServer.window_get_size())
	var safe_px := Rect2(DisplayServer.get_display_safe_area())
	safe_px.position -= Vector2(DisplayServer.window_get_position())
	return map_safe(logical, window_px, safe_px)


static func map_safe(logical: Vector2, window_px: Vector2, safe_px: Rect2) -> Rect2:
	var full := Rect2(Vector2.ZERO, logical)
	if window_px.x <= 0.0 or window_px.y <= 0.0 or safe_px.size.x <= 0.0 or safe_px.size.y <= 0.0:
		return full
	var k := logical / window_px
	var mapped := Rect2(safe_px.position * k, safe_px.size * k).intersection(full)
	return mapped if mapped.has_area() else full

class_name PlayfieldLayout
extends RefCounted
## Fit-and-centre maths for any window (DESIGN §1, D007). The logical playfield is 1440×1080 with
## canvas_items + expand: extra width is centred decorative terrain, extra height is more sky above
## (the ground stays at the bottom edge).

## Logical canvas size Godot uses for a window under canvas_items + expand.
static func logical_size(window: Vector2) -> Vector2:
	var base := Catalog.FIELD_SIZE
	if window.x <= 0.0 or window.y <= 0.0:
		return base
	var scale := minf(window.x / base.x, window.y / base.y)
	return Vector2(maxf(window.x / scale, base.x), maxf(window.y / scale, base.y))


## The world-space rect visible on screen for a logical canvas size.
static func world_view_rect(logical: Vector2) -> Rect2:
	var field := Catalog.FIELD_SIZE
	return Rect2(Vector2(field.x * 0.5 - logical.x * 0.5, field.y - logical.y), logical)


static func camera_center(logical: Vector2) -> Vector2:
	return world_view_rect(logical).get_center()

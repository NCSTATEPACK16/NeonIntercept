class_name TerrainLayer
extends ViewLayer
## Terrain ridge (neon edge + fill) with a subtle synthwave floor grid. Extends procedurally past
## the playfield so wide windows show more terrain.

## Ridge inside the playfield: silo mounds at 140/720/1300, city plateaus at y 975.
const RIDGE: Array[Vector2] = [
	Vector2(0.0, 1000.0), Vector2(60.0, 992.0), Vector2(96.0, 982.0), Vector2(184.0, 982.0),
	Vector2(214.0, 968.0), Vector2(240.0, 975.0), Vector2(600.0, 975.0), Vector2(640.0, 964.0),
	Vector2(676.0, 982.0), Vector2(764.0, 982.0), Vector2(800.0, 964.0), Vector2(840.0, 975.0),
	Vector2(1200.0, 975.0), Vector2(1226.0, 968.0), Vector2(1256.0, 982.0), Vector2(1344.0, 982.0),
	Vector2(1380.0, 992.0), Vector2(1440.0, 1000.0),
]
const EXT_STEP := 40.0
const GRID_VANISH := Vector2(720.0, 880.0)
const GRID_ROWS: Array[float] = [1004.0, 1016.0, 1032.0, 1053.0, 1078.0]
const GRID_SPACING := 90.0


func _ready() -> void:
	set_process(false)


func ridge_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var left := floorf(view_rect.position.x / EXT_STEP) * EXT_STEP - EXT_STEP
	var x := left
	while x < 0.0:
		pts.append(Vector2(x, _ext_height(x)))
		x += EXT_STEP
	for p: Vector2 in RIDGE:
		pts.append(p)
	x = Catalog.FIELD_SIZE.x + EXT_STEP
	while x <= view_rect.end.x + EXT_STEP:
		pts.append(Vector2(x, _ext_height(x)))
		x += EXT_STEP
	return pts


func _ext_height(x: float) -> float:
	return 996.0 - 22.0 * absf(sin(x * 0.0061)) - 10.0 * absf(sin(x * 0.017 + 1.3))


func _draw() -> void:
	var ridge := ridge_points()
	var bottom := maxf(view_rect.end.y, Catalog.GROUND_Y) + 4.0
	var fill := ridge.duplicate()
	fill.append(Vector2(ridge[ridge.size() - 1].x, bottom))
	fill.append(Vector2(ridge[0].x, bottom))
	draw_colored_polygon(fill, Palette.TERRAIN_FILL)
	# The whole grid is one multiline (DESIGN §16 draw calls).
	var grid := PackedVector2Array()
	for y: float in GRID_ROWS:
		grid.append(Vector2(view_rect.position.x, y))
		grid.append(Vector2(view_rect.end.x, y))
	var span := view_rect.size.x * 1.5
	var n := int(span / GRID_SPACING)
	for i: int in range(-n, n + 1):
		var foot := Vector2(GRID_VANISH.x + float(i) * GRID_SPACING * 2.2, bottom)
		var top := GRID_VANISH.lerp(foot, (GRID_ROWS[0] - GRID_VANISH.y) / (bottom - GRID_VANISH.y))
		grid.append(top)
		grid.append(foot)
	draw_multiline(grid, Palette.GRID, 1.0)
	Neon.polyline(self, ridge, Palette.TERRAIN_EDGE)

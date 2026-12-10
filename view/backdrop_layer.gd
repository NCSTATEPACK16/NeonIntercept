class_name BackdropLayer
extends ViewLayer
## Sky gradient, 3-layer parallax starfield and a soft horizon glow. Fills the whole visible rect,
## so extra width/height (any aspect) is decorative sky.

const STAR_SEED := 1983
const STAR_AREA := Rect2(-1400.0, -1000.0, 4240.0, 1950.0)
const LAYER_COUNTS: Array[int] = [420, 150, 40]
const LAYER_SIZES: Array[float] = [1.2, 1.8, 2.6]
const LAYER_ALPHAS: Array[float] = [0.28, 0.5, 0.85]
const LAYER_PARALLAX: Array[float] = [0.02, 0.05, 0.09]
const HORIZON_GLOW_TOP := 820.0

var _stars: Array[PackedVector2Array] = []
var _phases: Array[PackedFloat32Array] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = STAR_SEED
	for count: int in LAYER_COUNTS:
		var pts := PackedVector2Array()
		var phases := PackedFloat32Array()
		for _i: int in count:
			pts.append(Vector2(rng.randf_range(STAR_AREA.position.x, STAR_AREA.end.x),
				rng.randf_range(STAR_AREA.position.y, STAR_AREA.end.y)))
			phases.append(rng.randf_range(0.0, TAU))
		_stars.append(pts)
		_phases.append(phases)


func _draw() -> void:
	var v := view_rect.grow(4.0)
	var horizon := Catalog.SKY_BOTTOM_Y
	draw_polygon(PackedVector2Array([v.position, Vector2(v.end.x, v.position.y), Vector2(v.end.x, horizon),
		Vector2(v.position.x, horizon)]),
		PackedColorArray([Palette.BG_TOP, Palette.BG_TOP, Palette.BG_HORIZON, Palette.BG_HORIZON]))
	draw_rect(Rect2(v.position.x, horizon, v.size.x, v.end.y - horizon), Palette.BG_HORIZON)
	var glow := Color(Palette.TERRAIN_EDGE, 0.0)
	var glow_hot := Color(Palette.TERRAIN_EDGE, 0.13)
	draw_polygon(PackedVector2Array([Vector2(v.position.x, HORIZON_GLOW_TOP), Vector2(v.end.x, HORIZON_GLOW_TOP),
		Vector2(v.end.x, horizon + 20.0), Vector2(v.position.x, horizon + 20.0)]),
		PackedColorArray([glow, glow, glow_hot, glow_hot]))
	var drift := Vector2(anim_time * 3.0, 0.0)
	for layer: int in _stars.size():
		var pts := _stars[layer]
		var phases := _phases[layer]
		var size := LAYER_SIZES[layer]
		var shift := drift * LAYER_PARALLAX[layer] * 10.0
		for i: int in pts.size():
			var p := pts[i] + shift
			p.x = fposmod(p.x - STAR_AREA.position.x, STAR_AREA.size.x) + STAR_AREA.position.x
			if p.y > horizon - 30.0 or not v.has_point(p):
				continue
			var twinkle := 0.75 + 0.25 * sin(anim_time * (1.3 + float(layer)) + phases[i])
			draw_rect(Rect2(p, Vector2(size, size)), Color(Palette.STAR, LAYER_ALPHAS[layer] * twinkle))

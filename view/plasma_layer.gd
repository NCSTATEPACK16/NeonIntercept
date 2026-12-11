class_name PlasmaLayer
extends ViewLayer
## Plasma Nova fireballs (S4.2): one shader quad per live Plasma cloud, under the Fx layer that
## draws the cloud's crisp neon rim (the rim is the real hit radius; the fire is decoration).

const SHADER_PATH := "res://shaders/plasma.gdshader"
## The quad spans the radius by this much so the soft edge isn't clipped.
const QUAD_MARGIN := 1.08
## Seeds are spread over 0..1 by the golden ratio so neighbouring clouds don't look alike.
const SEED_STEP := 0.618034


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_PATH) as Shader
	material = mat


## True for explosions drawn as a Plasma fireball (not drone bursts or enemy impacts).
static func is_plasma(s: BattleSim, x: SimExplosion) -> bool:
	if not x.harmful or x.drone_burst or x.owner_battery < 0:
		return false
	return s.batteries[x.owner_battery].def.kind == WeaponDef.Kind.PLASMA


## Live clouds this frame (tests and QA).
func cloud_count() -> int:
	var s := sim()
	if s == null:
		return 0
	var n := 0
	for x: SimExplosion in s.explosions:
		if is_plasma(s, x) and x.radius_now > 0.5:
			n += 1
	return n


## The per-cloud shader parameters packed into the vertex colour (see plasma.gdshader).
static func cloud_params(x: SimExplosion) -> Color:
	var t := x.age_seconds(BattleSim.DT)
	var fade := 1.0
	if t > x.grow + x.hold:
		fade = clampf(1.0 - (t - x.grow - x.hold) / maxf(x.fade, 0.001), 0.0, 1.0)
	var holding := 1.0 if t >= x.grow and t <= x.grow + x.hold else 0.0
	var growth := clampf(x.radius_now / maxf(x.max_radius, 0.001), 0.0, 1.0)
	return Color(fposmod(float(x.id) * SEED_STEP, 1.0), holding, growth, fade)


func _draw() -> void:
	var s := sim()
	if s == null:
		return
	for x: SimExplosion in s.explosions:
		if not is_plasma(s, x) or x.radius_now <= 0.5:
			continue
		var h := x.radius_now * QUAD_MARGIN
		var col := cloud_params(x)
		var pts := PackedVector2Array([x.pos + Vector2(-h, -h), x.pos + Vector2(h, -h), x.pos + Vector2(h, h),
			x.pos + Vector2(-h, h)])
		var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		draw_polygon(pts, PackedColorArray([col, col, col, col]), uvs)

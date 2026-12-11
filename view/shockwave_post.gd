class_name ShockwavePost
extends ColorRect
## Screen-space shockwave post (DESIGN §11, S4.2). Blasts, impacts, city losses and boss kills
## each start a ring that expands and fades; the 8 strongest live rings are packed into the
## shader's uniform arrays every frame. The rect hides itself (no full-screen pass) when no ring
## is alive. Ages in real time, scaled by `age_scale` (visual QA freezes it at 0).

const MAX_WAVES := 8
const SHADER_PATH := "res://shaders/shockwave.gdshader"
## A blast's ring runs from START_SHARE × its max radius to END_SHARE × max + END_PAD.
const START_SHARE := 0.4
const END_SHARE := 2.4
const END_PAD := 40.0
const LIFE := 0.55
## Ring amplitude (world px): AMP_BASE + AMP_PER_RADIUS × blast radius, at most AMP_MAX.
const AMP_BASE := 4.0
const AMP_PER_RADIUS := 0.06
const AMP_MAX := 14.0
## Enemy impacts on the ground.
const IMPACT_AMP := 6.0
## City destroyed / boss destroyed / finale kill: amplitude, end radius, life.
const CITY_AMP := 16.0
const CITY_RADIUS := 260.0
const CITY_LIFE := 0.7
const BOSS_AMP := 20.0
const BOSS_RADIUS := 460.0
const BOSS_LIFE := 0.9
const FINALE_AMP := 26.0
const FINALE_RADIUS := 760.0
const FINALE_LIFE := 1.3
## Fringe width as a share of the displacement (halved by Reduce Flashes).
const CHROMA := 0.45


class Wave:
	var pos: Vector2
	var from_r: float
	var to_r: float
	var amp: float
	var age: float = 0.0
	var life: float = LIFE

	func progress() -> float:
		return clampf(age / life, 0.0, 1.0)

	## Ease-out growth: fast at first, settling as it fades.
	func radius() -> float:
		var k := progress()
		return lerpf(from_r, to_r, 1.0 - (1.0 - k) * (1.0 - k))

	func amplitude() -> float:
		var k := progress()
		return amp * (1.0 - k) * (1.0 - k)


var run: RunController
var age_scale: float = 1.0
## Game feel: rings expand at 20 % during a hit-stop.
var feel_scale: float = 1.0
## Extra chroma (the finale's pulse), added to CHROMA.
var chroma_boost: float = 0.0
var _waves: Array[Wave] = []
var _mat: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH) as Shader
	material = _mat
	visible = false


func bind(controller: RunController) -> void:
	run = controller


func on_events(events: Array[SimEvent]) -> void:
	var s := run.sim if run != null else null
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.EXPLOSION:
				var x := _find_explosion(s, e.explosion_id)
				if x == null:
					continue
				if not x.harmful:
					add_wave(e.pos, x.max_radius * START_SHARE, x.max_radius * END_SHARE + END_PAD, IMPACT_AMP, LIFE)
				else:
					var amp := minf(AMP_BASE + AMP_PER_RADIUS * x.max_radius, AMP_MAX)
					add_wave(e.pos, x.max_radius * START_SHARE, x.max_radius * END_SHARE + END_PAD, amp, LIFE)
			SimEvent.Type.CITY_DESTROYED:
				add_wave(e.pos, 0.0, CITY_RADIUS, CITY_AMP, CITY_LIFE)
			SimEvent.Type.BOSS_DEFEATED:
				add_wave(e.pos, 0.0, BOSS_RADIUS, BOSS_AMP, BOSS_LIFE)
			SimEvent.Type.FINALE:
				add_wave(e.pos, 0.0, FINALE_RADIUS, FINALE_AMP, FINALE_LIFE)


static func _find_explosion(s: BattleSim, explosion_id: int) -> SimExplosion:
	if s == null:
		return null
	for i: int in range(s.explosions.size() - 1, -1, -1):
		if s.explosions[i].id == explosion_id:
			return s.explosions[i]
	return null


## Starts a ring at world position `pos`. When all MAX_WAVES slots are busy, the weakest ring
## (lowest current amplitude) gives way, unless the new one is weaker still.
func add_wave(pos: Vector2, from_r: float, to_r: float, amp: float, life: float) -> void:
	if _waves.size() >= MAX_WAVES:
		var weakest := 0
		for i: int in _waves.size():
			if _waves[i].amplitude() < _waves[weakest].amplitude():
				weakest = i
		if _waves[weakest].amplitude() > amp:
			return
		_waves.remove_at(weakest)
	var w := Wave.new()
	w.pos = pos
	w.from_r = from_r
	w.to_r = to_r
	w.amp = amp
	w.life = life
	_waves.append(w)
	visible = true


func wave_count() -> int:
	return _waves.size()


func clear() -> void:
	_waves.clear()
	visible = false


## Live rings as (centre x, centre y, radius, amplitude) in window pixels, padded to MAX_WAVES.
func packed_waves(world_to_window: Transform2D) -> PackedVector4Array:
	var scale_px := world_to_window.get_scale().x
	var out := PackedVector4Array()
	for w: Wave in _waves:
		var c := world_to_window * w.pos
		out.append(Vector4(c.x, c.y, w.radius() * scale_px, w.amplitude() * scale_px))
	while out.size() < MAX_WAVES:
		out.append(Vector4.ZERO)
	return out


## Ages every ring by `seconds` and drops finished ones.
func advance(seconds: float) -> void:
	var i := 0
	while i < _waves.size():
		_waves[i].age += seconds
		if _waves[i].age >= _waves[i].life:
			_waves.remove_at(i)
		else:
			i += 1
	visible = not _waves.is_empty()


func _process(delta: float) -> void:
	advance(delta * age_scale * feel_scale)
	if not visible:
		return
	var vp := get_viewport()
	var window := Vector2(get_window().size)
	_mat.set_shader_parameter(&"waves", packed_waves(vp.get_final_transform() * vp.get_canvas_transform()))
	_mat.set_shader_parameter(&"wave_count", _waves.size())
	_mat.set_shader_parameter(&"view_size", window)
	_mat.set_shader_parameter(&"chroma", (CHROMA + chroma_boost) * FxSettings.chroma_scale())

class_name SparkPool
extends ViewLayer
## Sparks, debris and embers (DESIGN §10): a fixed pool of one-shot CPUParticles2D emitters,
## reused oldest-first, so a busy wave never allocates or exceeds POOL_SIZE emitters. Additive.

const POOL_SIZE := 16
const SPARKS_PER_BURST := 32
## Spark speeds (px/s), lifetime and size.
const SPARK_SPEED_MIN := 110.0
const SPARK_SPEED_MAX := 340.0
const SPARK_LIFE := 0.55
const SPARK_DAMPING := 240.0
const SPARK_GRAVITY := 160.0
const SPARK_SIZE_MIN := 1.6
const SPARK_SIZE_MAX := 3.2
## Embers drift up off a destroyed city; EMP sparks crackle around a silo.
const EMBER_SPEED := 60.0
const EMBER_LIFE := 1.4
const EMBER_GRAVITY := -40.0
const EMP_SPEED := 90.0
const EMP_LIFE := 0.3
## EMP'd silos re-spark this often (seconds).
const EMP_REPEAT := 0.45

enum Style { BLAST, EMBERS, EMP }

var _emitters: Array[CPUParticles2D] = []
var _next: int = 0
var _emp_clock: float = 0.0
## Multiplies particle speed (hit-stop keeps VFX at 20 %; QA freezes at 0).
var speed_scale: float = 1.0
## Visual QA freezes the sparks at 0.
var age_scale: float = 1.0
var bursts: int = 0


func _ready() -> void:
	use_additive_blend()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	for i: int in POOL_SIZE:
		var p := CPUParticles2D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = SPARKS_PER_BURST
		p.direction = Vector2.UP
		p.spread = 180.0
		p.color_ramp = ramp
		p.use_parent_material = true
		p.local_coords = false
		_emitters.append(p)
		add_child(p)


func emitter_count() -> int:
	return _emitters.size()


## Emits a burst at `at` in `tint`. Steals the oldest emitter when all are busy.
func burst(at: Vector2, tint: Color, style: Style = Style.BLAST) -> void:
	if _emitters.is_empty():
		return
	var p := _emitters[_next]
	_next = (_next + 1) % _emitters.size()
	bursts += 1
	p.position = at
	p.color = tint
	match style:
		Style.BLAST:
			_shape(p, SPARK_SPEED_MIN, SPARK_SPEED_MAX, SPARK_LIFE, SPARK_DAMPING, SPARK_GRAVITY, 180.0)
		Style.EMBERS:
			_shape(p, EMBER_SPEED * 0.4, EMBER_SPEED, EMBER_LIFE, 0.0, EMBER_GRAVITY, 70.0)
		Style.EMP:
			_shape(p, EMP_SPEED * 0.5, EMP_SPEED, EMP_LIFE, 0.0, 0.0, 180.0)
	p.restart()
	p.emitting = true


func _shape(p: CPUParticles2D, v_min: float, v_max: float, life: float, damping: float, gravity: float,
		spread: float) -> void:
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.lifetime = life
	p.damping_min = damping
	p.damping_max = damping
	p.gravity = Vector2(0.0, gravity)
	p.spread = spread
	p.scale_amount_min = SPARK_SIZE_MIN
	p.scale_amount_max = SPARK_SIZE_MAX


func on_events(events: Array[SimEvent]) -> void:
	var s := sim()
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.EXPLOSION:
				if s != null and e.battery >= 0:
					burst(e.pos, Palette.battery_color(s.batteries[e.battery].def.kind))
				elif e.battery < 0:
					burst(e.pos, Palette.threat(Palette.ENEMY_ICBM))
			SimEvent.Type.CITY_DESTROYED:
				burst(e.pos, Palette.BLAST_CORE_C, Style.EMBERS)
			SimEvent.Type.BATTERY_EMP:
				burst(e.pos, Palette.SILO_EMP, Style.EMP)
			SimEvent.Type.BOSS_PLATE_BROKEN, SimEvent.Type.BOSS_DEFEATED:
				burst(e.pos, Palette.BLAST_CORE_B)


func clear() -> void:
	for p: CPUParticles2D in _emitters:
		p.emitting = false
		p.restart()
		p.emitting = false


func _process(delta: float) -> void:
	for p: CPUParticles2D in _emitters:
		p.speed_scale = speed_scale * age_scale
	var s := sim()
	if s == null:
		return
	# EMP'd silos keep crackling while they are down.
	_emp_clock += delta * speed_scale * age_scale
	if _emp_clock >= EMP_REPEAT:
		_emp_clock = 0.0
		for b: SimBattery in s.batteries:
			if b.is_emp_disabled() and not b.offline:
				burst(b.launch_point(), Palette.SILO_EMP, Style.EMP)

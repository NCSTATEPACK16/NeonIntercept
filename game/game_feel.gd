class_name GameFeel
extends Node
## Game feel (DESIGN §10, §14): trauma camera shake, hit-stop and the slow-mo finale. Reads sim
## events, drives RunController.time_scale and the camera (offset, rotation, zoom). Presentation
## only: the sim itself never changes, only how fast real time feeds it. `step()` holds all the
## logic so tests can drive it with exact deltas.

var run: RunController
var camera: Camera2D
## 0..1: the Screen Shake slider. Reduce Motion further scales shake ×0.25 and drops the zoom.
var shake_setting: float = 1.0
var reduce_motion: bool = false
## Camera zoom set by layout or visual QA; the finale zooms on top of it.
var base_zoom: float = 1.0
## Visual QA freezes the feel clocks at 0.
var age_scale: float = 1.0

var trauma: float = 0.0
var hitstop_left: float = 0.0
var finale_left: float = 0.0
var finales_played: int = 0
var finale_at: Vector2 = Vector2.ZERO
## V2.4 last-kill cam.
var killcam_left: float = 0.0
var killcam_at: Vector2 = Vector2.ZERO
var killcams_played: int = 0
var _last_kill_at: Vector2 = Vector2.ZERO
var _last_kill_clock: float = -INF
var _last_city_at: Vector2 = Vector2.ZERO
var shake_offset: Vector2 = Vector2.ZERO
var shake_rotation: float = 0.0
var zoom: float = 1.0
var zoom_offset: Vector2 = Vector2.ZERO
## 0..1 during the finale (peaks halfway): the CRT/shockwave chroma pulse.
var chroma_pulse: float = 0.0

var _bias_dir: Vector2 = Vector2.ZERO
var _bias_left: float = 0.0
var _clock: float = 0.0
var _sim_seen: BattleSim = null


func bind(controller: RunController, cam: Camera2D) -> void:
	run = controller
	camera = cam
	if camera != null:
		camera.ignore_rotation = false


## Clears everything (a new run starts).
func reset() -> void:
	trauma = 0.0
	hitstop_left = 0.0
	finale_left = 0.0
	finales_played = 0
	killcam_left = 0.0
	_last_kill_clock = -INF
	_bias_left = 0.0
	chroma_pulse = 0.0
	_apply_time_scale()


func on_events(events: Array[SimEvent]) -> void:
	# The title's attract battle (V2.1) never shakes, stops or slows the camera.
	if run != null and run.attract:
		return
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.CITY_DESTROYED:
				_last_city_at = e.pos
				add_trauma(Catalog.TRAUMA_CITY_HIT, e.pos)
				hit_stop(Catalog.HITSTOP_CITY_HIT)
			SimEvent.Type.BATTERY_OFFLINE:
				add_trauma(Catalog.TRAUMA_BATTERY_HIT, e.pos)
			SimEvent.Type.BATTERY_EMP:
				add_trauma(Catalog.TRAUMA_EMP, e.pos)
			SimEvent.Type.ENEMY_DESTROYED:
				_last_kill_at = e.pos
				_last_kill_clock = _clock
				if e.kind == EnemyDef.Kind.BUNKER:
					add_trauma(Catalog.TRAUMA_BUNKER_KILL, e.pos)
					hit_stop(Catalog.HITSTOP_BUNKER_KILL)
				if e.value >= Catalog.HITSTOP_COMBO_MIN:
					hit_stop(Catalog.HITSTOP_COMBO)
			SimEvent.Type.BOSS_PLATE_BROKEN:
				add_trauma(Catalog.TRAUMA_BOSS_PART, e.pos)
				hit_stop(Catalog.HITSTOP_BOSS_PART)
			SimEvent.Type.LANCER_BEAM:
				add_trauma(Catalog.TRAUMA_LANCER_BEAM, e.pos)
			SimEvent.Type.BOSS_DEFEATED:
				if e.value == EnemyDef.Kind.LANCER or e.value == EnemyDef.Kind.MOTHERSHIP:
					add_trauma(Catalog.TRAUMA_MINIBOSS_KILL, e.pos)
					hit_stop(Catalog.HITSTOP_MINIBOSS_KILL)
			SimEvent.Type.FINALE:
				start_finale(e.pos)
			SimEvent.Type.WAVE_CLEAR:
				if _clock - _last_kill_clock <= Catalog.KILLCAM_WINDOW:
					start_killcam(_last_kill_at)
			SimEvent.Type.GAME_OVER:
				# V2.5: the last city falls in slow motion.
				start_killcam(_last_city_at)


## Adds trauma (capped at 1). For SHAKE_BIAS_SECONDS the shake leans from the view centre
## toward `from` (the impact).
func add_trauma(amount: float, from: Vector2 = Vector2.ZERO) -> void:
	trauma = minf(trauma + amount, 1.0)
	var centre := camera.position if camera != null else Catalog.FIELD_SIZE * 0.5
	var dir := from - centre
	if from != Vector2.ZERO and dir.length() > 1.0:
		_bias_dir = dir.normalized()
		_bias_left = Catalog.SHAKE_BIAS_SECONDS


## Freezes the sim for `seconds` of real time (the longest pending stop wins).
func hit_stop(seconds: float) -> void:
	hitstop_left = maxf(hitstop_left, seconds)
	_apply_time_scale()


## The slow-mo finale: once per run.
func start_finale(at: Vector2) -> void:
	if finales_played > 0:
		return
	finales_played += 1
	finale_at = at
	finale_left = Catalog.FINALE_SECONDS
	_apply_time_scale()


## The last-kill cam: a short slow-mo push-in on a wave's final kill (never during the finale).
func start_killcam(at: Vector2) -> void:
	if in_finale():
		return
	killcams_played += 1
	killcam_at = at
	killcam_left = Catalog.KILLCAM_SECONDS
	_apply_time_scale()


func in_killcam() -> bool:
	return killcam_left > 0.0


func in_hit_stop() -> bool:
	return hitstop_left > 0.0


func in_finale() -> bool:
	return finale_left > 0.0


## How fast VFX age right now: 20 % during a hit-stop, the sim's slow-mo rate in the finale.
func vfx_scale() -> float:
	if in_hit_stop():
		return Catalog.HITSTOP_VFX_SCALE
	if in_finale():
		return Catalog.FINALE_TIME_SCALE
	if in_killcam():
		return Catalog.KILLCAM_TIME_SCALE
	return 1.0


## The sim time scale the feel wants: 0 in a hit-stop, 0.2 in the finale, else 1.
func wanted_time_scale() -> float:
	if in_hit_stop():
		return 0.0
	if in_finale():
		return Catalog.FINALE_TIME_SCALE
	if in_killcam():
		return Catalog.KILLCAM_TIME_SCALE
	return 1.0


func motion_scale() -> float:
	return shake_setting * (Catalog.REDUCE_MOTION_SHAKE if reduce_motion else 1.0)


func _process(delta: float) -> void:
	if run != null and run.sim != _sim_seen:
		_sim_seen = run.sim
		reset()
	step(delta * age_scale)
	apply_camera()


## Advances every feel clock by `dt` real seconds.
func step(dt: float) -> void:
	_clock += dt
	trauma = maxf(trauma - Catalog.TRAUMA_DECAY * dt, 0.0)
	_bias_left = maxf(_bias_left - dt, 0.0)
	hitstop_left = maxf(hitstop_left - dt, 0.0)
	finale_left = maxf(finale_left - dt, 0.0)
	killcam_left = maxf(killcam_left - dt, 0.0)
	_apply_time_scale()
	var t2 := trauma * trauma
	var amp := Catalog.SHAKE_OFFSET * t2 * motion_scale()
	var f := _clock * Catalog.SHAKE_NOISE_HZ
	var n := Vector2(sin(f * 1.0) + 0.5 * sin(f * 2.31 + 1.7), sin(f * 1.17 + 0.6) + 0.5 * sin(f * 2.73 + 4.1)) / 1.5
	if _bias_left > 0.0:
		var lean := _bias_left / Catalog.SHAKE_BIAS_SECONDS
		n = n.lerp(_bias_dir, lean)
	shake_offset = n * amp
	shake_rotation = deg_to_rad(Catalog.SHAKE_ROTATION_DEG) * t2 * motion_scale() * sin(f * 0.83 + 2.2)
	var u := 1.0 - finale_left / Catalog.FINALE_SECONDS if in_finale() else 0.0
	chroma_pulse = sin(PI * u) if in_finale() else 0.0
	zoom = 1.0
	if in_finale() and not reduce_motion:
		zoom = 1.0 + (Catalog.FINALE_ZOOM - 1.0) * finale_zoom_curve(u)
	elif in_killcam() and not reduce_motion:
		var kc := 1.0 - killcam_left / Catalog.KILLCAM_SECONDS
		zoom = 1.0 + (Catalog.KILLCAM_ZOOM - 1.0) * finale_zoom_curve(kc)


## 0 → 1 → 0 over the finale: ease in over the first half, hold, ease back over the last fifth.
static func finale_zoom_curve(u: float) -> float:
	if u < 0.5:
		var k := u / 0.5
		return k * k * (3.0 - 2.0 * k)
	if u < 0.8:
		return 1.0
	var b := (1.0 - u) / 0.2
	return b * b * (3.0 - 2.0 * b)


func apply_camera() -> void:
	if camera == null:
		return
	var z := base_zoom * zoom
	camera.zoom = Vector2(z, z)
	# Zoom toward the kill: keep `finale_at` where it was on screen while zooming in.
	zoom_offset = Vector2.ZERO
	if zoom > 1.0:
		var focus := finale_at if in_finale() else killcam_at
		zoom_offset = (focus - camera.position) * (1.0 - 1.0 / zoom)
	camera.offset = shake_offset + zoom_offset
	camera.rotation = shake_rotation


func _apply_time_scale() -> void:
	if run != null:
		run.time_scale = wanted_time_scale()

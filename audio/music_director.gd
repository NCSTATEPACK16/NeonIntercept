class_name MusicDirector
extends Node
## Crossfades the four music layers (MusicRecipes) on a threat metric (DESIGN §12): live
## threats, the nearest time-to-impact, cities left and bosses pick an intensity 0–3; layers
## 0…intensity fade in, the rest fade out. Big explosions and stingers duck the music −4 dB.
## Rises are immediate; drops wait MUSIC_HOLD_SECONDS so the score doesn't flap.

## Intensity for "silent" (game over / victory: the stinger plays alone).
const SILENT := -1
## Volume of a layer that is faded out.
const SILENT_DB := -80.0
## The native-only live bassline is off unless a build turns it on (never on web).
const LIVE_BASS_DEFAULT := false

var run: RunController
## Where layer volumes go (the AudioSynth autoload; tests leave it null).
var sink: Object = null
var level: int = 0
var gains: PackedFloat32Array = PackedFloat32Array()
var live_bass_enabled: bool = LIVE_BASS_DEFAULT
var live_bass: LiveBass = null
var _lower_for: float = 0.0
var _duck_age: float = INF


func _init() -> void:
	gains.resize(MusicRecipes.LAYERS)
	gains.fill(0.0)


func _ready() -> void:
	if sink == null:
		sink = get_node_or_null(^"/root/AudioSynth")
	set_live_bass(live_bass_enabled)


func bind(controller: RunController) -> void:
	run = controller
	run.state_changed.connect(_on_state)


## Turns the live bassline on or off (only where LiveBass.supported()).
func set_live_bass(on: bool) -> void:
	live_bass_enabled = on
	if on and live_bass == null and LiveBass.supported():
		live_bass = LiveBass.new()
		live_bass.name = "LiveBass"
		add_child(live_bass)
	elif not on and live_bass != null:
		live_bass.queue_free()
		live_bass = null


## The intensity a moment calls for. Deterministic: same inputs, same answer.
static func target_level(state: RunController.State, enemies: int, tti: float, cities: int,
		boss: bool) -> int:
	match state:
		RunController.State.GAME_OVER, RunController.State.VICTORY:
			return SILENT
		RunController.State.PLAYING:
			pass
		RunController.State.WAVE_INTRO:
			return 1
		_:
			return 0
	if boss:
		return MusicRecipes.LAYERS - 1
	var crowded := enemies >= Catalog.MUSIC_CROWD_ENEMIES
	var near := tti <= Catalog.MUSIC_NEAR_TTI
	var out := 1
	if crowded or near:
		out = 2
	if crowded and near:
		out = 3
	if cities <= Catalog.TENSION_CITIES:
		out += 1
	return mini(out, MusicRecipes.LAYERS - 1)


## Threat inputs from a live sim.
static func level_for_sim(state: RunController.State, s: BattleSim) -> int:
	if s == null:
		return target_level(state, 0, INF, Catalog.CITY_XS.size(), false)
	var boss := false
	var count := 0
	for e: SimEnemy in s.enemies:
		if e.def.is_boss():
			boss = true
		else:
			count += 1
	return target_level(state, count, SfxMap.nearest_impact(s), s.cities_alive(), boss)


## The duck offset (dB) `age` seconds after a duck started: full depth, then a linear release.
static func duck_db(age: float) -> float:
	if age < 0.0 or age >= Catalog.MUSIC_DUCK_SECONDS + Catalog.MUSIC_DUCK_RELEASE:
		return 0.0
	if age < Catalog.MUSIC_DUCK_SECONDS:
		return Catalog.MUSIC_DUCK_DB
	var k := (age - Catalog.MUSIC_DUCK_SECONDS) / Catalog.MUSIC_DUCK_RELEASE
	return lerpf(Catalog.MUSIC_DUCK_DB, 0.0, k)


func duck() -> void:
	_duck_age = 0.0


func current_duck_db() -> float:
	return duck_db(_duck_age)


## Advances the director by `dt` real seconds toward intensity `target`.
func step(dt: float, target: int) -> void:
	if target >= level:
		level = target
		_lower_for = 0.0
	else:
		_lower_for += dt
		if _lower_for >= Catalog.MUSIC_HOLD_SECONDS or target == SILENT:
			level = target
			_lower_for = 0.0
	var rate := dt / Catalog.MUSIC_FADE_SECONDS
	for k: int in MusicRecipes.LAYERS:
		var want := 1.0 if k <= level else 0.0
		gains[k] = move_toward(gains[k], want, rate)
	_duck_age += dt


## Volume (dB) of layer `k` now: its mix level, its fade gain and the duck.
func layer_db(k: int) -> float:
	if gains[k] <= 0.0001:
		return SILENT_DB
	return MusicRecipes.LAYER_DB[k] + linear_to_db(gains[k]) + current_duck_db()


func on_events(events: Array[SimEvent]) -> void:
	var s := run.sim if run != null else null
	for e: SimEvent in events:
		for pair: Array in SfxMap.sounds_for(e, s):
			var id := pair[0] as StringName
			if id == &"blast_big" or id == &"city_hit":
				duck()
				return


func _on_state(state: RunController.State) -> void:
	match state:
		RunController.State.WAVE_INTRO, RunController.State.WAVE_CLEAR, \
		RunController.State.GAME_OVER, RunController.State.VICTORY:
			duck()


func _process(delta: float) -> void:
	var state := run.state if run != null else RunController.State.TITLE
	var s := run.sim if run != null else null
	step(delta, level_for_sim(state, s))
	if sink != null:
		for k: int in MusicRecipes.LAYERS:
			sink.call(&"set_music_db", k, layer_db(k))
	if live_bass != null:
		live_bass.threat = float(maxi(level, 0)) / float(MusicRecipes.LAYERS - 1)

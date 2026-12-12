class_name SfxDirector
extends Node
## Maps sim events and run states to SFX (DESIGN §12) and plays them through the AudioSynth
## autoload. Also runs the radar ping (faster as threats near the cities and in the tension
## state) and the Plasma burn loop while a cloud is alive.

var run: RunController
## Where sounds go (the AudioSynth autoload; tests swap in a recorder with the same play()).
var sink: Object = null
var _radar_clock: float = 0.0
var _burn: AudioStreamPlayer


func _ready() -> void:
	if sink == null:
		sink = get_node_or_null(^"/root/AudioSynth")
	_burn = AudioStreamPlayer.new()
	_burn.bus = &"SFX"
	add_child(_burn)


func _exit_tree() -> void:
	_burn.stop()
	_burn.stream = null


func bind(controller: RunController) -> void:
	run = controller
	run.state_changed.connect(_on_state)
	run.upgrade_picked.connect(func(_d: UpgradeDef, _i: int) -> void: play(&"card_pick"))


func play(id: StringName, variant: int = -1) -> void:
	if sink != null:
		sink.call(&"play", id, variant)


func on_events(events: Array[SimEvent]) -> void:
	var s := run.sim if run != null else null
	# The title's attract battle (V2.1) plays silently under the music.
	if run != null and run.attract:
		return
	for e: SimEvent in events:
		for pair: Array in SfxMap.sounds_for(e, s):
			play(pair[0] as StringName, int(pair[1]))


func _on_state(state: RunController.State) -> void:
	match state:
		RunController.State.WAVE_INTRO:
			play(&"wave_start")
		RunController.State.WAVE_CLEAR:
			play(&"wave_clear")
		RunController.State.GAME_OVER:
			play(&"game_over")
		RunController.State.VICTORY:
			play(&"victory")


func _process(delta: float) -> void:
	if run == null or run.sim == null or run.paused or run.attract:
		if _burn.playing:
			_burn.stop()
		return
	var s := run.sim
	if run.state == RunController.State.PLAYING and not s.enemies.is_empty():
		_radar_clock += delta * run.time_scale
		var tti := SfxMap.nearest_impact(s)
		if _radar_clock >= SfxMap.radar_interval(tti, s.cities_alive()):
			_radar_clock = 0.0
			play(&"radar_ping")
	_update_burn(s)


func _update_burn(s: BattleSim) -> void:
	var clouds := 0
	for x: SimExplosion in s.explosions:
		if PlasmaLayer.is_plasma(s, x):
			clouds += 1
	if clouds > 0 and not _burn.playing:
		var bank: SynthBank = sink.get(&"bank") as SynthBank if sink != null else null
		if bank != null and bank.has_stream(&"plasma_burn") and _burn.is_inside_tree() and VoicePool.can_output():
			_burn.stream = bank.get_stream(&"plasma_burn", 0)
			_burn.play()
	elif clouds == 0 and _burn.playing:
		_burn.stop()

extends Node
## AudioSynth autoload (DESIGN §12). Bakes every SFX (then the music) in ≤ 4 ms slices at boot,
## registers each baked stream as a web sample, owns the Music/SFX buses and the 24-voice SFX pool.
## No class_name: the autoload's name is the global.

signal bake_progress(progress: float)
signal bake_finished

const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"

var bank: SynthBank = SynthBank.new()
var voices: VoicePool
var baking: bool = true
## Sample-playback registrations made (web only).
var registered: int = 0


func _ready() -> void:
	ensure_buses()
	voices = VoicePool.new()
	voices.name = "Voices"
	voices.bank = bank
	add_child(voices)
	voices.set_bus(BUS_SFX)
	bank.on_stream = _on_stream
	bank.queue_sfx()


## Stops every voice so no playback outlives the players (clean exit, no leaks).
func _exit_tree() -> void:
	if voices != null:
		voices.stop_all()


func _process(_delta: float) -> void:
	if not baking:
		return
	var done := bank.step()
	bake_progress.emit(bank.progress())
	if done:
		baking = false
		bake_finished.emit()


## Web builds play Samples (no bus effects), so every baked stream is registered as one.
func _on_stream(_id: StringName, _variant: int, stream: AudioStreamWAV) -> void:
	if OS.has_feature("web"):
		AudioServer.register_stream_as_sample(stream)
		registered += 1


static func ensure_buses() -> void:
	for bus_name: StringName in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


## Bus volumes from the 0..1 settings sliders (0 mutes).
static func set_volumes(master: float, music: float, sfx: float) -> void:
	ensure_buses()
	for pair: Array in [[&"Master", master], [BUS_MUSIC, music], [BUS_SFX, sfx]]:
		var idx := AudioServer.get_bus_index(pair[0] as StringName)
		var level := clampf(float(pair[1]), 0.0, 1.0)
		AudioServer.set_bus_mute(idx, level <= 0.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(level, 0.0001)))


func play(id: StringName, variant: int = -1, volume_db: float = 0.0) -> bool:
	return voices.play(id, variant, -1, volume_db)

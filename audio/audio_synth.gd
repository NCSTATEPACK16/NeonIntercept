extends Node
## AudioSynth autoload (DESIGN §12). Bakes every SFX (then the music) in ≤ 4 ms slices at boot,
## registers each baked stream as a web sample, owns the Music/SFX buses and the 24-voice SFX pool.
## No class_name: the autoload's name is the global.

signal bake_progress(progress: float)
signal bake_finished

const BUS_MUSIC := AudioBuses.MUSIC
const BUS_SFX := AudioBuses.SFX
const SILENT_DB := -80.0

var bank: SynthBank = SynthBank.new()
var voices: VoicePool
var baking: bool = true
## One player per music layer (MusicRecipes), all started in the same frame once baked.
var music: Array[AudioStreamPlayer] = []
var music_started: bool = false
## Sample-playback registrations made (web only).
var registered: int = 0


func _ready() -> void:
	AudioBuses.ensure()
	voices = VoicePool.new()
	voices.name = "Voices"
	voices.bank = bank
	add_child(voices)
	voices.set_bus(BUS_SFX)
	bank.on_stream = _on_stream
	bank.queue_sfx()
	bank.queue_music()
	for layer: int in MusicRecipes.LAYERS:
		var p := AudioStreamPlayer.new()
		p.name = "Music%d" % layer
		p.bus = BUS_MUSIC
		p.volume_db = SILENT_DB
		add_child(p)
		music.append(p)


## Stops every voice so no playback outlives the players (clean exit, no leaks).
func _exit_tree() -> void:
	if voices != null:
		voices.stop_all()
	for p: AudioStreamPlayer in music:
		p.stop()
		p.stream = null


func _process(_delta: float) -> void:
	if not baking:
		return
	var done := bank.step()
	bake_progress.emit(bank.progress())
	if not music_started and bank.music_ready():
		start_music()
	if done:
		baking = false
		bake_finished.emit()


## Starts every music layer in this same frame (silent until the MusicDirector fades them in).
func start_music() -> void:
	for layer: int in MusicRecipes.LAYERS:
		music[layer].stream = bank.get_stream(MusicRecipes.ID, layer)
	music_started = true
	if not VoicePool.can_output():
		return
	for p: AudioStreamPlayer in music:
		p.play()


## Sets one music layer's volume (dB); the MusicDirector calls this every frame.
func set_music_db(layer: int, db: float) -> void:
	if layer >= 0 and layer < music.size():
		music[layer].volume_db = maxf(db, SILENT_DB)


## Web builds play Samples (no bus effects), so every baked stream is registered as one.
func _on_stream(_id: StringName, _variant: int, stream: AudioStreamWAV) -> void:
	if OS.has_feature("web"):
		AudioServer.register_stream_as_sample(stream)
		registered += 1


func play(id: StringName, variant: int = -1, volume_db: float = 0.0) -> bool:
	return voices.play(id, variant, -1, volume_db)

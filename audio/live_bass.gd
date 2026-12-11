class_name LiveBass
extends AudioStreamPlayer
## Optional native-only live bassline (DESIGN §12): an AudioStreamGenerator (playback_type
## Stream) playing the music's bass pattern through a low-pass that opens with threat.
## Off by default (MusicDirector.LIVE_BASS_DEFAULT) and never created on web or headless.

const BUFFER_SECONDS := 0.1
const GAIN := 0.2
const CUTOFF_CALM := 140.0
const CUTOFF_HOT := 1400.0

## 0..1, set by the MusicDirector each frame.
var threat: float = 0.0
var _gen: AudioStreamGeneratorPlayback = null
var _clock: float = 0.0
var _phase: float = 0.0
var _lp: float = 0.0


static func supported() -> bool:
	return not OS.has_feature("web") and VoicePool.can_output()


func _ready() -> void:
	var g := AudioStreamGenerator.new()
	g.mix_rate = SynthJob.RATE
	g.buffer_length = BUFFER_SECONDS
	stream = g
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	bus = &"Music"
	play()
	_gen = get_stream_playback() as AudioStreamGeneratorPlayback


func _exit_tree() -> void:
	stop()
	_gen = null


func _process(_delta: float) -> void:
	if _gen == null:
		return
	var rate := float(SynthJob.RATE)
	var cutoff := lerpf(CUTOFF_CALM, CUTOFF_HOT, clampf(threat, 0.0, 1.0))
	var a := 1.0 - exp(-TAU * cutoff / rate)
	var eighth := MusicRecipes.beat_seconds() * 0.5
	for _i: int in _gen.get_frames_available():
		var t := fposmod(_clock, MusicRecipes.loop_seconds())
		var bar := int(t / MusicRecipes.bar_seconds()) % MusicRecipes.BARS
		var k := int(fposmod(t, MusicRecipes.bar_seconds()) / eighth) % MusicRecipes.BASS_STEPS.size()
		var f := MusicRecipes.hz(float(MusicRecipes.ROOTS[bar] + MusicRecipes.BASS_STEPS[k] - 12))
		_phase = fposmod(_phase + f / rate, 1.0)
		_lp += a * ((2.0 * _phase - 1.0) - _lp)
		_gen.push_frame(Vector2.ONE * (_lp * GAIN))
		_clock += 1.0 / rate

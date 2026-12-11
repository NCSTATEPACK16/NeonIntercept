class_name VoicePool
extends Node
## 24 SFX voices (DESIGN §12): oldest-first stealing, per-SFX (or per-group) caps, cooldowns and
## ±5 % pitch. Bookkeeping uses each voice's expected end time, so it is exact without polling.

const VOICES := 24
const PITCH_JITTER := 0.05


class Voice:
	var player: AudioStreamPlayer
	var id: StringName = &""
	var group: StringName = &""
	var started_ms: int = -1
	var ends_ms: int = -1


var bank: SynthBank
var bus: StringName = &"Master"
var refused: int = 0
var stolen: int = 0
var _voices: Array[Voice] = []
var _last_start: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = SynthBank.SYNTH_SEED
	for i: int in VOICES:
		var v := Voice.new()
		v.player = AudioStreamPlayer.new()
		v.player.bus = bus
		add_child(v.player)
		_voices.append(v)


func voice_count() -> int:
	return _voices.size()


func set_bus(bus_name: StringName) -> void:
	bus = bus_name
	for v: Voice in _voices:
		v.player.bus = bus_name


func _now(now_ms: int) -> int:
	return now_ms if now_ms >= 0 else Time.get_ticks_msec()


func active_count(now_ms: int = -1) -> int:
	var now := _now(now_ms)
	var n := 0
	for v: Voice in _voices:
		if v.ends_ms > now:
			n += 1
	return n


func group_count(group: StringName, now_ms: int = -1) -> int:
	var now := _now(now_ms)
	var n := 0
	for v: Voice in _voices:
		if v.group == group and v.ends_ms > now:
			n += 1
	return n


## Starts `id` (a random take, or take `variant`). Returns false if it isn't baked, is cooling
## down, or its cap is full of louder-priority voices (the oldest of its group is stolen instead).
func play(id: StringName, variant: int = -1, now_ms: int = -1, volume_db: float = 0.0) -> bool:
	if bank == null or not bank.has_stream(id):
		refused += 1
		return false
	var now := _now(now_ms)
	var cool := roundi(SfxRecipes.cooldown(id) * 1000.0)
	if _last_start.has(id) and now - int(_last_start[id]) < cool:
		refused += 1
		return false
	var take := variant if variant >= 0 else _rng.randi_range(0, bank.variant_count(id) - 1)
	var stream := bank.get_stream(id, take)
	if stream == null:
		refused += 1
		return false
	var group := SfxRecipes.group(id)
	var voice: Voice = null
	if group_count(group, now) >= SfxRecipes.cap(id):
		voice = _oldest(now, group)
	else:
		voice = _free_voice(now)
		if voice == null:
			voice = _oldest(now, &"")
	if voice == null:
		refused += 1
		return false
	if voice.ends_ms > now:
		stolen += 1
	var pitch := 1.0 + _rng.randf_range(-PITCH_JITTER, PITCH_JITTER)
	voice.id = id
	voice.group = group
	voice.started_ms = now
	voice.ends_ms = now + roundi(stream.get_length() / pitch * 1000.0)
	voice.player.stream = stream
	voice.player.pitch_scale = pitch
	voice.player.volume_db = volume_db
	if voice.player.is_inside_tree() and can_output():
		voice.player.play()
	_last_start[id] = now
	return true


## False on the Dummy audio driver (headless tests): it never mixes, so a started playback would
## never be released. Bookkeeping (caps, stealing, cooldowns) runs either way.
static func can_output() -> bool:
	return AudioServer.get_driver_name() != "Dummy"


func _free_voice(now: int) -> Voice:
	for v: Voice in _voices:
		if v.ends_ms <= now:
			return v
	return null


## The oldest busy voice (of `group`, or of any group when empty).
func _oldest(now: int, group: StringName) -> Voice:
	var best: Voice = null
	for v: Voice in _voices:
		if v.ends_ms <= now:
			continue
		if group != &"" and v.group != group:
			continue
		if best == null or v.started_ms < best.started_ms:
			best = v
	return best


func stop_all() -> void:
	for v: Voice in _voices:
		v.player.stop()
		v.player.stream = null
		v.ends_ms = -1


func _exit_tree() -> void:
	stop_all()

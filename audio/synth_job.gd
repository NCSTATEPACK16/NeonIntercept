class_name SynthJob
extends RefCounted
## Renders one sound from a recipe (DESIGN §12), BLOCK samples at a time, so the bank can bake
## inside a per-frame time budget. Phases: layers (oscillators + envelopes + per-layer filters,
## summed) → chain (filters, soft-clip, Schroeder reverb; peak tracking) → encode (normalise to
## TARGET_PEAK, 16-bit little-endian) → done (an AudioStreamWAV, 22 050 Hz mono).
##
## Recipe: {"len": seconds, "layers": [layer…], "chain": {…}, "loop": bool}
## Layer keys (all optional but "w"): w (Wave), f / f2 (Hz, exponential sweep over `sweep` s),
## t0 / dur (s), a / d / s / r (ADSR; s = sustain level), g (gain), lp / lp2 (one-pole low-pass Hz,
## swept), hp / hp2 (one-pole high-pass Hz, swept), duty (square), ratio / index (FM), gate (Hz:
## random on/off noise bursts), crush (bits) + hold (sample-and-hold factor).
## Chain keys: lp, hp, drive (soft-clip), reverb (wet mix 0..1), room (0..1).

const RATE := 22050
## unit(): phase × UNIT_STRIDE + layer.
const UNIT_STRIDE := 1000
const BLOCK := 256
const TARGET_PEAK := 0.89
## Schroeder reverb: comb delays (samples at 22 050 Hz) and all-pass delays.
const COMB_DELAYS: Array[int] = [617, 683, 761, 829]
const ALLPASS_DELAYS: Array[int] = [125, 42]
const ALLPASS_GAIN := 0.6
const REVERB_DAMP := 0.35

enum Wave { SINE, SAW, SQUARE, TRI, NOISE, FM }
enum Phase { LAYERS, CHAIN, ENCODE, DONE }

var id: StringName
var variant: int = 0
var recipe: Dictionary
var frames: int = 0
var loop: bool = false
var phase: Phase = Phase.LAYERS
var peak: float = 0.0
var stream: AudioStreamWAV = null

var _buf: PackedFloat32Array = PackedFloat32Array()
var _data: PackedByteArray = PackedByteArray()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _layers: Array = []
var _layer: int = 0
var _cursor: int = 0
# Per-layer running state.
var _ph: float = 0.0
var _ph2: float = 0.0
var _lp_y: float = 0.0
var _hp_y: float = 0.0
var _hp_x: float = 0.0
var _held: float = 0.0
var _gate_on: bool = true
# Chain state.
var _c_lp: float = 0.0
var _c_hp_y: float = 0.0
var _c_hp_x: float = 0.0
## All reverb delay lines live in one flat buffer: line k spans [_rv_off[k], _rv_off[k] + _rv_len[k]).
var _rv: PackedFloat32Array = PackedFloat32Array()
var _rv_off: PackedInt32Array = PackedInt32Array()
var _rv_len: PackedInt32Array = PackedInt32Array()
var _rv_pos: PackedInt32Array = PackedInt32Array()
var _comb_lp: PackedFloat32Array = PackedFloat32Array()


func _init(sound_id: StringName, variant_index: int, sound_recipe: Dictionary, seed_value: int) -> void:
	id = sound_id
	variant = variant_index
	recipe = sound_recipe
	frames = maxi(roundi(float(recipe.get("len", 0.1)) * RATE), 1)
	loop = bool(recipe.get("loop", false))
	_buf.resize(frames)
	_buf.fill(0.0)
	_layers = recipe.get("layers", []) as Array
	_rng.seed = seed_value
	_reset_layer_state()


func is_done() -> bool:
	return phase == Phase.DONE


## 0..1 progress through this job's three passes.
func progress() -> float:
	var passes := float(_layers.size() + 2)
	match phase:
		Phase.LAYERS:
			return (float(_layer) + float(_cursor) / float(frames)) / passes
		Phase.CHAIN:
			return (float(_layers.size()) + float(_cursor) / float(frames)) / passes
		Phase.ENCODE:
			return (float(_layers.size()) + 1.0 + float(_cursor) / float(frames)) / passes
	return 1.0


## Processes one block. Returns true when the stream is ready.
## Which stretch of work the next step() belongs to: changes with the phase and, in LAYERS, with
## the layer. Blocks of one unit cost about the same; a new unit's cost is unknown (SynthBank).
func unit() -> int:
	return int(phase) * UNIT_STRIDE + (_layer if phase == Phase.LAYERS else 0)


func step() -> bool:
	match phase:
		Phase.LAYERS:
			_step_layer()
		Phase.CHAIN:
			_step_chain()
		Phase.ENCODE:
			_step_encode()
	return phase == Phase.DONE


## Renders the whole sound at once (tests, tools).
func render_all() -> AudioStreamWAV:
	while not step():
		pass
	return stream


func _reset_layer_state() -> void:
	_ph = 0.0
	_ph2 = 0.0
	_lp_y = 0.0
	_hp_y = 0.0
	_hp_x = 0.0
	_held = 0.0
	_gate_on = true


func _step_layer() -> void:
	if _layer >= _layers.size():
		phase = Phase.CHAIN
		_cursor = 0
		_setup_chain()
		return
	var layer: Dictionary = _layers[_layer]
	var start := roundi(float(layer.get("t0", 0.0)) * RATE)
	var total := frames - start
	if layer.has("dur"):
		total = mini(total, roundi(float(layer["dur"]) * RATE))
	if total <= 0:
		_next_layer()
		return
	var i1 := mini(_cursor + BLOCK, total)
	_render_layer(layer, start, total, _cursor, i1)
	_cursor = i1
	if _cursor >= total:
		_next_layer()


func _next_layer() -> void:
	_layer += 1
	_cursor = 0
	_reset_layer_state()


func _render_layer(layer: Dictionary, start: int, total: int, i0: int, i1: int) -> void:
	var wave := int(layer.get("w", Wave.SINE))
	var f0 := float(layer.get("f", 440.0))
	var f1 := float(layer.get("f2", f0))
	var dur := float(total) / float(RATE)
	var sweep := maxf(float(layer.get("sweep", dur)), 0.001)
	var att := maxf(float(layer.get("a", 0.004)), 0.0)
	var dec := maxf(float(layer.get("d", 0.0)), 0.0)
	var sus := float(layer.get("s", 1.0 if dec <= 0.0 else 0.0))
	var rel := maxf(float(layer.get("r", 0.02)), 0.0)
	var gain := float(layer.get("g", 0.5))
	var duty := float(layer.get("duty", 0.5))
	var ratio := float(layer.get("ratio", 2.0))
	var index := float(layer.get("index", 2.0))
	var lp0 := float(layer.get("lp", 0.0))
	var lp1 := float(layer.get("lp2", lp0))
	var hp0 := float(layer.get("hp", 0.0))
	var hp1 := float(layer.get("hp2", hp0))
	var gate_hz := float(layer.get("gate", 0.0))
	var gate_len := maxi(roundi(float(RATE) / gate_hz), 1) if gate_hz > 0.0 else 0
	var crush := int(layer.get("crush", 0))
	var hold := maxi(int(layer.get("hold", 1)), 1)
	var levels := float(1 << crush) * 0.5 if crush > 0 else 0.0
	var log_ratio := log(f1 / f0) if f0 > 0.0 and f1 > 0.0 else 0.0
	for i: int in range(i0, i1):
		var t := float(i) / float(RATE)
		# Envelope: attack → decay to sustain → release over the last `rel` seconds.
		var env := 1.0
		if t < att:
			env = t / att
		elif t < att + dec:
			env = lerpf(1.0, sus, (t - att) / dec)
		else:
			env = sus
		var left := dur - t
		if left < rel:
			env *= maxf(left / rel, 0.0)
		var u := minf(t / sweep, 1.0)
		var f := f0 * exp(log_ratio * u)
		var x := 0.0
		match wave:
			Wave.SINE:
				x = sin(TAU * _ph)
			Wave.SAW:
				x = 2.0 * (_ph - floorf(_ph)) - 1.0
			Wave.SQUARE:
				x = 1.0 if _ph - floorf(_ph) < duty else -1.0
			Wave.TRI:
				x = 1.0 - 4.0 * absf(_ph - floorf(_ph) - 0.5)
			Wave.NOISE:
				x = _rng.randf() * 2.0 - 1.0
			Wave.FM:
				x = sin(TAU * _ph + index * env * sin(TAU * _ph2))
				_ph2 += f * ratio / float(RATE)
		_ph += f / float(RATE)
		if gate_len > 0 and i % gate_len == 0:
			_gate_on = _rng.randf() < 0.55
		if gate_len > 0 and not _gate_on:
			x = 0.0
		if crush > 0:
			if i % hold == 0:
				_held = roundf(x * levels) / levels
			x = _held
		if lp0 > 0.0:
			var fc := lerpf(lp0, lp1, u)
			var a := 1.0 - exp(-TAU * fc / float(RATE))
			_lp_y += a * (x - _lp_y)
			x = _lp_y
		if hp0 > 0.0:
			var fh := lerpf(hp0, hp1, u)
			var k := exp(-TAU * fh / float(RATE))
			_hp_y = k * (_hp_y + x - _hp_x)
			_hp_x = x
			x = _hp_y
		_buf[start + i] += x * env * gain


func _setup_chain() -> void:
	var chain: Dictionary = recipe.get("chain", {})
	if float(chain.get("reverb", 0.0)) <= 0.0:
		return
	var total := 0
	for d: int in COMB_DELAYS + ALLPASS_DELAYS:
		_rv_off.append(total)
		_rv_len.append(d)
		_rv_pos.append(0)
		total += d
	_rv.resize(total)
	_rv.fill(0.0)
	_comb_lp.resize(COMB_DELAYS.size())
	_comb_lp.fill(0.0)


func _step_chain() -> void:
	var chain: Dictionary = recipe.get("chain", {})
	var lp := float(chain.get("lp", 0.0))
	var hp := float(chain.get("hp", 0.0))
	var drive := float(chain.get("drive", 0.0))
	var wet := float(chain.get("reverb", 0.0))
	var room := float(chain.get("room", 0.5))
	var feedback := 0.7 + 0.25 * room
	var lp_a := 1.0 - exp(-TAU * lp / float(RATE)) if lp > 0.0 else 1.0
	var hp_k := exp(-TAU * hp / float(RATE)) if hp > 0.0 else 0.0
	var norm := tanh(drive) if drive > 0.0 else 1.0
	var i1 := mini(_cursor + BLOCK, frames)
	for i: int in range(_cursor, i1):
		var x := _buf[i]
		if lp > 0.0:
			_c_lp += lp_a * (x - _c_lp)
			x = _c_lp
		if hp > 0.0:
			_c_hp_y = hp_k * (_c_hp_y + x - _c_hp_x)
			_c_hp_x = x
			x = _c_hp_y
		if drive > 0.0:
			x = tanh(x * drive) / norm
		if wet > 0.0:
			var sum := 0.0
			for c: int in COMB_DELAYS.size():
				var at := _rv_off[c] + _rv_pos[c]
				var y := _rv[at]
				_comb_lp[c] = y + REVERB_DAMP * (_comb_lp[c] - y)
				_rv[at] = x + _comb_lp[c] * feedback
				_rv_pos[c] = (_rv_pos[c] + 1) % _rv_len[c]
				sum += y
			var y2 := sum * 0.25
			for k: int in range(COMB_DELAYS.size(), _rv_len.size()):
				var at := _rv_off[k] + _rv_pos[k]
				var buffered := _rv[at]
				var out := buffered - ALLPASS_GAIN * y2
				_rv[at] = y2 + ALLPASS_GAIN * out
				_rv_pos[k] = (_rv_pos[k] + 1) % _rv_len[k]
				y2 = out
			x = x * (1.0 - wet * 0.5) + y2 * wet
		_buf[i] = x
		peak = maxf(peak, absf(x))
	_cursor = i1
	if _cursor >= frames:
		phase = Phase.ENCODE
		_cursor = 0
		_data.resize(frames * 2)
		# Short fades at both ends kill clicks (loops keep their ends: they are made seamless).
		if not loop:
			var fade := mini(roundi(0.003 * RATE), frames >> 2)
			for k: int in fade:
				var g := float(k) / float(fade)
				_buf[k] *= g
				_buf[frames - 1 - k] *= g


func _step_encode() -> void:
	var scale := TARGET_PEAK / peak if peak > 0.000001 else 0.0
	var i1 := mini(_cursor + BLOCK, frames)
	for i: int in range(_cursor, i1):
		var v := clampf(_buf[i] * scale, -1.0, 1.0)
		_data.encode_s16(i * 2, roundi(v * 32767.0))
	_cursor = i1
	if _cursor >= frames:
		_finish()


func _finish() -> void:
	stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = _data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = frames
	phase = Phase.DONE
	_buf = PackedFloat32Array()


## Samples as floats in -1..1 (tests: RMS, peak, determinism).
static func samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var bytes := wav.data
	var n := bytes.size() >> 1
	out.resize(n)
	for i: int in n:
		out[i] = float(bytes.decode_s16(i * 2)) / 32767.0
	return out

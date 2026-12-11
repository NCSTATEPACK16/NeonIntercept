class_name MusicRecipes
extends RefCounted
## The procedural synthwave score (DESIGN §12): A minor, 112 BPM, 4-bar loops (Am F C G).
## Intensity loops 0–3 are additive layers of equal length that all start in the same frame:
## 0 pad + bass · 1 drums · 2 arpeggio + hats · 3 lead. Intensity n plays layers 0…n.
## Every note ends inside the loop and echoes wrap to its start, so each loop is seamless.

const SINE := SynthJob.Wave.SINE
const SAW := SynthJob.Wave.SAW
const SQUARE := SynthJob.Wave.SQUARE
const TRI := SynthJob.Wave.TRI
const NOISE := SynthJob.Wave.NOISE

const ID := &"music"
const LAYERS := 4
const BPM := 112.0
const BARS := 4
const BEATS_PER_BAR := 4
const STEPS_PER_BEAT := 4
## Mix level of each layer (dB) when fully faded in; the sum of all four stays under 0 dBFS.
const LAYER_DB: Array[float] = [-7.0, -8.0, -11.0, -10.0]
const LAYER_NAMES: Array[String] = ["pad+bass", "drums", "arp+hats", "lead"]

## One chord per bar: root (MIDI) and its triad (MIDI, around A3).
const ROOTS: Array[int] = [45, 41, 48, 43]
const TRIADS: Array = [[57, 60, 64], [53, 57, 60], [55, 60, 64], [55, 59, 62]]
const BASS_STEPS: Array[int] = [0, 0, 12, 0, 0, 0, 12, 7]
## Lead melody: [MIDI note, start (16th steps), length (16th steps)] over the 64 steps.
const MELODY: Array = [
	[76, 0, 6], [74, 6, 2], [72, 8, 4], [71, 12, 4],
	[69, 16, 8], [72, 24, 4], [69, 28, 4],
	[67, 32, 4], [72, 36, 4], [76, 40, 4], [79, 44, 4],
	[74, 48, 8], [71, 56, 4], [74, 60, 4],
]
## Echo of the arpeggio and lead: a dotted eighth later, at this gain.
const ECHO_STEPS := 3
const ECHO_GAIN := 0.35
const DETUNE_CENTS := 7.0


static func beat_seconds() -> float:
	return 60.0 / BPM


static func step_seconds() -> float:
	return beat_seconds() / float(STEPS_PER_BEAT)


static func bar_seconds() -> float:
	return beat_seconds() * float(BEATS_PER_BAR)


static func loop_seconds() -> float:
	return bar_seconds() * float(BARS)


## Exact loop length in samples (189 000 at 22 050 Hz).
static func frames() -> int:
	return roundi(loop_seconds() * float(SynthJob.RATE))


static func hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## The SynthJob recipe for one layer.
static func build(layer: int) -> Dictionary:
	var layers: Array = []
	var chain: Dictionary = {}
	match layer:
		0:
			_pad(layers)
			_bass(layers)
			chain = {"lp": 5200.0}
		1:
			_drums(layers)
			chain = {"drive": 1.3}
		2:
			_arp(layers)
			_hats(layers)
			chain = {"hp": 120.0}
		3:
			_lead(layers)
			chain = {"lp": 4200.0}
	return {"len": loop_seconds(), "loop": true, "layers": layers, "chain": chain}


## A note that starts `t0` s in and lasts `dur` s, clipped so it ends inside the loop.
static func _note(t0: float, dur: float, params: Dictionary) -> Dictionary:
	var at := fposmod(t0, loop_seconds())
	var n := params.duplicate()
	n["t0"] = at
	n["dur"] = minf(dur, loop_seconds() - at - 0.002)
	return n


static func _pad(out: Array) -> void:
	var bar := bar_seconds()
	for b: int in BARS:
		for m: Variant in TRIADS[b] as Array:
			for side: float in [-1.0, 1.0]:
				var f := hz(float(int(m))) * pow(2.0, side * DETUNE_CENTS / 1200.0)
				out.append(_note(b * bar, bar, {"w": SAW, "f": f, "g": 0.1, "a": 0.4, "r": 0.45,
						"lp": 700.0, "lp2": 1500.0}))


static func _bass(out: Array) -> void:
	var eighth := beat_seconds() * 0.5
	for b: int in BARS:
		for k: int in BASS_STEPS.size():
			var f := hz(float(ROOTS[b] + BASS_STEPS[k]))
			var t0 := b * bar_seconds() + k * eighth
			out.append(_note(t0, eighth - 0.01, {"w": SAW, "f": f, "g": 0.42, "a": 0.004, "d": 0.18,
					"s": 0.35, "r": 0.03, "lp": 820.0, "lp2": 260.0}))
			out.append(_note(t0, eighth - 0.01, {"w": SINE, "f": f * 0.5, "g": 0.3, "a": 0.004,
					"d": 0.2, "s": 0.4, "r": 0.03}))


static func _drums(out: Array) -> void:
	var beat := beat_seconds()
	for i: int in BARS * BEATS_PER_BAR:
		var t0 := i * beat
		out.append(_note(t0, 0.3, {"w": SINE, "f": 150.0, "f2": 44.0, "sweep": 0.07, "g": 0.95,
				"a": 0.001, "d": 0.28}))
		if i % 2 == 1:
			out.append(_note(t0, 0.2, {"w": NOISE, "g": 0.5, "a": 0.001, "d": 0.17, "hp": 1400.0,
					"lp": 8000.0}))
			out.append(_note(t0, 0.1, {"w": TRI, "f": 210.0, "f2": 160.0, "g": 0.35, "a": 0.001,
					"d": 0.09}))


static func _arp(out: Array) -> void:
	var step := step_seconds()
	var steps := BARS * BEATS_PER_BAR * STEPS_PER_BEAT
	for i: int in steps:
		var b := i / (BEATS_PER_BAR * STEPS_PER_BEAT)
		var triad: Array = TRIADS[b] as Array
		var notes: Array[int] = [int(triad[0]) + 12, int(triad[1]) + 12, int(triad[2]) + 12, int(triad[0]) + 24]
		var f := hz(float(notes[i % notes.size()]))
		var p := {"w": SQUARE, "f": f, "duty": 0.25, "g": 0.24, "a": 0.002, "d": 0.1, "r": 0.02,
				"lp": 3200.0, "lp2": 1400.0}
		out.append(_note(i * step, 0.12, p))
		var echo := p.duplicate()
		echo["g"] = float(p["g"]) * ECHO_GAIN
		out.append(_note((i + ECHO_STEPS) * step, 0.12, echo))


static func _hats(out: Array) -> void:
	var step := step_seconds()
	for i: int in BARS * BEATS_PER_BAR * STEPS_PER_BEAT:
		if i % 4 == 2:
			out.append(_note(i * step, 0.05, {"w": NOISE, "g": 0.3, "a": 0.001, "d": 0.035,
					"hp": 7000.0}))


static func _lead(out: Array) -> void:
	var step := step_seconds()
	for m: Variant in MELODY:
		var note: Array = m as Array
		var f := hz(float(int(note[0])))
		var t0 := int(note[1]) * step
		var dur := int(note[2]) * step - 0.01
		for side: float in [-1.0, 1.0]:
			var p := {"w": SAW, "f": f * pow(2.0, side * DETUNE_CENTS / 1200.0), "g": 0.17,
					"a": 0.02, "d": 0.2, "s": 0.6, "r": 0.08, "lp": 2600.0, "lp2": 1800.0}
			out.append(_note(t0, dur, p))
			if side > 0.0:
				var echo := p.duplicate()
				echo["g"] = float(p["g"]) * ECHO_GAIN
				out.append(_note(t0 + ECHO_STEPS * step, dur, echo))

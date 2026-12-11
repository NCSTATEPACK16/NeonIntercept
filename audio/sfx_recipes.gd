class_name SfxRecipes
extends RefCounted
## Every SFX in DESIGN §12 as data for SynthJob, with its playback rules.
## SPEC: id → len (s), variants (baked takes; combo_k has one per level k = 2…8), cap (voices at
## once), cooldown (s between starts), group (shared cap; explosions ≤ 4), loop.
## A variant nudges pitch and filters with its own RNG, so takes differ but stay deterministic.

const SINE := SynthJob.Wave.SINE
const SAW := SynthJob.Wave.SAW
const SQUARE := SynthJob.Wave.SQUARE
const TRI := SynthJob.Wave.TRI
const NOISE := SynthJob.Wave.NOISE
const FM := SynthJob.Wave.FM

const SPEC: Dictionary = {
	&"launch_flak": {"len": 0.12, "variants": 3, "cap": 6, "cooldown": 0.03},
	&"launch_plasma": {"len": 0.3, "variants": 2, "cap": 3, "cooldown": 0.05},
	&"launch_rail": {"len": 0.14, "variants": 2, "cap": 4, "cooldown": 0.04},
	&"blast_small": {"len": 0.4, "variants": 4, "cap": 4, "cooldown": 0.03, "group": &"explosion"},
	&"blast_big": {"len": 1.2, "variants": 2, "cap": 4, "cooldown": 0.08, "group": &"explosion"},
	&"plasma_burn": {"len": 1.0, "variants": 1, "cap": 2, "cooldown": 0.1, "loop": true},
	&"emp_crackle": {"len": 0.6, "variants": 2, "cap": 2, "cooldown": 0.2},
	&"ciws_laser": {"len": 0.09, "variants": 3, "cap": 4, "cooldown": 0.04},
	&"radar_ping": {"len": 0.5, "variants": 1, "cap": 1, "cooldown": 0.3},
	&"mirv_split": {"len": 0.35, "variants": 2, "cap": 2, "cooldown": 0.08},
	&"city_hit": {"len": 0.9, "variants": 2, "cap": 2, "cooldown": 0.1},
	&"shield_absorb": {"len": 0.5, "variants": 2, "cap": 2, "cooldown": 0.1},
	&"combo_k": {"len": 0.24, "variants": 7, "cap": 2, "cooldown": 0.05},
	&"dry_click": {"len": 0.04, "variants": 1, "cap": 1, "cooldown": 0.08},
	&"lancer_charge": {"len": 6.0, "variants": 1, "cap": 1, "cooldown": 1.0},
	&"lancer_beam": {"len": 0.9, "variants": 1, "cap": 1, "cooldown": 0.3},
	&"plate_break": {"len": 0.35, "variants": 2, "cap": 3, "cooldown": 0.05},
	&"bay_open": {"len": 0.6, "variants": 1, "cap": 1, "cooldown": 0.3},
	&"ui_tap": {"len": 0.06, "variants": 1, "cap": 2, "cooldown": 0.03},
	&"card_pick": {"len": 0.18, "variants": 1, "cap": 1, "cooldown": 0.1},
	&"reroll": {"len": 0.22, "variants": 1, "cap": 1, "cooldown": 0.1},
	&"wave_start": {"len": 0.9, "variants": 1, "cap": 1, "cooldown": 0.5},
	&"wave_clear": {"len": 1.5, "variants": 1, "cap": 1, "cooldown": 0.5},
	&"game_over": {"len": 2.5, "variants": 1, "cap": 1, "cooldown": 1.0},
	&"victory": {"len": 3.0, "variants": 1, "cap": 1, "cooldown": 1.0},
}
## combo_k notes: A minor pentatonic steps above A4 for k = 2…8.
const COMBO_SEMITONES: Array[int] = [0, 3, 5, 7, 10, 12, 15]
const A4 := 440.0


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in SPEC.keys():
		out.append(k as StringName)
	return out


static func spec(id: StringName) -> Dictionary:
	return SPEC.get(id, {}) as Dictionary


static func variants(id: StringName) -> int:
	return int(spec(id).get("variants", 1))


static func length(id: StringName) -> float:
	return float(spec(id).get("len", 0.1))


static func cap(id: StringName) -> int:
	return int(spec(id).get("cap", 4))


static func cooldown(id: StringName) -> float:
	return float(spec(id).get("cooldown", 0.0))


## Voices of the same group share one cap (explosions).
static func group(id: StringName) -> StringName:
	return spec(id).get("group", id) as StringName


static func semis(n: float) -> float:
	return pow(2.0, n / 12.0)


## The recipe for take `variant` of `id`.
static func build(id: StringName, variant: int, rng: RandomNumberGenerator) -> Dictionary:
	var v := 1.0 + rng.randf_range(-0.06, 0.06) if variant > 0 and rng != null else 1.0
	var layers: Array = []
	var chain: Dictionary = {}
	match id:
		&"launch_flak":
			layers = [
				{"w": NOISE, "g": 0.7, "a": 0.002, "d": 0.1, "hp": 4200.0 * v, "hp2": 700.0, "lp": 9000.0},
				{"w": SINE, "f": 1800.0 * v, "f2": 600.0, "dur": 0.035, "g": 0.35, "a": 0.001, "d": 0.03},
			]
		&"launch_plasma":
			layers = [
				{"w": SAW, "f": 70.0 * v, "f2": 115.0 * v, "g": 0.6, "a": 0.02, "d": 0.26, "lp": 280.0,
					"lp2": 2600.0},
				{"w": SINE, "f": 55.0 * v, "f2": 70.0, "g": 0.5, "a": 0.01, "d": 0.28},
			]
			chain = {"drive": 1.5}
		&"launch_rail":
			layers = [
				{"w": SQUARE, "f": 1600.0 * v, "f2": 900.0, "dur": 0.07, "g": 0.35, "a": 0.001, "d": 0.06},
				{"w": SQUARE, "f": 2100.0 * v, "f2": 1150.0, "t0": 0.005, "dur": 0.07, "g": 0.3, "a": 0.001,
					"d": 0.06, "duty": 0.3},
				{"w": NOISE, "dur": 0.03, "g": 0.25, "a": 0.0005, "d": 0.025, "hp": 3000.0},
			]
			chain = {"hp": 300.0}
		&"blast_small":
			layers = [
				{"w": NOISE, "g": 0.8, "a": 0.001, "d": 0.32, "lp": 3200.0 * v, "lp2": 380.0},
				{"w": SINE, "f": 90.0 * v, "f2": 40.0, "g": 1.0, "a": 0.002, "d": 0.34, "sweep": 0.25},
			]
			chain = {"drive": 1.3}
		&"blast_big":
			layers = [
				{"w": SINE, "f": 55.0 * v, "f2": 28.0, "g": 1.1, "a": 0.003, "d": 0.95, "sweep": 0.6},
				{"w": NOISE, "g": 0.9, "a": 0.002, "d": 0.75, "lp": 1900.0 * v, "lp2": 180.0},
				{"w": SAW, "f": 41.0 * v, "f2": 30.0, "g": 0.35, "a": 0.005, "d": 0.6, "lp": 400.0},
			]
			chain = {"drive": 2.5, "reverb": 0.35, "room": 0.8}
		&"plasma_burn":
			layers = [
				{"w": NOISE, "g": 0.55, "a": 0.0, "r": 0.0, "gate": 34.0, "lp": 2600.0, "hp": 300.0},
				{"w": NOISE, "g": 0.45, "a": 0.0, "r": 0.0, "lp": 260.0},
			]
		&"emp_crackle":
			layers = [
				{"w": NOISE, "g": 0.6, "a": 0.005, "d": 0.55, "gate": 26.0 * v, "crush": 4, "hold": 6},
				{"w": SQUARE, "f": 2400.0 * v, "f2": 3300.0, "dur": 0.05, "g": 0.22, "a": 0.001, "d": 0.045},
				{"w": SQUARE, "f": 2600.0 * v, "f2": 3500.0, "t0": 0.16, "dur": 0.05, "g": 0.2, "a": 0.001,
					"d": 0.045},
				{"w": SQUARE, "f": 2200.0 * v, "f2": 3100.0, "t0": 0.32, "dur": 0.05, "g": 0.18, "a": 0.001,
					"d": 0.045},
			]
		&"ciws_laser":
			layers = [{"w": SQUARE, "f": 3000.0 * v, "f2": 900.0, "g": 0.5, "a": 0.001, "d": 0.085, "duty": 0.3,
				"lp": 7000.0}]
		&"radar_ping":
			layers = [
				{"w": SINE, "f": 1200.0, "dur": 0.09, "g": 0.7, "a": 0.002, "d": 0.08},
				{"w": SINE, "f": 1200.0, "t0": 0.18, "dur": 0.09, "g": 0.3, "a": 0.002, "d": 0.08},
				{"w": SINE, "f": 1200.0, "t0": 0.34, "dur": 0.09, "g": 0.12, "a": 0.002, "d": 0.08},
			]
			chain = {"reverb": 0.25, "room": 0.5}
		&"mirv_split":
			var notes: Array[float] = [880.0, 1318.5, 1760.0]
			for n: int in notes.size():
				layers.append({"w": FM, "f": notes[n] * v, "t0": 0.08 * n, "dur": 0.19, "g": 0.4, "a": 0.002,
					"d": 0.18, "ratio": 3.5, "index": 2.5})
		&"city_hit":
			layers = [
				{"w": NOISE, "g": 1.0, "a": 0.002, "d": 0.5, "lp": 2600.0 * v, "lp2": 300.0},
				{"w": SINE, "f": 60.0 * v, "f2": 30.0, "g": 0.9, "a": 0.003, "d": 0.85},
				{"w": SQUARE, "f": 80.0 * v, "f2": 40.0, "g": 0.3, "a": 0.002, "d": 0.3, "crush": 5, "hold": 3},
			]
			chain = {"drive": 3.0, "reverb": 0.2, "room": 0.6}
		&"shield_absorb":
			layers = [
				{"w": FM, "f": 1400.0 * v, "g": 0.6, "a": 0.002, "d": 0.45, "ratio": 7.1, "index": 3.0},
				{"w": SINE, "f": 2800.0 * v, "g": 0.2, "a": 0.002, "d": 0.3},
			]
			chain = {"reverb": 0.3, "room": 0.6}
		&"combo_k":
			var k := clampi(variant, 0, COMBO_SEMITONES.size() - 1)
			var note := A4 * semis(float(COMBO_SEMITONES[k]))
			var prev := A4 * semis(float(COMBO_SEMITONES[maxi(k - 1, 0)]))
			layers = [
				{"w": TRI, "f": prev, "dur": 0.07, "g": 0.35, "a": 0.002, "d": 0.06},
				{"w": TRI, "f": note, "t0": 0.06, "g": 0.5, "a": 0.002, "d": 0.17},
				{"w": SINE, "f": note * 2.0, "t0": 0.06, "g": 0.2, "a": 0.002, "d": 0.12},
			]
			chain = {"reverb": 0.2, "room": 0.4}
		&"dry_click":
			layers = [
				{"w": NOISE, "g": 0.4, "a": 0.0005, "d": 0.02, "hp": 1500.0, "lp": 3500.0},
				{"w": SINE, "f": 400.0, "g": 0.3, "a": 0.0005, "d": 0.02},
			]
		&"lancer_charge":
			layers = [
				{"w": SAW, "f": 110.0, "f2": 440.0, "g": 0.25, "a": 0.3, "r": 0.1, "lp": 600.0, "lp2": 4000.0},
				{"w": SAW, "f": 111.3, "f2": 445.0, "g": 0.25, "a": 0.3, "r": 0.1, "lp": 600.0, "lp2": 4000.0},
				{"w": NOISE, "g": 0.12, "a": 5.5, "r": 0.1, "hp": 1000.0},
			]
		&"lancer_beam":
			layers = [
				{"w": FM, "f": 90.0, "g": 0.9, "a": 0.003, "d": 0.8, "ratio": 1.5, "index": 6.0},
				{"w": NOISE, "g": 0.6, "a": 0.003, "d": 0.8, "lp": 4000.0, "lp2": 300.0},
			]
			chain = {"drive": 2.0, "reverb": 0.2, "room": 0.6}
		&"plate_break":
			layers = [
				{"w": FM, "f": 520.0 * v, "g": 0.6, "a": 0.001, "d": 0.3, "ratio": 2.76, "index": 4.0},
				{"w": NOISE, "g": 0.4, "a": 0.001, "d": 0.25, "hp": 3000.0},
				{"w": SQUARE, "f": 1900.0 * v, "f2": 2500.0, "t0": 0.03, "dur": 0.05, "g": 0.1, "a": 0.001,
					"d": 0.045},
			]
		&"bay_open":
			layers = [
				{"w": NOISE, "g": 0.5, "a": 0.02, "d": 0.5, "hp": 1500.0, "lp": 6000.0},
				{"w": SAW, "f": 80.0, "f2": 160.0, "g": 0.3, "a": 0.05, "d": 0.55, "lp": 600.0},
			]
		&"ui_tap":
			layers = [{"w": SINE, "f": 1500.0, "g": 0.5, "a": 0.001, "d": 0.05}]
		&"card_pick":
			layers = [
				{"w": TRI, "f": 880.0, "dur": 0.08, "g": 0.45, "a": 0.002, "d": 0.07},
				{"w": TRI, "f": 1320.0, "t0": 0.06, "g": 0.45, "a": 0.002, "d": 0.11},
			]
		&"reroll":
			layers = [
				{"w": SINE, "f": 660.0, "f2": 990.0, "dur": 0.12, "g": 0.4, "a": 0.002, "d": 0.11},
				{"w": TRI, "f": 1320.0, "t0": 0.1, "g": 0.35, "a": 0.002, "d": 0.11},
			]
		&"wave_start":
			for n: int in 4:
				layers.append({"w": SQUARE, "f": 660.0 if n % 2 == 0 else 880.0, "t0": 0.22 * n, "dur": 0.2,
					"g": 0.3, "a": 0.005, "r": 0.03, "lp": 2500.0})
		&"wave_clear":
			for f: float in [440.0, 554.37, 659.26]:
				layers.append({"w": SAW, "f": f, "g": 0.2, "a": 0.3, "s": 0.8, "d": 0.2, "r": 0.6, "lp": 1800.0})
			chain = {"reverb": 0.35, "room": 0.8}
		&"game_over":
			for f: float in [220.0, 261.63, 329.63]:
				for detune: float in [1.0, 1.008]:
					layers.append({"w": SAW, "f": f * detune, "f2": f * detune * 0.7, "g": 0.14, "a": 0.05,
						"d": 2.3, "lp": 1500.0, "lp2": 400.0})
			chain = {"reverb": 0.3, "room": 0.8}
		&"victory":
			for f: float in [440.0, 554.37, 659.26, 880.0]:
				layers.append({"w": SAW, "f": f, "g": 0.13, "a": 0.2, "s": 0.8, "d": 0.2, "r": 0.8, "lp": 2200.0})
			var arp: Array[float] = [880.0, 1108.73, 1318.51, 1760.0, 1318.51, 1108.73, 880.0, 1760.0]
			for n: int in arp.size():
				layers.append({"w": TRI, "f": arp[n], "t0": 0.12 * n, "dur": 0.2, "g": 0.25, "a": 0.002,
					"d": 0.18})
			chain = {"reverb": 0.35, "room": 0.8}
	return {"len": length(id), "layers": layers, "chain": chain, "loop": bool(spec(id).get("loop", false))}

extends SceneTree
## Debug-only listening check (S4.5): renders 20 s of the mix (the music climbing through its
## four intensities, then a scripted skirmish of SFX with ducking, ending on the game-over
## stinger) to build/qa/audio_preview.wav. A generated build output: never commit it.
##   godot --headless --path . -s res://tools/audio_preview.gd

const OUT := "res://build/qa/audio_preview.wav"
const SECONDS := 20.0
const CONTROL_DT := 1.0 / 60.0
const SFX_DB := -4.0
## Intensity script: [from (s), intensity].
const LEVELS: Array = [[0.0, 0], [3.0, 1], [7.0, 2], [12.0, 3], [17.5, -1]]
## SFX script: [time (s), id, take].
const HITS: Array = [
	[3.0, &"wave_start", 0], [4.0, &"launch_flak", 0], [4.6, &"blast_small", 0],
	[5.0, &"launch_flak", 1], [5.5, &"blast_small", 1], [6.2, &"radar_ping", 0],
	[7.4, &"launch_rail", 0], [7.8, &"blast_small", 2], [8.0, &"combo_k", 0],
	[9.0, &"launch_plasma", 0], [9.4, &"blast_big", 0], [10.2, &"combo_k", 2],
	[11.0, &"ciws_laser", 0], [11.1, &"ciws_laser", 1], [11.6, &"mirv_split", 0],
	[12.4, &"emp_crackle", 0], [13.0, &"city_hit", 0], [14.0, &"shield_absorb", 0],
	[15.0, &"plate_break", 0], [15.6, &"lancer_beam", 0], [16.4, &"blast_big", 1],
	[17.5, &"game_over", 0],
]


func _initialize() -> void:
	var bank := SynthBank.new()
	bank.queue_sfx()
	bank.queue_music()
	bank.bake_all()
	var rate := SynthJob.RATE
	var total := roundi(SECONDS * rate)
	var mix := PackedFloat32Array()
	mix.resize(total)
	mix.fill(0.0)
	_add_music(bank, mix)
	var sfx_gain := db_to_linear(SFX_DB)
	for h: Variant in HITS:
		var hit: Array = h as Array
		var wav := bank.get_stream(hit[1] as StringName, int(hit[2]))
		var x := SynthJob.samples(wav)
		var at := roundi(float(hit[0]) * rate)
		for i: int in mini(x.size(), total - at):
			mix[at + i] += x[i] * sfx_gain
	var data := PackedByteArray()
	data.resize(total * 2)
	for i: int in total:
		data.encode_s16(i * 2, roundi(tanh(mix[i]) * 32767.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = rate
	out.data = data
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := out.save_to_wav(ProjectSettings.globalize_path(OUT))
	print("AUDIO_PREVIEW %s %s (%.1f s)" % ["ok" if err == OK else "error %d" % err,
			ProjectSettings.globalize_path(OUT), SECONDS])
	quit(0 if err == OK else 1)


## The four layers looped, with the MusicDirector's fades and ducks applied per control tick.
func _add_music(bank: SynthBank, mix: PackedFloat32Array) -> void:
	var rate := float(SynthJob.RATE)
	var loops: Array[PackedFloat32Array] = []
	for layer: int in MusicRecipes.LAYERS:
		loops.append(SynthJob.samples(bank.get_stream(MusicRecipes.ID, layer)))
	var frames := MusicRecipes.frames()
	var d := MusicDirector.new()
	var per_tick := roundi(CONTROL_DT * rate)
	var hit := 0
	var i := 0
	while i < mix.size():
		var t := float(i) / rate
		while hit < HITS.size() and float((HITS[hit] as Array)[0]) <= t:
			var id := (HITS[hit] as Array)[1] as StringName
			if id in [&"blast_big", &"city_hit", &"wave_start", &"game_over"]:
				d.duck()
			hit += 1
		d.step(CONTROL_DT, _level_at(t))
		var g := PackedFloat32Array()
		for k: int in MusicRecipes.LAYERS:
			var db := d.layer_db(k)
			g.append(0.0 if db <= MusicDirector.SILENT_DB else db_to_linear(db))
		for j: int in mini(per_tick, mix.size() - i):
			var at := (i + j) % frames
			var s := 0.0
			for k: int in MusicRecipes.LAYERS:
				s += loops[k][at] * g[k]
			mix[i + j] += s
		i += per_tick
	d.free()


func _level_at(t: float) -> int:
	var out := 0
	for row: Variant in LEVELS:
		if t >= float((row as Array)[0]):
			out = int((row as Array)[1])
	return out

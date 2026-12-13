class_name SynthBank
extends RefCounted
## The bake queue (DESIGN §12): SynthJobs run in order, SFX first and music after, inside a
## per-frame budget (≤ 4 ms). Baked streams are kept per id, one entry per variant.

const SLICE_BUDGET_USEC := 4000
## Headroom on the predicted next-block cost, and how fast an expensive block is forgotten.
const COST_MARGIN := 1.5
const COST_DECAY := 0.99
## A block's cost depends on its unit (job × phase × layer): 0.1–2.5 ms per 256 samples. Within a
## unit the prediction is that unit's own cost; a new unit starts mid-slice only while at least
## UNKNOWN_UNIT_SHARE of the budget is left, since its first block can't be predicted (D045).
const UNKNOWN_UNIT_SHARE := 0.7
const SYNTH_SEED := 1983
## Bump when any recipe changes (cache keys, if a cache is ever added).
const SYNTH_VERSION := 1

## id → Array of AudioStreamWAV (index = variant).
var streams: Dictionary = {}
## Called with (id, variant, stream) as each stream finishes (web registers samples here).
var on_stream: Callable = Callable()
var max_slice_usec: int = 0
var total_usec: int = 0
var slices: int = 0
var _queue: Array[SynthJob] = []
var _total_jobs: int = 0
var _done_jobs: int = 0
var _block_cost_usec: float = 0.0
## The unit the last block ran in: [job, unit()].
var _last_job: SynthJob = null
var _last_unit: int = -1


## Deterministic per-take seed.
static func seed_for(id: StringName, variant: int, synth_seed: int = SYNTH_SEED) -> int:
	return hash("%s#%d@%d" % [id, variant, synth_seed])


func queue_sfx(synth_seed: int = SYNTH_SEED) -> void:
	for id: StringName in SfxRecipes.ids():
		for v: int in SfxRecipes.variants(id):
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_for(id, v, synth_seed) ^ 0x5F3759DF
			queue(id, v, SfxRecipes.build(id, v, rng), seed_for(id, v, synth_seed))


## The music layers (MusicRecipes), stored as takes 0…3 of `music`; queue after the SFX.
func queue_music(synth_seed: int = SYNTH_SEED) -> void:
	for layer: int in MusicRecipes.LAYERS:
		queue(MusicRecipes.ID, layer, MusicRecipes.build(layer), seed_for(MusicRecipes.ID, layer, synth_seed))


## True once every music layer is baked.
func music_ready() -> bool:
	if variant_count(MusicRecipes.ID) < MusicRecipes.LAYERS:
		return false
	for layer: int in MusicRecipes.LAYERS:
		if get_stream(MusicRecipes.ID, layer) == null:
			return false
	return true


func queue(id: StringName, variant: int, recipe: Dictionary, seed_value: int) -> void:
	_queue.append(SynthJob.new(id, variant, recipe, seed_value))
	_total_jobs += 1


func pending() -> int:
	return _queue.size()


func is_done() -> bool:
	return _queue.is_empty()


func progress() -> float:
	if _total_jobs == 0:
		return 1.0
	var partial := _queue[0].progress() if not _queue.is_empty() else 0.0
	return clampf((float(_done_jobs) + partial) / float(_total_jobs), 0.0, 1.0)


## Bakes until the budget would be exceeded. Returns true when the queue is empty.
func step(budget_usec: int = SLICE_BUDGET_USEC) -> bool:
	if _queue.is_empty():
		return true
	var start := Time.get_ticks_usec()
	var blocks := 0
	while not _queue.is_empty():
		var now := Time.get_ticks_usec()
		var job := _queue[0]
		var same_unit := job == _last_job and job.unit() == _last_unit
		# Always make progress: the first block of a slice runs even if the prediction is high.
		if blocks > 0:
			var used := float(now - start)
			if same_unit and used + _block_cost_usec * COST_MARGIN > float(budget_usec):
				break
			if not same_unit and used > float(budget_usec) * (1.0 - UNKNOWN_UNIT_SHARE):
				break
		var unit := job.unit()
		var done := job.step()
		blocks += 1
		var cost := float(Time.get_ticks_usec() - now)
		_block_cost_usec = maxf(_block_cost_usec * COST_DECAY, cost) if same_unit else cost
		_last_job = job
		_last_unit = unit
		if done:
			_queue.pop_front()
			_done_jobs += 1
			_store(job)
	var elapsed := Time.get_ticks_usec() - start
	max_slice_usec = maxi(max_slice_usec, elapsed)
	total_usec += elapsed
	slices += 1
	return _queue.is_empty()


## Bakes everything now (tools and tests that don't care about slicing).
func bake_all() -> void:
	while not step(1_000_000_000):
		pass


func _store(job: SynthJob) -> void:
	var list: Array = streams.get(job.id, []) as Array
	while list.size() <= job.variant:
		list.append(null)
	list[job.variant] = job.stream
	streams[job.id] = list
	if on_stream.is_valid():
		on_stream.call(job.id, job.variant, job.stream)


func has_stream(id: StringName) -> bool:
	var list: Array = streams.get(id, []) as Array
	for s: Variant in list:
		if s != null:
			return true
	return false


## Take `variant` of `id` (or null if it isn't baked yet).
func get_stream(id: StringName, variant: int) -> AudioStreamWAV:
	var list: Array = streams.get(id, []) as Array
	if variant < 0 or variant >= list.size():
		return null
	return list[variant] as AudioStreamWAV


func variant_count(id: StringName) -> int:
	return (streams.get(id, []) as Array).size()

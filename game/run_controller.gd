class_name RunController
extends Node
## Owns the BattleSim for one run: fixed-step accumulator, time scale, pause, and the run state
## machine (DESIGN §7): TITLE (attract mode, V2.1) → WAVE_INTRO → PLAYING (combat) → WAVE_CLEAR → TALLY →
## DRAFT (waits for pick() / reroll(), DESIGN §9) → WAVE_INTRO … ; wave 15 clears into VICTORY; all
## cities lost → GAME_OVER. Turns taps into sim commands and forwards drained sim events.

signal state_changed(new_state: State)
signal sim_events(events: Array[SimEvent])
## A draft opened or was rerolled: the cards on the table.
signal draft_changed(offer: Array[UpgradeDef])
## The player took card `index` (already applied to the sim's Modifiers).
signal upgrade_picked(def: UpgradeDef, index: int)
## The run ended (GAME_OVER or VICTORY): Main records it.
signal run_finished(victory: bool)

enum State { TITLE, WAVE_INTRO, PLAYING, WAVE_CLEAR, TALLY, DRAFT, GAME_OVER, VICTORY }

const MAX_STEPS_PER_FRAME := 5
const STEP_EPSILON := 0.000001
const RESTART_SEED_STRIDE := 7919

var sim: BattleSim
var selector: BatterySelector = BatterySelector.new()
var state: State = State.TITLE
var mode: RunModes.Mode = RunModes.Mode.RUN
var paused: bool = false
var time_scale: float = 1.0
## Tests turn this off and call advance_ticks() themselves.
var auto_step: bool = true
## False when the run was started with a scripted plan: later waves are empty.
var directed_waves: bool = true
var state_ticks: int = 0
## The wave being introduced or fought (sim.wave only changes when combat starts).
var wave_number: int = 0
## Attract mode (V2.1): the title's demo battle. A directed wave runs in State.TITLE; Main feeds it
## AutoPilot commands. It never records, counts shots, drafts or leaves TITLE on its own: when its
## wave clears or its cities fall it restarts on the next ATTRACT_WAVES entry.
var attract: bool = false
## v3.4 (D046): the current run's replay log (directed runs only; null in attract and scripted
## runs). Every sim-changing call below is written to it with its tick.
var recorder: ReplayLog = null
## v3.4: an attract replay plays this back (the title shows the best run instead of the bot).
var replay: ReplayPlayer = null
## v3.4: the saved best run Main hands over; every ATTRACT_REPLAY_EVERY-th attract plays it.
var attract_replay: ReplayLog = null
## v3.4: set when an attract replay stopped because it no longer matched the sim (Main drops it).
var replay_rejected: bool = false
var attract_runs: int = 0
var _attract_over_ticks: int = -1

var _accumulator: float = 0.0
var _last_shots: int = -1
## Interceptors fired this run, counted from the sim's FIRED events (what __NEON_SHOTS reports).
var _fired: int = 0


## Starts a run. With a scripted `first_plan` (tests) the first wave starts at once and later waves
## are empty; otherwise every wave is planned by the WaveDirector and opens with WAVE_INTRO.
## `first_wave` > 1 starts mid-run (tests, QA).
func start_run(seed_value: int, first_plan: Array[SimSpawn] = [], first_wave: int = 1,
		run_mode: RunModes.Mode = RunModes.Mode.RUN) -> void:
	_reset(seed_value, run_mode, first_wave)
	directed_waves = first_plan.is_empty()
	if directed_waves:
		recorder = ReplayLog.new(seed_value, run_mode)
		_set_state(State.WAVE_INTRO)
	else:
		sim.start_wave(wave_number, first_plan)
		_set_state(State.PLAYING)
	_sync_shots()


## Starts (or restarts) the title's attract battle: directed wave `wave` from `seed_value`, in TITLE.
func start_attract(seed_value: int, wave: int) -> void:
	_reset(seed_value, RunModes.Mode.RUN, wave)
	attract = true
	_attract_over_ticks = -1
	directed_waves = true
	sim.start_directed_wave(wave_number)
	_set_state(State.TITLE)
	_sync_shots()


## v3.4: the title's attract shows a saved run from its first tick (replayed in State.TITLE). It
## ends after Catalog.ATTRACT_REPLAY_SECONDS, at the end of the log or on a desync, and the attract
## carries on with bot waves.
func start_replay_attract(log: ReplayLog) -> void:
	_reset(log.run_seed, log.mode as RunModes.Mode, 1)
	attract = true
	_attract_over_ticks = -1
	directed_waves = true
	replay = ReplayPlayer.new(log)
	_set_state(State.TITLE)
	_sync_shots()


## The next attract: the saved replay every ATTRACT_REPLAY_EVERY-th time, else the next bot wave.
func _next_attract() -> void:
	attract_runs += 1
	var from_replay := replay != null
	if attract_replay != null and not from_replay and attract_runs % Catalog.ATTRACT_REPLAY_EVERY == 0:
		start_replay_attract(attract_replay)
		return
	var wave := Catalog.ATTRACT_WAVES[0] if from_replay else next_attract_wave(wave_number)
	start_attract(sim.run_seed + RESTART_SEED_STRIDE, wave)


## True while an attract replay has nothing on the field and its next call is a while off (the
## player was reading a draft): the title fast-forwards through it.
func replay_idle() -> bool:
	return replay != null and sim.enemies.is_empty() and sim.interceptors.is_empty() \
		and sim.explosions.is_empty() and sim.spawns_remaining() == 0


## The attract wave after `wave` in Catalog.ATTRACT_WAVES (wraps).
static func next_attract_wave(wave: int) -> int:
	var i := Catalog.ATTRACT_WAVES.find(wave)
	return Catalog.ATTRACT_WAVES[(i + 1) % Catalog.ATTRACT_WAVES.size()]


func _reset(seed_value: int, run_mode: RunModes.Mode, first_wave: int) -> void:
	mode = run_mode
	attract = false
	recorder = null
	replay = null
	sim = BattleSim.new(seed_value)
	selector.set_auto()
	paused = false
	_accumulator = 0.0
	_last_shots = -1
	_fired = 0
	wave_number = maxi(first_wave, 1)


## Retry in the same mode: a new seed, except the Daily Strike, which replays the day's seed.
func restart() -> void:
	var next_seed := (sim.run_seed + RESTART_SEED_STRIDE) if sim != null else RESTART_SEED_STRIDE
	if mode == RunModes.Mode.DAILY and sim != null:
		next_seed = sim.run_seed
	start_run(next_seed, [] as Array[SimSpawn], 1, mode)


func shots_fired() -> int:
	return _fired


func set_paused(value: bool) -> void:
	paused = value


func arm(battery: int) -> void:
	selector.arm(battery)


func set_auto() -> void:
	selector.set_auto()


## A tap/click in playfield coordinates.
func handle_tap(world: Vector2) -> void:
	if sim == null:
		return
	if paused:
		paused = false
		return
	if is_run_over():
		if state_ticks >= roundi(Catalog.RETRY_DELAY_SECONDS / BattleSim.DT):
			restart()
		return
	if not accepts_fire():
		return
	var silo := BatterySelector.silo_at(world, sim.weapons)
	if silo >= 0:
		selector.arm(silo)
		return
	var command := selector.command_for(world, sim.tick)
	command.target = ReplayLog.quantize(command.target)
	if recorder != null:
		recorder.add_fire(command)
	sim.queue_command(command)


func _process(delta: float) -> void:
	if sim == null or paused or not auto_step:
		return
	var speed := Catalog.ATTRACT_IDLE_SPEED if replay_idle() else 1.0
	_accumulator += delta * time_scale * speed
	var steps := 0
	while _accumulator >= BattleSim.DT - STEP_EPSILON and steps < MAX_STEPS_PER_FRAME:
		_accumulator -= BattleSim.DT
		advance_ticks(1)
		steps += 1
	if steps >= MAX_STEPS_PER_FRAME:
		_accumulator = 0.0


func is_run_over() -> bool:
	return state == State.GAME_OVER or state == State.VICTORY


## Shots are refused while the tally and draft are on screen.
func accepts_fire() -> bool:
	return state == State.WAVE_INTRO or state == State.PLAYING or state == State.WAVE_CLEAR


func advance_ticks(count: int) -> void:
	for _i: int in count:
		if replay != null:
			replay.apply_due(sim)
		sim.step()
		state_ticks += 1
		var events := sim.drain_events()
		_handle_events(events)
		_advance_flow()
	_sync_shots()


func _advance_flow() -> void:
	match state:
		State.TITLE:
			if replay != null:
				if replay.desynced:
					replay_rejected = true
					attract_replay = null
				if replay.desynced or state_ticks >= _ticks(Catalog.ATTRACT_REPLAY_SECONDS) \
						or (_attract_over_ticks >= 0 and state_ticks - _attract_over_ticks >= _ticks(Catalog.ATTRACT_RESTART_SECONDS)):
					_next_attract()
			elif attract and _attract_over_ticks >= 0 and state_ticks - _attract_over_ticks >= _ticks(Catalog.ATTRACT_RESTART_SECONDS):
				_next_attract()
		State.WAVE_INTRO:
			if state_ticks >= _ticks(Catalog.WAVE_INTRO_SECONDS):
				_begin_combat()
		State.WAVE_CLEAR:
			if state_ticks >= _ticks(Catalog.WAVE_CLEAR_SECONDS):
				_set_state(State.TALLY)
		State.TALLY:
			if state_ticks >= _ticks(Catalog.TALLY_SECONDS):
				if RunModes.has_last_wave(mode) and wave_number >= Catalog.RUN_WAVES:
					_set_state(State.VICTORY)
				else:
					_open_draft()


func _open_draft() -> void:
	if recorder != null:
		recorder.add(sim.tick, ReplayLog.Op.DRAFT_OPEN)
	var offer := sim.open_draft()
	if offer.is_empty():
		_next_wave()
		return
	_set_state(State.DRAFT)
	draft_changed.emit(offer)


## Takes card `index` of the current draft (DRAFT only). Returns false when refused.
func pick(index: int) -> bool:
	if state != State.DRAFT or paused:
		return false
	if recorder != null:
		recorder.add(sim.tick, ReplayLog.Op.PICK, index)
	var def := sim.pick_draft(index)
	if def == null:
		return false
	upgrade_picked.emit(def, index)
	_next_wave()
	return true


## Uses the run's one reroll (DRAFT only). Returns false when refused.
func reroll() -> bool:
	if state != State.DRAFT or paused or not sim.draft.can_reroll():
		return false
	if recorder != null:
		recorder.add(sim.tick, ReplayLog.Op.REROLL)
	draft_changed.emit(sim.reroll_draft())
	return true


func _next_wave() -> void:
	wave_number += 1
	_set_state(State.WAVE_INTRO)


static func _ticks(seconds: float) -> int:
	return roundi(seconds / BattleSim.DT)


func _begin_combat() -> void:
	if directed_waves:
		if recorder != null:
			recorder.add(sim.tick, ReplayLog.Op.WAVE, wave_number, sim.score)
		sim.start_directed_wave(wave_number)
	else:
		sim.start_wave(wave_number, [] as Array[SimSpawn])
	_set_state(State.PLAYING)


func _handle_events(events: Array[SimEvent]) -> void:
	if events.is_empty():
		return
	if attract:
		for e: SimEvent in events:
			# A bot attract ends with its one wave; a replay at game over or once its log has run out.
			var over := e.type == SimEvent.Type.GAME_OVER or (e.type == SimEvent.Type.WAVE_CLEAR \
				and (replay == null or replay.finished()))
			if over and _attract_over_ticks < 0:
				_attract_over_ticks = state_ticks
		sim_events.emit(events)
		return
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.FIRED:
				_fired += 1
			SimEvent.Type.WAVE_CLEAR:
				if state == State.PLAYING:
					_set_state(State.WAVE_CLEAR)
			SimEvent.Type.GAME_OVER:
				_set_state(State.GAME_OVER)
	sim_events.emit(events)


func _set_state(new_state: State) -> void:
	state = new_state
	state_ticks = 0
	WebHooks.set_state(hook_state(new_state))
	state_changed.emit(new_state)
	if new_state == State.GAME_OVER or new_state == State.VICTORY:
		run_finished.emit(new_state == State.VICTORY)


func _sync_shots() -> void:
	if _fired != _last_shots:
		_last_shots = _fired
		WebHooks.set_shots(_last_shots)


## The WebHooks state string for a run state (intro, clear and tally are still "PLAYING").
static func hook_state(s: State) -> String:
	match s:
		State.TITLE:
			return "TITLE"
		State.DRAFT:
			return "DRAFT"
		State.GAME_OVER:
			return "GAME_OVER"
		State.VICTORY:
			return "VICTORY"
	return "PLAYING"

class_name CinemaOverlay
extends Control
## V2.4 wave cinematics, drawn on the HUD layer just behind the HUD text:
##   WAVE_INTRO: letterbox bars slide in and a title card types on: "WAVE 04" between two rules
##     that draw outwards, then a threat briefing from the wave's plan ("INBOUND 18 · ICBM ×12 ·
##     MIRV ×3"), or on boss waves red hazard-striped bars and "WARNING · SIEGE LANCER".
##   PLAYING: the bars slide away.
##   WAVE_CLEAR: the bars return, a light sweeps across the banner and "SECTOR SECURED" spaces
##     out under it. TALLY: the bars leave.
## Every clock is the run's state_ticks, so the cinematics follow hit-stop and slow-mo and are
## deterministic (QA, tests). The plan comes from WaveDirector.build(), which is pure; it is cached.

const BAR_SHARE := 0.085
const BAR_ALPHA := 0.9
const BAR_IN := 0.35
const BAR_OUT := 0.45
## Card layout as shares of the safe rect's height, and sizes.
const CARD_Y := 0.34
const CARD_HEIGHT := 70.0
const BRIEF_HEIGHT := 18.0
const BRIEF_GAP := 34.0
const RULE := 220.0
const RULE_GAP := 34.0
## Typing: the wave title over TYPE_SECONDS, then the briefing over BRIEF_TYPE after BRIEF_DELAY.
const TYPE_SECONDS := 0.3
const BRIEF_DELAY := 0.35
const BRIEF_TYPE := 0.45
const CARD_OUT := 0.25
## Boss bars: hazard stripes scrolling sideways.
const STRIPE_GAP := 34.0
const STRIPE_SPEED := 60.0
const WARN_HZ := 3.0
## Wave clear sweep.
const SWEEP_SECONDS := 0.55
const SWEEP_WIDTH := 120.0
const SECURED := "SECTOR SECURED"
const SECURED_HEIGHT := 20.0
const SECURED_Y := Hud.BANNER_Y
## V2.5 game over: the field darkens behind the banner and "ALL CITIES LOST" fades in above it.
const LOST := "ALL CITIES LOST"
const LOST_HEIGHT := 22.0
const LOST_DARKEN := 0.55
const LOST_IN := 1.2

var run: RunController
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
var _plan_key: Vector2i = Vector2i(-1, -1)
var _brief: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(controller: RunController) -> void:
	run = controller


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


## Seconds the run has spent in its current state (sim time).
func state_seconds() -> float:
	return float(run.state_ticks) * BattleSim.DT if run != null else 0.0


## 0..1 bar cover for a run state `s` that has lasted `t` seconds.
static func bar_cover(s: RunController.State, t: float) -> float:
	match s:
		RunController.State.WAVE_INTRO, RunController.State.WAVE_CLEAR:
			return smoothstep(0.0, BAR_IN, t)
		RunController.State.PLAYING:
			return 1.0 - smoothstep(0.0, BAR_OUT, t)
		RunController.State.TALLY:
			return 1.0 - smoothstep(0.0, BAR_OUT, t)
	return 0.0


## The first `share` of `text` (typing), at least nothing and at most all of it.
static func type_on(text: String, share: float) -> String:
	return text.substr(0, clampi(floori(float(text.length()) * share + 0.0001), 0, text.length()))


## "WAVE 04" (endless waves keep counting).
static func wave_title(wave: int) -> String:
	return "WAVE %02d" % wave


## "INBOUND 18  ·  ICBM ×12  ·  MIRV ×3": the plan's threats, most numerous first.
static func threat_brief(def: WaveDef) -> String:
	if def == null:
		return ""
	var counts: Dictionary = {}
	var order: Array[String] = []
	for sp: SimSpawn in def.spawns:
		var label := sp.def.display_name.to_upper()
		if not counts.has(label):
			counts[label] = 0
			order.append(label)
		counts[label] = int(counts[label]) + 1
	order.sort_custom(func(a: String, b: String) -> bool: return int(counts[a]) > int(counts[b]))
	var parts := PackedStringArray(["INBOUND %d" % def.spawns.size()])
	for label: String in order:
		parts.append("%s ×%d" % [label, int(counts[label])])
	return "  ·  ".join(parts)


## The briefing for the run's current wave (cached per seed and wave).
func brief() -> String:
	if run == null or run.sim == null:
		return ""
	var key := Vector2i(run.sim.run_seed, run.wave_number)
	if key != _plan_key:
		_plan_key = key
		_brief = threat_brief(WaveDirector.build(run.sim.run_seed, run.wave_number)) if run.directed_waves else ""
	return _brief


func _draw() -> void:
	if run == null or run.sim == null or run.attract:
		return
	var t := state_seconds()
	var cover := bar_cover(run.state, t)
	var boss := Catalog.boss_for_wave(run.wave_number)
	var batch := NeonBatch.new()
	if cover > 0.0:
		_bars(batch, cover, boss != null and run.state != RunController.State.WAVE_CLEAR and run.state != RunController.State.TALLY)
	match run.state:
		RunController.State.WAVE_INTRO:
			_card(batch, t, boss)
		RunController.State.PLAYING:
			if t < CARD_OUT:
				_card(batch, Catalog.WAVE_INTRO_SECONDS, boss, 1.0 - t / CARD_OUT)
		RunController.State.WAVE_CLEAR:
			_secured(batch, t)
		RunController.State.GAME_OVER:
			_lost(batch, t)
	batch.flush(self)


func _lost(batch: NeonBatch, t: float) -> void:
	var k := smoothstep(0.0, LOST_IN, t)
	draw_rect(get_rect(), Color(Palette.BG_TOP, LOST_DARKEN * k))
	var y := safe_rect.position.y + safe_rect.size.y * Hud.BANNER_Y - LOST_HEIGHT - 6.0
	var w := VectorFont.measure(LOST, LOST_HEIGHT)
	VectorFont.add_to(batch, LOST, Vector2(safe_rect.get_center().x - w * 0.5, y), LOST_HEIGHT,
		Color(Palette.HUD_WARN, k))


func _bars(batch: NeonBatch, cover: float, hazard: bool) -> void:
	var full := get_rect()
	var h := full.size.y * BAR_SHARE * cover
	var top := Rect2(full.position, Vector2(full.size.x, h))
	var bottom := Rect2(Vector2(full.position.x, full.end.y - h), Vector2(full.size.x, h))
	draw_rect(top, Color(Palette.BG_TOP, BAR_ALPHA * cover))
	draw_rect(bottom, Color(Palette.BG_TOP, BAR_ALPHA * cover))
	var edge := Palette.HUD_WARN if hazard else Palette.CITY_LINE
	batch.add_line(Vector2(full.position.x, top.end.y), Vector2(full.end.x, top.end.y), Color(edge, 0.4 * cover), 0.4)
	batch.add_line(Vector2(full.position.x, bottom.position.y), Vector2(full.end.x, bottom.position.y),
		Color(edge, 0.4 * cover), 0.4)
	if not hazard:
		return
	# Hazard stripes in the bottom bar, scrolling.
	var shift := fmod(state_seconds() * STRIPE_SPEED, STRIPE_GAP)
	var x := full.position.x - STRIPE_GAP + shift
	var warn := Color(Palette.HUD_WARN, 0.35 * cover)
	while x < full.end.x + STRIPE_GAP:
		batch.add_line(Vector2(x, bottom.end.y), Vector2(x + h * 0.6, bottom.position.y + 2.0), warn, 0.5)
		batch.add_line(Vector2(x + h * 0.6, top.end.y - 2.0), Vector2(x, top.position.y), warn, 0.5)
		x += STRIPE_GAP


func _card(batch: NeonBatch, t: float, boss: EnemyDef, alpha: float = 1.0) -> void:
	var c := Vector2(safe_rect.get_center().x, safe_rect.position.y + safe_rect.size.y * CARD_Y)
	var tint := Palette.HUD_WARN if boss != null else Palette.CITY_LINE
	var title := wave_title(run.wave_number)
	var shown := type_on(title, t / TYPE_SECONDS)
	var full_w := VectorFont.measure(title, CARD_HEIGHT)
	var left := c.x - full_w * 0.5
	VectorFont.add_to(batch, shown, Vector2(left, c.y - CARD_HEIGHT * 0.5), CARD_HEIGHT, Color(tint, alpha))
	if shown.length() < title.length():
		# A block cursor after the typed letters.
		var cx := left + VectorFont.measure(shown + "I", CARD_HEIGHT) - CARD_HEIGHT * 0.1
		batch.add_line(Vector2(cx, c.y - CARD_HEIGHT * 0.5), Vector2(cx, c.y + CARD_HEIGHT * 0.5),
			Color(Palette.BLAST_CORE_A, alpha), 1.0)
	var rule := RULE * smoothstep(0.0, TYPE_SECONDS + BRIEF_DELAY, t)
	var half := full_w * 0.5 + RULE_GAP
	var rc := Color(tint, 0.6 * alpha)
	batch.add_line(Vector2(c.x - half - rule, c.y), Vector2(c.x - half, c.y), rc, 0.5)
	batch.add_line(Vector2(c.x + half, c.y), Vector2(c.x + half + rule, c.y), rc, 0.5)
	var sub := ""
	var sub_color := Color(Palette.HUD_TEXT, 0.85 * alpha)
	if boss != null:
		sub = "WARNING  ·  " + boss.display_name.to_upper()
		if sin(state_seconds() * TAU * WARN_HZ) < -0.3:
			sub_color.a *= 0.35
		sub_color = Color(Palette.HUD_WARN, sub_color.a)
	else:
		sub = brief()
	if sub.is_empty():
		return
	var typed := type_on(sub, (t - TYPE_SECONDS - BRIEF_DELAY) / BRIEF_TYPE)
	var sub_w := VectorFont.measure(sub, BRIEF_HEIGHT)
	VectorFont.add_to(batch, typed, Vector2(c.x - sub_w * 0.5, c.y + CARD_HEIGHT * 0.5 + BRIEF_GAP), BRIEF_HEIGHT,
		sub_color)


func _secured(batch: NeonBatch, t: float) -> void:
	var y := safe_rect.position.y + safe_rect.size.y * SECURED_Y
	var mid := y + Hud.BANNER_SIZE.y * 0.5
	var k := clampf(t / SWEEP_SECONDS, 0.0, 1.0)
	var x := safe_rect.position.x + safe_rect.size.x * k
	var band := Color(Palette.BLAST_CORE_A, 0.7 * (1.0 - k))
	batch.add_line(Vector2(x - SWEEP_WIDTH * 0.2, mid - 44.0), Vector2(x + SWEEP_WIDTH * 0.2, mid + 44.0), band, 1.2)
	var sub_y := y + Hud.BANNER_SIZE.y * 0.5 + Hud.BANNER_HEIGHT * 0.5 + 14.0
	# The letters space out as they fade in.
	var spread := 1.0 + 0.4 * (1.0 - smoothstep(0.0, 0.6, t))
	var text := SECURED
	var w := VectorFont.measure(text, SECURED_HEIGHT) * spread
	var unit := SECURED_HEIGHT / VectorFont.CELL.y
	var cx := safe_rect.get_center().x - w * 0.5
	var col := Color(Palette.CITY_LINE, smoothstep(0.0, 0.4, t))
	for i: int in text.length():
		VectorFont.add_to(batch, text[i], Vector2(cx, sub_y), SECURED_HEIGHT, col)
		cx += VectorFont.advance(text[i]) * unit * spread

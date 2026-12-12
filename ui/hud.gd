class_name Hud
extends Control
## In-run HUD: score, wave and a centre banner (wave intro / clear / game over / paused).
## Score, wave and banner are drawn in the VectorFont (S4.1); their Labels stay as hidden text
## holders (tests and layout read them). The hint line keeps the default font.
## Per-silo ammo, reload and state are drawn under each silo by StructuresLayer.
## Anchored to the visible rect + safe area; nothing interactive in the top-left 120×80.

const MARGIN := 18.0
const PAUSE_RESERVE := 110.0
const SCORE_SIZE := Vector2(440.0, 56.0)
const WAVE_SIZE := Vector2(380.0, 44.0)
const BANNER_SIZE := Vector2(900.0, 96.0)
const HINT_SIZE := Vector2(900.0, 40.0)
const BANNER_Y := 0.34
## The upgrade strip's top edge, below the score.
const STRIP_TOP := 84.0
## Score count-up: closes this share of the gap per second, and at least COUNT_MIN_RATE points/s.
const COUNT_GAP_RATE := 6.0
const COUNT_MIN_RATE := 400.0
## VectorFont cap heights (px).
const SCORE_HEIGHT := 40.0
const WAVE_HEIGHT := 22.0
const BANNER_HEIGHT := 64.0
## Tension alarm (DESIGN §10): with ≤ 2 cities left in combat, the screen edges pulse red.
const ALARM_HZ := 1.4
const ALARM_ALPHA := 0.32
const ALARM_DEPTH := 90.0
const ALARM_BANDS := 6
## V2.5 score punch: the digits grow SCORE_PUNCH and flash cyan for SCORE_PUNCH_SECONDS on a gain.
const SCORE_PUNCH := 0.16
const SCORE_PUNCH_SECONDS := 0.28
## V2.5 wave progress: WAVE_PIPS pips under the wave counter fill as the wave's threats fall.
const WAVE_PIPS := 15
const PIP_SIZE := Vector2(14.0, 4.0)
const PIP_GAP := 4.0
const PIP_DROP := 14.0
## Show-FPS readout (settings): bottom-right of the safe area, small.
const FPS_HEIGHT := 14.0

var run: RunController
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
## The score as shown (counts up towards the sim's score).
var shown_score: float = 0.0
var _last_sim: BattleSim = null
var banner_color: Color = Palette.CITY_LINE
var _alarm_clock: float = 0.0
var show_fps: bool = false
var _score_seen: int = 0
var _punch_left: float = 0.0
var _wave_total: int = 0
var _total_key: Vector2i = Vector2i(-1, -1)

@onready var score_label: Label = $Score
@onready var wave_label: Label = $Wave
@onready var banner_label: Label = $Banner
@onready var hint_label: Label = $Hint


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style(score_label, 40, Palette.HUD_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_style(wave_label, 28, Palette.HUD_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_style(banner_label, 72, Palette.CITY_LINE, HORIZONTAL_ALIGNMENT_CENTER)
	_style(hint_label, 26, Palette.HUD_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	for label: Label in [score_label, wave_label, banner_label]:
		label.visible = false


func _style(label: Label, size: int, color: Color, align: HorizontalAlignment) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(color, 0.22))
	label.add_theme_constant_override("outline_size", maxi(4, roundi(float(size) / 6.0)))


func bind(controller: RunController) -> void:
	run = controller


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe
	_place(score_label, Vector2(safe.get_center().x - SCORE_SIZE.x * 0.5, safe.position.y + MARGIN), SCORE_SIZE)
	_place(wave_label, Vector2(safe.end.x - MARGIN - PAUSE_RESERVE - WAVE_SIZE.x, safe.position.y + MARGIN + 6.0), WAVE_SIZE)
	var banner_y := safe.position.y + safe.size.y * BANNER_Y
	_place(banner_label, Vector2(safe.get_center().x - BANNER_SIZE.x * 0.5, banner_y), BANNER_SIZE)
	_place(hint_label, Vector2(safe.get_center().x - HINT_SIZE.x * 0.5, banner_y + BANNER_SIZE.y + 8.0), HINT_SIZE)


func _place(c: Control, at: Vector2, size_px: Vector2) -> void:
	c.position = at
	c.size = size_px


func _process(delta: float) -> void:
	if run == null or run.sim == null:
		return
	_alarm_clock += delta
	var s := run.sim
	if s != _last_sim:
		_last_sim = s
		shown_score = float(s.score)
		_score_seen = s.score
	if s.score > _score_seen:
		_punch_left = SCORE_PUNCH_SECONDS
	_score_seen = s.score
	_punch_left = maxf(_punch_left - delta, 0.0)
	_track_wave_total(s)
	shown_score = count_up(shown_score, float(s.score), delta)
	score_label.text = "%07d" % roundi(shown_score)
	wave_label.text = wave_text(run.mode, run.wave_number)
	var banner := ""
	var hint := ""
	var tint := Palette.CITY_LINE
	if run.paused:
		banner = "PAUSED"
		hint = "TAP TO RESUME"
	else:
		match run.state:
			RunController.State.WAVE_INTRO:
				# V2.4: CinemaOverlay draws the wave card (title + briefing); the label keeps the
				# text for tests and layout but isn't drawn.
				banner = "WAVE %d" % run.wave_number
				if Catalog.boss_for_wave(run.wave_number) != null:
					tint = Palette.HUD_WARN
			RunController.State.WAVE_CLEAR, RunController.State.TALLY:
				# The count-up lines are drawn by TallyPanel.
				banner = "PERFECT" if s.last_tally != null and s.last_tally.perfect else "WAVE CLEAR"
				if s.last_tally != null and s.last_tally.perfect:
					tint = Palette.RARITY_RARE
			RunController.State.GAME_OVER:
				banner = "GAME OVER"
				tint = Palette.HUD_WARN
				hint = "SCORE %d  ·  TAP TO RETRY" % s.score
			RunController.State.VICTORY:
				banner = "VICTORY"
				tint = Palette.RARITY_RARE
				hint = "SCORE %d  ·  TAP TO PLAY AGAIN" % s.score
	banner_label.text = banner
	hint_label.text = hint
	banner_color = tint
	queue_redraw()


## How much of the wave's plan is still to come (queued spawns plus live threats).
static func threats_left(s: BattleSim) -> int:
	return s.spawns_remaining() + s.enemies.size()


## 0..1 share of a wave's `total` threats already dealt with, `left` still out there.
static func wave_progress(left: int, total: int) -> float:
	if total <= 0:
		return 0.0
	return clampf(1.0 - float(left) / float(total), 0.0, 1.0)


## 1 + SCORE_PUNCH at a gain, easing back to 1 over SCORE_PUNCH_SECONDS (`left` s still to go).
static func punch_scale(left: float) -> float:
	var k := clampf(left / SCORE_PUNCH_SECONDS, 0.0, 1.0)
	return 1.0 + SCORE_PUNCH * k * k


func _track_wave_total(s: BattleSim) -> void:
	if run.state != RunController.State.PLAYING or run.attract:
		return
	var key := Vector2i(s.run_seed, run.wave_number)
	if key != _total_key:
		_total_key = key
		# Directed waves: the plan's size (WaveDirector is pure). Scripted waves: what's out there.
		_wave_total = WaveDirector.build(s.run_seed, run.wave_number).spawns.size() if run.directed_waves else 0
	_wave_total = maxi(_wave_total, threats_left(s))


## True when the tension alarm should pulse: combat, and at most TENSION_CITIES cities standing.
func alarm_on() -> bool:
	if run == null or run.sim == null or run.is_run_over():
		return false
	var alive := run.sim.cities_alive()
	return alive > 0 and alive <= Catalog.TENSION_CITIES and run.state == RunController.State.PLAYING


## Current alarm strength 0..1 (a soft pulse; halved under Reduce Flashes).
func alarm_level() -> float:
	if not alarm_on():
		return 0.0
	var pulse := 0.5 + 0.5 * sin(_alarm_clock * TAU * ALARM_HZ)
	return pulse * (FxSettings.REDUCED_CHROMA if FxSettings.reduce_flashes else 1.0)


func _draw_alarm(level: float) -> void:
	var r := get_rect()
	for i: int in ALARM_BANDS:
		var d := ALARM_DEPTH * float(i) / float(ALARM_BANDS)
		var a := ALARM_ALPHA * level * (1.0 - float(i) / float(ALARM_BANDS)) / float(ALARM_BANDS) * 2.0
		var c := Color(Palette.HUD_WARN, a)
		var w := ALARM_DEPTH / float(ALARM_BANDS)
		draw_rect(Rect2(r.position.x + d, r.position.y, w, r.size.y), c)
		draw_rect(Rect2(r.end.x - d - w, r.position.y, w, r.size.y), c)
		draw_rect(Rect2(r.position.x, r.position.y + d, r.size.x, w), c)
		draw_rect(Rect2(r.position.x, r.end.y - d - w, r.size.x, w), c)


func _draw() -> void:
	# The title screen (V2.1) owns the screen during the attract battle.
	if run != null and run.state == RunController.State.TITLE:
		return
	var level := alarm_level()
	if level > 0.0:
		_draw_alarm(level)
	var score_rect := Rect2(score_label.position, score_label.size)
	var punch := punch_scale(_punch_left)
	var score_tint := Palette.HUD_TEXT.lerp(Palette.CITY_LINE, (punch - 1.0) / SCORE_PUNCH)
	VectorFont.draw_centered(self, score_label.text, score_rect.get_center(), SCORE_HEIGHT * punch, score_tint)
	var wave_rect := Rect2(wave_label.position, wave_label.size)
	VectorFont.draw_right(self, wave_label.text, Vector2(wave_rect.end.x, wave_rect.get_center().y - WAVE_HEIGHT * 0.5),
		WAVE_HEIGHT, Palette.HUD_TEXT)
	if run != null and (run.state == RunController.State.PLAYING or run.state == RunController.State.WAVE_CLEAR):
		_draw_pips(Vector2(wave_rect.end.x, wave_rect.get_center().y + WAVE_HEIGHT * 0.5 + PIP_DROP))
	if not banner_label.text.is_empty() and run.state != RunController.State.WAVE_INTRO:
		var banner_rect := Rect2(banner_label.position, banner_label.size)
		VectorFont.draw_centered(self, banner_label.text, banner_rect.get_center(), BANNER_HEIGHT, banner_color)
	if show_fps:
		VectorFont.draw_right(self, fps_text(Engine.get_frames_per_second()),
			Vector2(safe_rect.end.x - MARGIN, safe_rect.end.y - MARGIN - FPS_HEIGHT), FPS_HEIGHT, Palette.HUD_TEXT)


## The wave-progress pips, right-aligned at `right_top`.
func _draw_pips(right_top: Vector2) -> void:
	var done := 1.0 if run.state == RunController.State.WAVE_CLEAR else wave_progress(threats_left(run.sim), _wave_total)
	var lit := done * float(WAVE_PIPS)
	var x := right_top.x - float(WAVE_PIPS) * (PIP_SIZE.x + PIP_GAP) + PIP_GAP
	for i: int in WAVE_PIPS:
		var fill := clampf(lit - float(i), 0.0, 1.0)
		var r := Rect2(Vector2(x, right_top.y), PIP_SIZE)
		draw_rect(r, Color(Palette.HUD_TEXT, 0.18))
		if fill > 0.0:
			draw_rect(Rect2(r.position, Vector2(PIP_SIZE.x * fill, PIP_SIZE.y)), Color(Palette.CITY_LINE, 0.9))
		x += PIP_SIZE.x + PIP_GAP


static func fps_text(fps: float) -> String:
	return "FPS %d" % roundi(fps)


## "WAVE 3 / 15", "DAILY  WAVE 3 / 15" or "ENDLESS  WAVE 17".
static func wave_text(mode: RunModes.Mode, wave: int) -> String:
	var w := maxi(wave, 1)
	match mode:
		RunModes.Mode.ENDLESS:
			return "ENDLESS  WAVE %d" % w
		RunModes.Mode.DAILY:
			return "DAILY  WAVE %d / %d" % [w, Catalog.RUN_WAVES]
	return "WAVE %d / %d" % [w, Catalog.RUN_WAVES]


static func count_up(shown: float, target: float, delta: float) -> float:
	if shown >= target:
		return target
	var rate := maxf(COUNT_MIN_RATE, (target - shown) * COUNT_GAP_RATE)
	return minf(target, shown + rate * delta)


## "CITIES 6 +720 · AMMO 27 +162 · PERFECT +600"
static func tally_text(t: WaveTally) -> String:
	if t == null:
		return ""
	var parts := PackedStringArray(["CITIES %d +%d" % [t.cities, t.city_points], "AMMO %d +%d" % [t.ammo, t.ammo_points]])
	if t.perfect:
		parts.append("PERFECT +%d" % t.perfect_points)
	return "  ·  ".join(parts)

class_name Hud
extends Control
## In-run HUD: score, wave and a centre banner (wave intro / clear / game over / paused).
## Per-silo ammo, reload and state are drawn under each silo by StructuresLayer.
## Anchored to the visible rect + safe area; nothing interactive in the top-left 120×80.

const MARGIN := 18.0
const PAUSE_RESERVE := 110.0
const SCORE_SIZE := Vector2(440.0, 56.0)
const WAVE_SIZE := Vector2(260.0, 44.0)
const BANNER_SIZE := Vector2(900.0, 96.0)
const HINT_SIZE := Vector2(900.0, 40.0)
const BANNER_Y := 0.34
const INTRO_SECONDS := 1.5

var run: RunController
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)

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


func _process(_delta: float) -> void:
	if run == null or run.sim == null:
		return
	var s := run.sim
	score_label.text = "%07d" % s.score
	wave_label.text = "WAVE %d / %d" % [s.wave, Catalog.RUN_WAVES]
	var banner := ""
	var hint := ""
	var banner_color := Palette.CITY_LINE
	if run.paused:
		banner = "PAUSED"
		hint = "TAP TO RESUME"
	else:
		match run.state:
			RunController.State.PLAYING:
				if float(run.state_ticks) * BattleSim.DT < INTRO_SECONDS:
					banner = "WAVE %d" % s.wave
					hint = "DEFEND THE CITIES"
			RunController.State.WAVE_CLEAR:
				banner = "WAVE CLEAR"
				hint = "%d CITIES STANDING" % s.cities_alive()
			RunController.State.GAME_OVER:
				banner = "GAME OVER"
				banner_color = Palette.HUD_WARN
				hint = "SCORE %d  ·  TAP TO RETRY" % s.score
	banner_label.text = banner
	hint_label.text = hint
	banner_label.add_theme_color_override("font_color", banner_color)
	banner_label.add_theme_color_override("font_outline_color", Color(banner_color, 0.22))

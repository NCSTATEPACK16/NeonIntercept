class_name TitleLogo
extends Control
## The game's logo in the VectorFont (DESIGN §11): "NEON INTERCEPT" over "ARCADE MISSILE DEFENSE".
## Hidden in play; the title screen (S5) and the `title_logo` capture show it.

const TITLE := "NEON INTERCEPT"
const SUBTITLE := "ARCADE MISSILE DEFENSE"
const TITLE_HEIGHT := 104.0
const SUBTITLE_HEIGHT := 30.0
## Logo centre as a share of the safe rect's height.
const CENTER_Y := 0.36
const GAP := 46.0
## Width of the rules either side of the subtitle, and their gap from it.
const RULE := 120.0
const RULE_GAP := 26.0

var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
var time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe
	queue_redraw()


func _process(delta: float) -> void:
	time += delta
	if visible:
		queue_redraw()


func _draw() -> void:
	var center := Vector2(safe_rect.get_center().x, safe_rect.position.y + safe_rect.size.y * CENTER_Y)
	# A slow breathing glow on the title; the subtitle sits on two thin rules.
	var pulse := 0.85 + 0.15 * sin(time * 2.2)
	VectorFont.draw_centered(self, TITLE, center, TITLE_HEIGHT, Color(Palette.CITY_LINE, pulse))
	var sub_y := center.y + TITLE_HEIGHT * 0.5 + GAP
	VectorFont.draw_centered(self, SUBTITLE, Vector2(center.x, sub_y), SUBTITLE_HEIGHT, Palette.PLASMA_B)
	var half := VectorFont.measure(SUBTITLE, SUBTITLE_HEIGHT) * 0.5 + RULE_GAP
	Neon.line(self, Vector2(center.x - half - RULE, sub_y), Vector2(center.x - half, sub_y), Palette.PLASMA_A, 0.6)
	Neon.line(self, Vector2(center.x + half, sub_y), Vector2(center.x + half + RULE, sub_y), Palette.PLASMA_A, 0.6)

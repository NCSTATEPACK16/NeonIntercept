class_name DraftCard
extends Control
## One upgrade card on the draft screen (DESIGN §13): rarity frame, procedural vector icon per tag,
## name, effect text with the def's real numbers, stack pips (II/III) and its hotkey. Purely visual:
## Main routes taps here through DraftScreen.hit() so touch and mouse follow the game's input rules.

const SIZE := Vector2(320.0, 440.0)
const ICON_Y := 128.0
const ICON_R := 62.0
const NAME_Y := 248.0
const TEXT_Y := 292.0
const PAD := 22.0
const PIPS_Y := 392.0
const NAME_SIZE := 26
const TEXT_SIZE := 21
const SMALL_SIZE := 17

var def: UpgradeDef
var owned: int = 0
var index: int = 0
var anim_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	pivot_offset = SIZE * 0.5


func setup(card: UpgradeDef, owned_stacks: int, card_index: int) -> void:
	def = card
	owned = owned_stacks
	index = card_index
	queue_redraw()


func _process(delta: float) -> void:
	anim_time += delta
	queue_redraw()


func _draw() -> void:
	if def == null:
		return
	var frame := UpgradeIcon.rarity_color(def)
	var rect := Rect2(Vector2.ZERO, SIZE)
	var glow := 0.75 + 0.25 * sin(anim_time * 3.0 + float(index))
	draw_rect(rect, Color(Palette.BG_TOP, 0.92), true)
	draw_rect(rect.grow(-6.0), Color(frame, 0.06), true)
	draw_rect(rect, Color(frame, 0.25 * glow), false, 10.0)
	draw_rect(rect, Color(frame, glow), false, 3.0)
	var font := ThemeDB.fallback_font
	var tier := UpgradeDef.rarity_name(def.rarity) if not def.trade_off else "TRADE-OFF"
	draw_string(font, Vector2(PAD, 34.0), tier, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_SIZE, Color(frame, 0.9))
	draw_string(font, Vector2(0.0, 34.0), "%d" % (index + 1), HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - PAD, SMALL_SIZE,
		Color(Palette.HUD_TEXT, 0.6))
	var tag := UpgradeIcon.main_tag(def)
	var icon_c := Vector2(SIZE.x * 0.5, ICON_Y)
	Neon.circle(self, icon_c, ICON_R + 14.0, Color(frame, 0.35), 0.5, 40)
	UpgradeIcon.draw(self, tag, icon_c, ICON_R, UpgradeIcon.tag_color(tag), 3.0)
	draw_string(font, Vector2(PAD, NAME_Y), def.display_name, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - PAD * 2.0,
		NAME_SIZE, Palette.HUD_TEXT)
	draw_multiline_string(font, Vector2(PAD, TEXT_Y), def.describe(), HORIZONTAL_ALIGNMENT_CENTER,
		SIZE.x - PAD * 2.0, TEXT_SIZE, 4, Color(Palette.HUD_TEXT, 0.85))
	UpgradeIcon.draw_pips(self, Vector2(SIZE.x * 0.5, PIPS_Y), owned, def.max_stacks, true, frame)
	var tags_text := "  ".join(def.tags).to_upper()
	draw_string(font, Vector2(PAD, SIZE.y - 16.0), tags_text, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - PAD * 2.0,
		SMALL_SIZE - 2, Color(UpgradeIcon.tag_color(tag), 0.7))
	if owned > 0 and not def.is_unlimited():
		draw_string(font, Vector2(PAD, 62.0), UpgradeIcon.roman(owned + 1), HORIZONTAL_ALIGNMENT_LEFT, -1,
			NAME_SIZE, Color(frame, 0.95))

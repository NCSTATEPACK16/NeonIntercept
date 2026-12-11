class_name DraftScreen
extends Control
## The draft (DESIGN §13): three large cards, a reroll button and a title, built in code. It shows
## while the run is in DRAFT. Taps reach it through hit() (Main routes them so touch and mouse keep
## the game's input rules); keys 1/2/3 and R are handled by Main. Picking flies the chosen card into
## the HUD upgrade strip.

## hit() results besides a card index.
const HIT_NONE := -1
const HIT_REROLL := -2
const GAP := 36.0
const TITLE_SIZE := 44
const REROLL_SIZE := Vector2(300.0, 88.0)
const REROLL_GAP := 34.0
const FLY_SECONDS := 0.45
const FLY_SCALE := 0.14

var run: RunController
## Where a picked card flies to (the HUD strip's next slot), in this control's coordinates.
var strip: UpgradeStrip
var cards: Array[DraftCard] = []
var reroll_rect: Rect2 = Rect2()
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
var _flyer: DraftCard = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for i: int in Catalog.DRAFT_OFFER_SIZE:
		var card := DraftCard.new()
		card.name = "Card%d" % (i + 1)
		add_child(card)
		cards.append(card)
	_flyer = DraftCard.new()
	_flyer.name = "Flyer"
	_flyer.visible = false
	add_child(_flyer)


func bind(controller: RunController) -> void:
	run = controller
	run.draft_changed.connect(_on_draft)
	run.upgrade_picked.connect(_on_picked)
	run.state_changed.connect(_on_state)


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe
	_layout()


func _layout() -> void:
	var n := maxi(1, _shown())
	var total := DraftCard.SIZE.x * float(n) + GAP * float(n - 1)
	var top := safe_rect.get_center().y - DraftCard.SIZE.y * 0.5 - 10.0
	var x := safe_rect.get_center().x - total * 0.5
	for card: DraftCard in cards:
		if not card.visible:
			continue
		card.position = Vector2(x, top)
		card.scale = Vector2.ONE
		x += DraftCard.SIZE.x + GAP
	reroll_rect = Rect2(Vector2(safe_rect.get_center().x - REROLL_SIZE.x * 0.5,
		top + DraftCard.SIZE.y + REROLL_GAP), REROLL_SIZE)
	queue_redraw()


func _shown() -> int:
	var n := 0
	for card: DraftCard in cards:
		if card.visible:
			n += 1
	return n


func _on_state(s: RunController.State) -> void:
	if s != RunController.State.DRAFT:
		visible = false


func _on_draft(offer: Array[UpgradeDef]) -> void:
	visible = true
	for i: int in cards.size():
		var card := cards[i]
		card.visible = i < offer.size()
		card.modulate = Color.WHITE
		if card.visible:
			card.setup(offer[i], run.sim.mods.stacks_of(offer[i].id), i)
	_layout()


func _on_picked(def: UpgradeDef, index: int) -> void:
	if index < 0 or index >= cards.size():
		return
	var from := cards[index]
	_flyer.setup(def, 0, index)
	_flyer.position = from.position
	_flyer.scale = Vector2.ONE
	_flyer.modulate = Color.WHITE
	_flyer.visible = true
	visible = true
	for card: DraftCard in cards:
		card.visible = false
	var target := safe_rect.get_center()
	if strip != null:
		target = strip.position + strip.slot_center(strip.slot_of(def))
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_flyer, "position", target - DraftCard.SIZE * 0.5, FLY_SECONDS)
	tween.tween_property(_flyer, "scale", Vector2(FLY_SCALE, FLY_SCALE), FLY_SECONDS)
	tween.tween_property(_flyer, "modulate:a", 0.0, FLY_SECONDS).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(_end_fly)


func _end_fly() -> void:
	_flyer.visible = false
	if run == null or run.state != RunController.State.DRAFT:
		visible = false


## What a tap at `at` (this control's coordinates) lands on: a card index, HIT_REROLL or HIT_NONE.
func hit(at: Vector2) -> int:
	if not visible:
		return HIT_NONE
	for card: DraftCard in cards:
		if card.visible and Rect2(card.position, DraftCard.SIZE).has_point(at):
			return card.index
	if reroll_rect.grow(8.0).has_point(at):
		return HIT_REROLL
	return HIT_NONE


func card_center(index: int) -> Vector2:
	return cards[index].position + DraftCard.SIZE * 0.5


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if run == null or run.state != RunController.State.DRAFT or _shown() == 0:
		return
	draw_rect(Rect2(safe_rect.position - Vector2(4000.0, 4000.0), safe_rect.size + Vector2(8000.0, 8000.0)),
		Color(Palette.BG_TOP, 0.55), true)
	var font := ThemeDB.fallback_font
	var title_y := cards[0].position.y - 40.0
	draw_string(font, Vector2(safe_rect.position.x, title_y), "CHOOSE AN UPGRADE", HORIZONTAL_ALIGNMENT_CENTER,
		safe_rect.size.x, TITLE_SIZE, Palette.CITY_LINE)
	var can := run.sim.draft.can_reroll()
	var color := Palette.RARITY_UNCOMMON if can else Palette.CITY_DEAD
	draw_rect(reroll_rect, Color(Palette.BG_TOP, 0.9), true)
	draw_rect(reroll_rect, color, false, 3.0)
	var label := "REROLL (%d)  ·  R" % run.sim.draft.rerolls_left
	draw_string(font, reroll_rect.position + Vector2(0.0, reroll_rect.size.y * 0.5 + 10.0), label,
		HORIZONTAL_ALIGNMENT_CENTER, reroll_rect.size.x, 28, color)

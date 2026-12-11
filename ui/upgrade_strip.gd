class_name UpgradeStrip
extends Control
## HUD upgrade strip (DESIGN §13): one small icon tile per owned upgrade, in pick order, with stack
## pips. Sits under the score; not interactive.

const TILE := 46.0
const GAP := 8.0
const ICON_R := 15.0

var run: RunController


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(controller: RunController) -> void:
	run = controller


func _owned() -> Array[UpgradeDef]:
	if run == null or run.sim == null:
		return [] as Array[UpgradeDef]
	return run.sim.mods.owned()


## The tile `def` occupies (its existing tile, or the next free one).
func slot_of(def: UpgradeDef) -> int:
	var owned := _owned()
	for i: int in owned.size():
		if owned[i].id == def.id:
			return i
	return owned.size()


## Centre of tile `slot`, in this control's coordinates (the strip is centred on its own x origin).
func slot_center(slot: int) -> Vector2:
	var n := maxi(_owned().size(), slot + 1)
	var total := TILE * float(n) + GAP * float(n - 1)
	return Vector2(-total * 0.5 + TILE * 0.5 + (TILE + GAP) * float(slot), TILE * 0.5)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var owned := _owned()
	for i: int in owned.size():
		var def := owned[i]
		var c := slot_center(i)
		var frame := UpgradeIcon.rarity_color(def)
		var rect := Rect2(c - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE))
		draw_rect(rect, Color(Palette.BG_TOP, 0.7), true)
		draw_rect(rect, Color(frame, 0.8), false, 2.0)
		var tag := UpgradeIcon.main_tag(def)
		UpgradeIcon.draw(self, tag, c - Vector2(0.0, 4.0), ICON_R, UpgradeIcon.tag_color(tag), 1.5)
		var stacks := run.sim.mods.stacks_of(def.id)
		if def.max_stacks > 1 or def.is_unlimited():
			UpgradeIcon.draw_pips(self, c + Vector2(0.0, TILE * 0.5 - 7.0), stacks, maxi(def.max_stacks, stacks),
				false, frame, 2.5)

class_name ViewLayer
extends Node2D
## Base for every world render layer: reads the RunController's sim, knows the visible world rect.

var run: RunController
var view_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
var anim_time: float = 0.0


func bind(controller: RunController) -> void:
	run = controller


func set_view_rect(rect: Rect2) -> void:
	view_rect = rect
	queue_redraw()


func sim() -> BattleSim:
	return run.sim if run != null else null


func _process(delta: float) -> void:
	anim_time += delta
	queue_redraw()


func use_additive_blend() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

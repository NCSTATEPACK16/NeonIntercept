class_name Afterglow
extends Node2D
## Phosphor afterglow (DESIGN §11, S4.1). A SubViewport shares the game's World2D but renders only
## the Fx layer and the AfterglowFade node (canvas cull mask), never clears, and is shown
## additively between the world and the HUD. It is sized to the real window, so it stays crisp on
## Retina screens. Turning it off stops the SubViewport and hides the overlay.

## Canvas visibility bits: FxEcho draws on FX_BIT, the fade on FADE_BIT; the main viewport culls both.
const FX_BIT := 1 << 1
const FADE_BIT := 1 << 2
const INTENSITY := 0.6
const SHADER_PATH := "res://shaders/afterglow.gdshader"

var enabled: bool = true
var buffer: SubViewport


func _ready() -> void:
	buffer = SubViewport.new()
	buffer.name = "Buffer"
	buffer.transparent_bg = true
	buffer.disable_3d = true
	buffer.world_2d = get_viewport().world_2d
	buffer.canvas_cull_mask = FX_BIT | FADE_BIT
	buffer.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	add_child(buffer)
	get_viewport().canvas_cull_mask &= ~(FX_BIT | FADE_BIT)
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_PATH) as Shader
	mat.set_shader_parameter(&"intensity", INTENSITY)
	material = mat
	set_enabled(enabled)


func set_enabled(on: bool) -> void:
	enabled = on
	visible = on
	if buffer == null:
		return
	buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		buffer.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE


## Drop everything the buffer holds (a new run, or a QA scene cut): it restarts from black.
func clear() -> void:
	if buffer != null:
		buffer.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE


## The window size in physical pixels (at least 1×1).
func window_pixels() -> Vector2i:
	var w := get_window().size
	return Vector2i(maxi(w.x, 1), maxi(w.y, 1))


func _process(_delta: float) -> void:
	if not enabled:
		return
	var px := window_pixels()
	if buffer.size != px:
		buffer.size = px
		buffer.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	var vp := get_viewport()
	buffer.canvas_transform = vp.get_final_transform() * vp.get_canvas_transform()
	queue_redraw()


func _draw() -> void:
	if not enabled:
		return
	draw_set_transform_matrix(get_viewport().get_final_transform().affine_inverse())
	draw_texture_rect(buffer.get_texture(), Rect2(Vector2.ZERO, Vector2(buffer.size)), false)
